import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../core/constants.dart';
import '../crypto/identity.dart';

/// QR code payload shared by PC (or phone) for instant zero-scan pairing + discovery escape hatch.
class PairingQrPayload {
  const PairingQrPayload({
    required this.deviceId,
    required this.name,
    required this.deviceType,
    required this.ips,
    required this.port,
    required this.token,
    required this.createdAtMs,
    this.relayUrl,
    this.relaySecret,
  });

  final String deviceId;
  final String name;
  final String deviceType;
  final List<String> ips;
  final int port;
  final String token;
  final int createdAtMs;
  final String? relayUrl;
  final String? relaySecret;

  String encode() => jsonEncode(<String, dynamic>{
        'app': 'bickysync',
        'v': SyncConstants.protocolVersion,
        'id': deviceId,
        'n': name,
        't': deviceType,
        'ips': ips,
        'p': port,
        'tk': token,
        'ts': createdAtMs,
        if (relayUrl != null && relayUrl!.isNotEmpty) 'ru': relayUrl,
        if (relaySecret != null && relaySecret!.isNotEmpty) 'rs': relaySecret,
      });

  static PairingQrPayload? tryDecode(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      if (map['app'] != 'bickysync') return null;
      final id = map['id'] as String?;
      final port = (map['p'] as num?)?.toInt();
      final ipsRaw = map['ips'];
      final token = map['tk'] as String?;
      if (id == null || port == null || ipsRaw is! List || token == null) {
        return null;
      }
      final ips = ipsRaw.whereType<String>().where((s) => s.isNotEmpty).toList();
      final relayUrl = map['ru'] as String?;
      final relaySecret = map['rs'] as String?;
      if (ips.isEmpty && (relayUrl == null || relayUrl.isEmpty)) {
        return null;
      }
      return PairingQrPayload(
        deviceId: id,
        name: (map['n'] as String?) ?? 'Sync device',
        deviceType: (map['t'] as String?) ?? 'other',
        ips: ips,
        port: port,
        token: token,
        createdAtMs: (map['ts'] as num?)?.toInt() ?? 0,
        relayUrl: relayUrl,
        relaySecret: relaySecret,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Active pairing prompt displayed to the user with a 6-digit SAS verification code.
class PendingPairingRequest {
  const PendingPairingRequest({
    required this.deviceId,
    required this.name,
    required this.deviceType,
    required this.remoteIp,
    required this.remotePort,
    required this.certFingerprint,
    required this.verificationCode,
    required this.isIncoming,
    required this.createdAt,
  });

  final String deviceId;
  final String name;
  final String deviceType;
  final String remoteIp;
  final int remotePort;
  final String certFingerprint;
  final String verificationCode;
  final bool isIncoming;
  final DateTime createdAt;

  String get formattedCode =>
      '${verificationCode.substring(0, 3)} ${verificationCode.substring(3)}';
}

class PairingTokenManager {
  String? _activeToken;
  DateTime? _expiresAt;
  final Random _rng = Random.secure();

  // Ambiguity-free alphabet (no 0/O/1/I) for human-typed 6-char relay pairing codes.
  static const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String generateShortPairCode() {
    final buf = StringBuffer();
    for (var i = 0; i < 6; i++) {
      buf.write(_codeAlphabet[_rng.nextInt(_codeAlphabet.length)]);
    }
    final raw = buf.toString();
    return '${raw.substring(0, 3)}-${raw.substring(3)}';
  }

  static String normalizeShortCode(String input) {
    return input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  /// Derives a deterministic 64-char hex relay secret from a 6-char pairing code.
  /// Always paired with 6-digit cert-bound SAS confirmation before pinning keys.
  static String deriveSecretFromShortCode(String code) {
    final normalized = normalizeShortCode(code);
    return sha256
        .convert(utf8.encode('bickysync-short-code-v1:$normalized'))
        .toString();
  }

  String issueToken({Duration ttl = const Duration(minutes: 10)}) {
    final bytes = List<int>.generate(12, (_) => _rng.nextInt(256));
    _activeToken = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    _expiresAt = DateTime.now().add(ttl);
    return _activeToken!;
  }

  bool verifyAndConsume(String? token) {
    if (token == null || _activeToken == null || _expiresAt == null) {
      return false;
    }
    if (DateTime.now().isAfter(_expiresAt!)) {
      _activeToken = null;
      _expiresAt = null;
      return false;
    }
    if (token == _activeToken) {
      _activeToken = null;
      _expiresAt = null;
      return true;
    }
    return false;
  }

  static String computeCode(String localFingerprint, String remoteFingerprint) {
    return DeviceIdentity.computeVerificationCode(
      localFingerprint,
      remoteFingerprint,
    );
  }
}
