import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// Notes table — local DB is the single source of truth; UI streams from here.
class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  TextColumn get hlc => text()();
  IntColumn get updatedAtMs => integer()();
  TextColumn get originDeviceId => text()();
  /// When non-null, marks this row as a preserved conflict copy of another note.
  TextColumn get conflictOfId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Immutable, idempotent op-log table with per-origin monotonic sequence numbers.
class SyncOps extends Table {
  TextColumn get opId => text()();
  TextColumn get originDeviceId => text()();
  IntColumn get seq => integer()();
  TextColumn get entityType => text()(); // 'note'
  TextColumn get entityId => text()();
  TextColumn get action => text()(); // 'upsert' | 'delete'
  TextColumn get hlc => text()();
  TextColumn get payloadJson => text()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

/// Paired & pinned peer records (cert fingerprint pinning + candidate address book).
class Peers extends Table {
  TextColumn get deviceId => text()();
  TextColumn get name => text()();
  TextColumn get deviceType => text()(); // 'desktop' | 'mobile' | 'other'
  TextColumn get certFingerprint => text()();
  TextColumn get lastKnownIp => text().nullable()();
  TextColumn get tailscaleIp => text().nullable()();
  IntColumn get lastKnownPort => integer().withDefault(const Constant(53318))();
  TextColumn get lastInterface => text().nullable()();
  TextColumn get lastEpochId => text().nullable()();
  IntColumn get lastAckedSeq => integer().withDefault(const Constant(0))();
  IntColumn get highestProtoVersion => integer().withDefault(const Constant(1))();
  BoolColumn get autoAcceptFiles => boolean().withDefault(const Constant(true))();
  IntColumn get pairedAtMs => integer()();
  IntColumn get lastSeenMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {deviceId};
}

/// File transfer history & live progress table.
class FileTransfers extends Table {
  TextColumn get transferId => text()();
  TextColumn get peerDeviceId => text()();
  TextColumn get peerName => text()();
  TextColumn get direction => text()(); // 'send' | 'receive'
  TextColumn get fileName => text()();
  TextColumn get localPath => text()();
  IntColumn get totalBytes => integer()();
  IntColumn get transferredBytes => integer().withDefault(const Constant(0))();
  TextColumn get sha256Hex => text().nullable()();
  /// 'offered' | 'active' | 'verifying' | 'completed' | 'failed' | 'rejected' | 'cancelled'
  TextColumn get status => text()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get completedAtMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {transferId};
}

/// Intrusion visibility: unknown/rejected connection attempts on shared Wi-Fi.
class RejectedAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get claimedName => text()();
  TextColumn get remoteIp => text()();
  TextColumn get fingerprint => text().nullable()();
  TextColumn get reason => text()();
  IntColumn get timestampMs => integer()();
}

/// Diagnostic events for the discovery & connection state machine.
class DiagnosticEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get category => text()(); // 'discovery' | 'transport' | 'security' | 'sync' | 'file'
  TextColumn get message => text()();
  TextColumn get detail => text().nullable()();
  IntColumn get timestampMs => integer()();
}

/// Simple key-value app settings persisted in SQLite.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Notes,
    SyncOps,
    Peers,
    FileTransfers,
    RejectedAttempts,
    DiagnosticEvents,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_sync_ops_origin_seq '
            'ON sync_ops (origin_device_id, seq)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_notes_updated '
            'ON notes (updated_at_ms DESC)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transfers_created '
            'ON file_transfers (created_at_ms DESC)',
          );
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationSupportDirectory();
    await dbFolder.create(recursive: true);
    final file = File(p.join(dbFolder.path, 'bickysync.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
