import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/constants.dart';
import '../protocol/messages.dart';
import 'database.dart';

/// Reactive repository wrapping AppDatabase for notes, ops, peers, transfers,
/// rejected attempts, diagnostics, and settings.
class SyncRepository {
  SyncRepository(this.db);

  final AppDatabase db;

  // ---------- Settings ----------

  Future<String?> getSetting(String key) async {
    final row = await (db.select(db.appSettings)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<bool> getBoolSetting(String key, {required bool defaultValue}) async {
    final v = await getSetting(key);
    if (v == null) return defaultValue;
    return v == 'true' || v == '1';
  }

  Stream<String?> watchSetting(String key) {
    return (db.select(db.appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  // ---------- Notes ----------

  Stream<List<Note>> watchActiveNotes() {
    return (db.select(db.notes)
          ..where((t) => t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAtMs)]))
        .watch();
  }

  Future<List<Note>> getAllNotesIncludingDeleted() {
    return db.select(db.notes).get();
  }

  Future<Note?> getNoteById(String id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> upsertNote(NotesCompanion note) async {
    await db.into(db.notes).insertOnConflictUpdate(note);
  }

  // ---------- Op-log ----------

  Future<int> getMaxSeqForOrigin(String originDeviceId) async {
    final query = db.selectOnly(db.syncOps)
      ..addColumns([db.syncOps.seq.max()])
      ..where(db.syncOps.originDeviceId.equals(originDeviceId));
    final row = await query.getSingleOrNull();
    return row?.read(db.syncOps.seq.max()) ?? 0;
  }

  Future<bool> hasOp(String opId) async {
    final row = await (db.select(db.syncOps)
          ..where((t) => t.opId.equals(opId)))
        .getSingleOrNull();
    return row != null;
  }

  Future<void> insertOp(SyncOpEnvelope op) async {
    await db.into(db.syncOps).insert(
          SyncOpsCompanion.insert(
            opId: op.opId,
            originDeviceId: op.originDeviceId,
            seq: op.seq,
            entityType: op.entityType,
            entityId: op.entityId,
            action: op.action,
            hlc: op.hlc,
            payloadJson: jsonEncode(op.payload),
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<List<SyncOpEnvelope>> getOpsSince(
    String originDeviceId,
    int afterSeq, {
    int limit = 200,
  }) async {
    final rows = await (db.select(db.syncOps)
          ..where(
            (t) =>
                t.originDeviceId.equals(originDeviceId) &
                t.seq.isBiggerThanValue(afterSeq),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.seq)])
          ..limit(limit))
        .get();
    return rows
        .map(
          (r) => SyncOpEnvelope(
            opId: r.opId,
            originDeviceId: r.originDeviceId,
            seq: r.seq,
            entityType: r.entityType,
            entityId: r.entityId,
            action: r.action,
            hlc: r.hlc,
            payload: Map<String, dynamic>.from(
              jsonDecode(r.payloadJson) as Map,
            ),
          ),
        )
        .toList();
  }

  // ---------- Peers ----------

  Stream<List<Peer>> watchPeers() {
    return (db.select(db.peers)
          ..orderBy([(t) => OrderingTerm.desc(t.lastSeenMs)]))
        .watch();
  }

  Future<List<Peer>> getAllPeers() => db.select(db.peers).get();

  Future<Peer?> getPeerById(String deviceId) {
    return (db.select(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .getSingleOrNull();
  }

  Future<void> upsertPeer(PeersCompanion peer) async {
    await db.into(db.peers).insertOnConflictUpdate(peer);
  }

  Future<void> deletePeer(String deviceId) async {
    await (db.delete(db.peers)..where((t) => t.deviceId.equals(deviceId))).go();
  }

  Future<void> updatePeerAddress({
    required String deviceId,
    required String ip,
    required int port,
    String? interfaceName,
    bool isTailscale = false,
  }) async {
    final companion = isTailscale
        ? PeersCompanion(
            tailscaleIp: Value(ip),
            lastKnownPort: Value(port),
            lastSeenMs: Value(DateTime.now().millisecondsSinceEpoch),
          )
        : PeersCompanion(
            lastKnownIp: Value(ip),
            lastKnownPort: Value(port),
            lastInterface: Value(interfaceName),
            lastSeenMs: Value(DateTime.now().millisecondsSinceEpoch),
          );
    await (db.update(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .write(companion);
  }

  Future<void> updatePeerCheckpoint({
    required String deviceId,
    required String epochId,
    required int ackedSeq,
  }) async {
    await (db.update(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .write(
      PeersCompanion(
        lastEpochId: Value(epochId),
        lastAckedSeq: Value(ackedSeq),
      ),
    );
  }

  Future<void> updatePeerAutoAccept(String deviceId, bool autoAccept) async {
    await (db.update(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .write(PeersCompanion(autoAcceptFiles: Value(autoAccept)));
  }

  Future<void> updatePeerTailscaleIp(String deviceId, String? ip) async {
    await (db.update(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .write(PeersCompanion(tailscaleIp: Value(ip?.trim().isEmpty == true ? null : ip?.trim())));
  }

  Future<void> updatePeerHighestProto(String deviceId, int version) async {
    await (db.update(db.peers)..where((t) => t.deviceId.equals(deviceId)))
        .write(PeersCompanion(highestProtoVersion: Value(version)));
  }

  // ---------- File Transfers ----------

  Stream<List<FileTransfer>> watchTransfers() {
    return (db.select(db.fileTransfers)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAtMs)])
          ..limit(100))
        .watch();
  }

  Future<void> upsertTransfer(FileTransfersCompanion row) async {
    await db.into(db.fileTransfers).insertOnConflictUpdate(row);
  }

  Future<void> updateTransferProgress({
    required String transferId,
    required int transferredBytes,
    String? status,
  }) async {
    await (db.update(db.fileTransfers)
          ..where((t) => t.transferId.equals(transferId)))
        .write(
      FileTransfersCompanion(
        transferredBytes: Value(transferredBytes),
        status: status != null ? Value(status) : const Value.absent(),
      ),
    );
  }

  Future<void> completeTransfer({
    required String transferId,
    required String status,
    String? sha256Hex,
    String? errorMessage,
    int? transferredBytes,
  }) async {
    await (db.update(db.fileTransfers)
          ..where((t) => t.transferId.equals(transferId)))
        .write(
      FileTransfersCompanion(
        status: Value(status),
        sha256Hex:
            sha256Hex != null ? Value(sha256Hex) : const Value.absent(),
        errorMessage: Value(errorMessage),
        transferredBytes: transferredBytes != null
            ? Value(transferredBytes)
            : const Value.absent(),
        completedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> clearFinishedTransfers() async {
    await (db.delete(db.fileTransfers)
          ..where(
            (t) =>
                t.status.isIn(['completed', 'failed', 'rejected', 'cancelled']),
          ))
        .go();
  }

  // ---------- Rejected Attempts ----------

  Stream<List<RejectedAttempt>> watchRejectedAttempts() {
    return (db.select(db.rejectedAttempts)
          ..orderBy([(t) => OrderingTerm.desc(t.timestampMs)])
          ..limit(SyncConstants.maxRejectedAttemptsStored))
        .watch();
  }

  Future<void> logRejectedAttempt({
    required String claimedName,
    required String remoteIp,
    required String reason,
    String? fingerprint,
  }) async {
    await db.into(db.rejectedAttempts).insert(
          RejectedAttemptsCompanion.insert(
            claimedName: claimedName,
            remoteIp: remoteIp,
            reason: reason,
            fingerprint: Value(fingerprint),
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  // ---------- Diagnostics ----------

  Stream<List<DiagnosticEvent>> watchDiagnosticEvents() {
    return (db.select(db.diagnosticEvents)
          ..orderBy([(t) => OrderingTerm.desc(t.timestampMs)])
          ..limit(SyncConstants.maxDiagnosticEventsStored))
        .watch();
  }

  Future<void> logDiagnostic(
    String category,
    String message, {
    String? detail,
  }) async {
    await db.into(db.diagnosticEvents).insert(
          DiagnosticEventsCompanion.insert(
            category: category,
            message: message,
            detail: Value(detail),
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> clearDiagnostics() async {
    await db.delete(db.diagnosticEvents).go();
  }
}
