/// Typed protocol message names and error vocabulary.
/// Mirrors KDE Connect v8 + LocalSend v2.2 + Syncthing BEP v1 patterns.
library;

class MsgType {
  MsgType._();

  // Session & identity (re-verified INSIDE TLS)
  static const String hello = 'hello';
  static const String ping = 'ping';
  static const String pong = 'pong';
  static const String error = 'error';

  // Pairing (distinct types, NEVER a toggle — report §6.1)
  static const String pairRequest = 'pair_request';
  static const String pairAccept = 'pair_accept';
  static const String pairReject = 'pair_reject';
  static const String unpair = 'unpair';

  // Notes op-log sync (Syncthing checkpoint delta-index pattern)
  static const String checkpoint = 'checkpoint';
  static const String op = 'op';
  static const String ops = 'ops';
  static const String ack = 'ack';
  static const String requestFullSync = 'request_full_sync';

  // Ephemeral clipboard (never op-logged — report §7 & §8.4)
  static const String clipboard = 'clipboard';

  // Two-phase file transfer (LocalSend prepare -> token -> bulk upload -> SHA-256)
  static const String fileOffer = 'file_offer';
  static const String fileAccept = 'file_accept';
  static const String fileReject = 'file_reject';
  static const String fileCancel = 'file_cancel';
  static const String fileDone = 'file_done';

  // Auxiliary bulk connection binding
  static const String bulkAuth = 'bulk_auth';

  // Remote screen monitoring & control (control channel signals + bulk JPEG stream)
  static const String remoteStart = 'remote_start';
  static const String remoteStop = 'remote_stop';
  static const String remoteInput = 'remote_input';
  static const String remoteStatus = 'remote_status';
  static const String remoteBulkAuth = 'remote_bulk_auth';
}

/// Small explicit error vocabulary mapped to user-friendly guidance.
class SyncErrorCode {
  SyncErrorCode._();

  static const String unauthorized = '401_unauthorized';
  static const String rejected = '403_rejected';
  static const String busy = '409_busy';
  static const String rateLimited = '429_rate_limited';
  static const String checksumMismatch = '422_checksum_mismatch';
  static const String versionTooOld = '426_version_too_old';
  static const String identityMismatch = '403_identity_mismatch';
}

/// Connection channel type header sent right after TLS handshake.
class ChannelKind {
  ChannelKind._();

  static const String control = 'control';
  static const String bulk = 'bulk';
}

/// Sync operation envelope for immutable, idempotent op-log replication.
class SyncOpEnvelope {
  const SyncOpEnvelope({
    required this.opId,
    required this.originDeviceId,
    required this.seq,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.hlc,
    required this.payload,
  });

  final String opId;
  final String originDeviceId;
  final int seq;
  final String entityType; // 'note'
  final String entityId;
  final String action; // 'upsert' | 'delete'
  final String hlc; // encoded Hlc
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'opId': opId,
        'originDeviceId': originDeviceId,
        'seq': seq,
        'entityType': entityType,
        'entityId': entityId,
        'action': action,
        'hlc': hlc,
        'payload': payload,
      };

  factory SyncOpEnvelope.fromJson(Map<String, dynamic> json) => SyncOpEnvelope(
        opId: json['opId'] as String,
        originDeviceId: json['originDeviceId'] as String,
        seq: (json['seq'] as num).toInt(),
        entityType: json['entityType'] as String,
        entityId: json['entityId'] as String,
        action: json['action'] as String,
        hlc: json['hlc'] as String,
        payload: Map<String, dynamic>.from(
          (json['payload'] as Map?) ?? const <String, dynamic>{},
        ),
      );
}
