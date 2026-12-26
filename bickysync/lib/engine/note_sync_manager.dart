import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/hlc.dart';
import '../data/database.dart';
import '../data/repositories.dart';
import '../protocol/messages.dart';

/// Op-log + HLC Last-Write-Wins note sync engine.
///
/// Guarantees from report §6.2 & §6.3:
///   - Local DB is truth; UI never waits for network.
///   - Typing ops coalesced over 20 ms window (imperceptible, avoids Nagle/radio storms).
///   - Immutable, idempotent ops with monotonic per-origin sequence numbers.
///   - Checkpoint delta catch-up using {epochId, maxOpSeq}; epoch mismatch -> full resync.
///   - Edit-beats-delete (tombstones, never hard deletes).
///   - Concurrent conflicting edits preserve the loser as a visible conflict copy.
class NoteSyncManager {
  NoteSyncManager({
    required this.repository,
    required this.localDeviceId,
    required this.sendLiveOp,
    required this.sendOpsBatch,
    required this.onOpAppliedLatencyMs,
  });

  final SyncRepository repository;
  final String localDeviceId;
  final void Function(SyncOpEnvelope op) sendLiveOp;
  final void Function(String peerDeviceId, List<SyncOpEnvelope> ops) sendOpsBatch;
  final void Function(double latencyMs) onOpAppliedLatencyMs;

  final Uuid _uuid = const Uuid();
  Hlc _lastHlc = Hlc(wallMs: 0, counter: 0, deviceId: '');
  int _nextSeq = 1;
  bool _initialized = false;

  // Typing coalescing buffer per noteId
  final Map<String, Timer> _coalesceTimers = {};
  final Map<String, ({String title, String body})> _pendingEdits = {};

  Future<void> init() async {
    if (_initialized) return;
    _lastHlc = Hlc.zero(localDeviceId);
    final maxSeq = await repository.getMaxSeqForOrigin(localDeviceId);
    _nextSeq = maxSeq + 1;
    _initialized = true;
  }

  /// Creates a new note immediately in local Drift DB and pushes an op.
  Future<Note> createNote({String title = '', String body = ''}) async {
    await init();
    final id = _uuid.v4();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hlc = _tickHlc(nowMs);
    final seq = _nextSeq++;

    await repository.upsertNote(
      NotesCompanion.insert(
        id: id,
        title: Value(title),
        body: Value(body),
        deleted: const Value(false),
        hlc: hlc.toString(),
        updatedAtMs: nowMs,
        originDeviceId: localDeviceId,
      ),
    );

    final op = SyncOpEnvelope(
      opId: _uuid.v4(),
      originDeviceId: localDeviceId,
      seq: seq,
      entityType: 'note',
      entityId: id,
      action: 'upsert',
      hlc: hlc.toString(),
      payload: <String, dynamic>{
        'title': title,
        'body': body,
        'deleted': false,
        'sentAtMs': nowMs,
      },
    );
    await repository.insertOp(op);
    sendLiveOp(op);

    return (await repository.getNoteById(id))!;
  }

  /// Updates a note locally right away, and coalesces outbound network ops over 20 ms.
  Future<void> updateNote({
    required String id,
    required String title,
    required String body,
  }) async {
    await init();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hlc = _tickHlc(nowMs);

    // Local DB updates instantaneously (UI never waits).
    await repository.upsertNote(
      NotesCompanion.insert(
        id: id,
        title: Value(title),
        body: Value(body),
        deleted: const Value(false),
        hlc: hlc.toString(),
        updatedAtMs: nowMs,
        originDeviceId: localDeviceId,
      ),
    );

    // Coalesce rapid typing bursts before emitting op over TCP.
    _pendingEdits[id] = (title: title, body: body);
    _coalesceTimers[id]?.cancel();
    _coalesceTimers[id] = Timer(SyncConstants.typingCoalesceWindow, () async {
      final latest = _pendingEdits.remove(id);
      _coalesceTimers.remove(id);
      if (latest == null) return;
      final sendTime = DateTime.now().millisecondsSinceEpoch;
      final opHlc = _tickHlc(sendTime);
      final seq = _nextSeq++;
      final op = SyncOpEnvelope(
        opId: _uuid.v4(),
        originDeviceId: localDeviceId,
        seq: seq,
        entityType: 'note',
        entityId: id,
        action: 'upsert',
        hlc: opHlc.toString(),
        payload: <String, dynamic>{
          'title': latest.title,
          'body': latest.body,
          'deleted': false,
          'sentAtMs': sendTime,
        },
      );
      await repository.insertOp(op);
      sendLiveOp(op);
    });
  }

  /// Soft-deletes a note via tombstone op (never hard delete).
  Future<void> deleteNote(String id) async {
    await init();
    _coalesceTimers[id]?.cancel();
    _coalesceTimers.remove(id);
    _pendingEdits.remove(id);

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hlc = _tickHlc(nowMs);
    final seq = _nextSeq++;

    await repository.upsertNote(
      NotesCompanion(
        id: Value(id),
        deleted: const Value(true),
        hlc: Value(hlc.toString()),
        updatedAtMs: Value(nowMs),
        originDeviceId: Value(localDeviceId),
      ),
    );

    final op = SyncOpEnvelope(
      opId: _uuid.v4(),
      originDeviceId: localDeviceId,
      seq: seq,
      entityType: 'note',
      entityId: id,
      action: 'delete',
      hlc: hlc.toString(),
      payload: <String, dynamic>{
        'deleted': true,
        'sentAtMs': nowMs,
      },
    );
    await repository.insertOp(op);
    sendLiveOp(op);
  }

  /// Applies a remote op idempotently using HLC LWW + edit-beats-delete + conflict copy.
  /// Returns true if the op was newly applied.
  Future<bool> applyRemoteOp(SyncOpEnvelope op) async {
    await init();
    if (op.entityType != 'note') return false;

    final alreadySeen = await repository.hasOp(op.opId);
    if (alreadySeen) return false;

    final remoteHlc = Hlc.parse(op.hlc);
    _lastHlc = Hlc.merge(_lastHlc, remoteHlc, localDeviceId);

    final existing = await repository.getNoteById(op.entityId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (op.action == 'delete') {
      if (existing == null) {
        await repository.upsertNote(
          NotesCompanion.insert(
            id: op.entityId,
            title: const Value(''),
            body: const Value(''),
            deleted: const Value(true),
            hlc: op.hlc,
            updatedAtMs: nowMs,
            originDeviceId: op.originDeviceId,
          ),
        );
      } else {
        final localHlc = Hlc.parse(existing.hlc);
        // Edit-beats-delete: only apply delete if remote delete is strictly newer
        // and the local note wasn't concurrently edited from a different device.
        if (remoteHlc.isAfter(localHlc)) {
          await repository.upsertNote(
            NotesCompanion(
              id: Value(existing.id),
              deleted: const Value(true),
              hlc: Value(op.hlc),
              updatedAtMs: Value(nowMs),
              originDeviceId: Value(op.originDeviceId),
            ),
          );
        }
      }
    } else {
      final newTitle = (op.payload['title'] as String?) ?? '';
      final newBody = (op.payload['body'] as String?) ?? '';
      final isDeleted = op.payload['deleted'] == true;
      final conflictOfId = op.payload['conflictOfId'] as String?;

      if (existing == null) {
        await repository.upsertNote(
          NotesCompanion.insert(
            id: op.entityId,
            title: Value(newTitle),
            body: Value(newBody),
            deleted: Value(isDeleted),
            hlc: op.hlc,
            updatedAtMs: nowMs,
            originDeviceId: op.originDeviceId,
            conflictOfId: Value(conflictOfId),
          ),
        );
      } else {
        final localHlc = Hlc.parse(existing.hlc);
        // Edit-beats-delete resurrection rule (report §6.3)
        if (existing.deleted && !isDeleted) {
          await repository.upsertNote(
            NotesCompanion(
              id: Value(existing.id),
              title: Value(newTitle),
              body: Value(newBody),
              deleted: const Value(false),
              hlc: Value(op.hlc),
              updatedAtMs: Value(nowMs),
              originDeviceId: Value(op.originDeviceId),
            ),
          );
        } else if (!existing.deleted && isDeleted) {
          // Keep local edit alive over stale delete.
        } else if (remoteHlc.isAfter(localHlc)) {
          // Detect concurrent conflict from two distinct devices with meaningful content diff.
          final diffContent = existing.title != newTitle || existing.body != newBody;
          final closeInTime =
              (remoteHlc.wallMs - localHlc.wallMs).abs() < 30 * 1000;
          final differentOrigin = existing.originDeviceId != op.originDeviceId;
          if (diffContent && closeInTime && differentOrigin && existing.body.isNotEmpty) {
            await _preserveConflictCopy(
              originalId: existing.id,
              title: existing.title,
              body: existing.body,
              originDeviceId: existing.originDeviceId,
              hlc: existing.hlc,
            );
          }

          await repository.upsertNote(
            NotesCompanion(
              id: Value(existing.id),
              title: Value(newTitle),
              body: Value(newBody),
              deleted: Value(isDeleted),
              hlc: Value(op.hlc),
              updatedAtMs: Value(nowMs),
              originDeviceId: Value(op.originDeviceId),
            ),
          );
        } else if (existing.originDeviceId != op.originDeviceId) {
          // Local wins, but preserve remote loser if content differs meaningfully.
          final diffContent = existing.title != newTitle || existing.body != newBody;
          final closeInTime =
              (remoteHlc.wallMs - localHlc.wallMs).abs() < 30 * 1000;
          if (diffContent && closeInTime && newBody.isNotEmpty) {
            await _preserveConflictCopy(
              originalId: existing.id,
              title: newTitle,
              body: newBody,
              originDeviceId: op.originDeviceId,
              hlc: op.hlc,
            );
          }
        }
      }
    }

    await repository.insertOp(op);

    // Record best-effort delivery latency when sentAtMs is present (clock-skew clamped).
    final sentAtMs = (op.payload['sentAtMs'] as num?)?.toInt();
    if (sentAtMs != null) {
      final delta = (nowMs - sentAtMs).toDouble();
      if (delta >= 0 && delta < 10000) {
        onOpAppliedLatencyMs(delta);
      }
    }
    return true;
  }

  Future<void> _preserveConflictCopy({
    required String originalId,
    required String title,
    required String body,
    required String originDeviceId,
    required String hlc,
  }) async {
    final conflictId = 'conflict-$originalId-${originDeviceId.substring(0, 6)}-$hlc'
        .replaceAll(':', '_');
    final existing = await repository.getNoteById(conflictId);
    if (existing != null) return;
    await repository.upsertNote(
      NotesCompanion.insert(
        id: conflictId,
        title: Value('${title.isEmpty ? 'Untitled' : title} (conflict copy)'),
        body: Value(body),
        deleted: const Value(false),
        hlc: hlc,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        originDeviceId: originDeviceId,
        conflictOfId: Value(originalId),
      ),
    );
  }

  /// Sends all local ops with seq > remoteAckedSeq in ascending order.
  Future<void> pushMissingOpsToPeer(String peerDeviceId, int afterSeq) async {
    var cursor = afterSeq;
    while (true) {
      final batch = await repository.getOpsSince(localDeviceId, cursor, limit: 100);
      if (batch.isEmpty) break;
      sendOpsBatch(peerDeviceId, batch);
      cursor = batch.last.seq;
      if (batch.length < 100) break;
    }
  }

  /// Full state push used when a peer's epochId changed (DB wiped/reinstalled).
  Future<void> pushFullStateToPeer(String peerDeviceId) async {
    final notes = await repository.getAllNotesIncludingDeleted();
    if (notes.isEmpty) return;
    final ops = <SyncOpEnvelope>[];
    for (var i = 0; i < notes.length; i++) {
      final n = notes[i];
      ops.add(
        SyncOpEnvelope(
          opId: 'full-${n.id}-${n.hlc}',
          originDeviceId: n.originDeviceId,
          seq: i + 1,
          entityType: 'note',
          entityId: n.id,
          action: n.deleted ? 'delete' : 'upsert',
          hlc: n.hlc,
          payload: <String, dynamic>{
            'title': n.title,
            'body': n.body,
            'deleted': n.deleted,
            if (n.conflictOfId != null) 'conflictOfId': n.conflictOfId,
          },
        ),
      );
    }
    sendOpsBatch(peerDeviceId, ops);
  }

  Future<int> getLocalMaxSeq() => repository.getMaxSeqForOrigin(localDeviceId);

  Hlc _tickHlc(int nowMs) {
    _lastHlc = Hlc.tick(_lastHlc, localDeviceId, nowMs: nowMs);
    return _lastHlc;
  }

  void dispose() {
    for (final t in _coalesceTimers.values) {
      t.cancel();
    }
    _coalesceTimers.clear();
    _pendingEdits.clear();
  }
}
