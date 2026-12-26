import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';

import '../core/constants.dart';
import 'secret_store.dart';

/// Holds this device's long-lived cryptographic identity.
/// Uses a self-signed X.509 certificate with CN == deviceId (KDE Connect / Syncthing model).
/// deviceId is the SHA-256 hex digest of the DER-encoded certificate bytes.
class DeviceIdentity {
  DeviceIdentity({
    required this.deviceId,
    required this.certPem,
    required this.privateKeyPem,
    required this.certFingerprintHex,
    required this.epochId,
  });

  final String deviceId;
  final String certPem;
  final String privateKeyPem;
  final String certFingerprintHex;
  final String epochId;

  /// Short display ID (first 12 hex chars uppercase).
  String get shortId => deviceId.substring(0, 12).toUpperCase();

  /// Derives a deterministic 6-digit SAS verification code from BOTH peer cert fingerprints.
  /// Both devices compute the exact same code regardless of who initiated pairing.
  static String computeVerificationCode(String fpA, String fpB) {
    final normalized = [
      fpA.replaceAll(':', '').toLowerCase(),
      fpB.replaceAll(':', '').toLowerCase(),
    ]..sort();
    final digest = sha256.convert(utf8.encode('${normalized[0]}|${normalized[1]}'));
    final bytes = digest.bytes;
    final value = ((bytes[0] << 24) |
            (bytes[1] << 16) |
            (bytes[2] << 8) |
            bytes[3]) &
        0x7fffffff;
    final sixDigit = value % 1000000;
    return sixDigit.toString().padLeft(6, '0');
  }

  /// Extracts SHA-256 hex fingerprint from an X509Certificate DER representation.
  static String fingerprintFromX509(X509Certificate cert) {
    return sha256.convert(cert.der).toString();
  }

  /// Extracts SHA-256 hex fingerprint from a PEM certificate string.
  static String fingerprintFromPem(String pem) {
    final der = _pemToDer(pem);
    return sha256.convert(der).toString();
  }

  /// Extracts CN value from an X509Certificate subject string (e.g. "/CN=abc123").
  static String? extractCommonName(String subject) {
    final match = RegExp(r'CN=([^,/]+)').firstMatch(subject);
    return match?.group(1)?.trim();
  }

  /// Signs a challenge string with this device's ECDSA secp256r1 private key.
  /// Used inside TLS 1.3 so dart:io servers (which lack `onBadCertificate`)
  /// still get cryptographic mutual proof of client identity.
  String signChallenge(String challenge) {
    final privKey = CryptoUtils.ecPrivateKeyFromPem(privateKeyPem);
    final sig = CryptoUtils.ecSign(
      privKey,
      Uint8List.fromList(utf8.encode(challenge)),
      algorithmName: 'SHA-256/ECDSA',
    );
    return '${sig.r.toRadixString(16)}:${sig.s.toRadixString(16)}';
  }

  /// Verifies that `sigHex` was produced by the private key matching `certPem`.
  static bool verifyChallenge({
    required String certPem,
    required String challenge,
    required String sigHex,
  }) {
    try {
      final parts = sigHex.split(':');
      if (parts.length != 2) return false;
      final r = BigInt.parse(parts[0], radix: 16);
      final s = BigInt.parse(parts[1], radix: 16);
      final sig = ECSignature(r, s);
      final x509 = X509Utils.x509CertificateFromPem(certPem);
      final spkiHex = x509.tbsCertificate?.subjectPublicKeyInfo.bytes;
      if (spkiHex == null || spkiHex.isEmpty) return false;
      final spkiBytes = _hexToBytes(spkiHex);
      final pubKey = CryptoUtils.ecPublicKeyFromDerBytes(spkiBytes);
      return CryptoUtils.ecVerify(
        pubKey,
        Uint8List.fromList(utf8.encode(challenge)),
        sig,
        algorithm: 'SHA-256/ECDSA',
      );
    } catch (_) {
      return false;
    }
  }

  static Uint8List _hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  /// Generates a fresh cryptographic random 64-bit hex epoch ID (Syncthing index_id pattern).
  static String generateEpochId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(8, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Creates a dart:io SecurityContext configured with this device's cert & key.
  SecurityContext buildSecurityContext() {
    final ctx = SecurityContext(withTrustedRoots: false);
    ctx.useCertificateChainBytes(utf8.encode(certPem));
    ctx.usePrivateKeyBytes(utf8.encode(privateKeyPem));
    return ctx;
  }

  static Uint8List _pemToDer(String pem) {
    final lines = pem
        .split(RegExp(r'\r?\n'))
        .where((l) => !l.startsWith('-----') && l.trim().isNotEmpty)
        .join();
    return Uint8List.fromList(base64Decode(lines));
  }
}

class IdentityManager {
  IdentityManager({SecureKeyStore? storage})
      : _storage = storage ?? SecureKeyStore();

  final SecureKeyStore _storage;

  Future<DeviceIdentity> loadOrCreate() async {
    final savedCert = await _readSecret(SyncConstants.keyCertPem);
    final savedKey = await _readSecret(SyncConstants.keyPrivateKeyPem);
    var savedEpoch = await _readSecret(SyncConstants.keyEpochId);

    if (savedCert != null &&
        savedCert.contains('BEGIN CERTIFICATE') &&
        savedKey != null &&
        savedKey.contains('PRIVATE KEY')) {
      final fp = DeviceIdentity.fingerprintFromPem(savedCert);
      if (savedEpoch == null || savedEpoch.isEmpty) {
        savedEpoch = DeviceIdentity.generateEpochId();
        await _writeSecret(SyncConstants.keyEpochId, savedEpoch);
      }
      return DeviceIdentity(
        deviceId: fp,
        certPem: savedCert,
        privateKeyPem: savedKey,
        certFingerprintHex: fp,
        epochId: savedEpoch,
      );
    }

    // Generate a fresh ECDSA secp256r1 (prime256v1) self-signed certificate.
    // Fast to generate (<50 ms) and ideal for TLS 1.3 on both Windows & Android.
    final pair = CryptoUtils.generateEcKeyPair(curve: 'prime256v1');
    final privKey = pair.privateKey as ECPrivateKey;
    final pubKey = pair.publicKey as ECPublicKey;

    final provisionalCn = _randomHex(16);
    final dn = <String, String>{
      'CN': provisionalCn,
      'O': 'BickySync',
    };

    final csr = X509Utils.generateEccCsrPem(dn, privKey, pubKey);
    final certPem = X509Utils.generateSelfSignedCertificate(
      privKey,
      csr,
      3650, // 10 years validity
      sans: <String>['localhost'],
    );

    final fp = DeviceIdentity.fingerprintFromPem(certPem);
    final keyPem = CryptoUtils.encodeEcPrivateKeyToPem(privKey);
    final epochId = DeviceIdentity.generateEpochId();

    await _writeSecret(SyncConstants.keyDeviceId, fp);
    await _writeSecret(SyncConstants.keyCertPem, certPem);
    await _writeSecret(SyncConstants.keyPrivateKeyPem, keyPem);
    await _writeSecret(SyncConstants.keyEpochId, epochId);

    return DeviceIdentity(
      deviceId: fp,
      certPem: certPem,
      privateKeyPem: keyPem,
      certFingerprintHex: fp,
      epochId: epochId,
    );
  }

  /// Regenerates epochId when the local DB is wiped/reset so peers perform full resync.
  Future<String> rotateEpochId() async {
    final epochId = DeviceIdentity.generateEpochId();
    await _writeSecret(SyncConstants.keyEpochId, epochId);
    return epochId;
  }

  Future<String?> _readSecret(String key) async {
    try {
      return await _storage.read(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSecret(String key, String value) async {
    await _storage.write(key, value);
  }

  static String _randomHex(int byteCount) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteCount, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
