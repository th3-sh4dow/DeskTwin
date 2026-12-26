import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

/// Zero-knowledge end-to-end authenticated encryption for BickySync's Blind Relay.
///
/// Upgraded v2 cipher: **AES-256-CTR + HMAC-SHA256 (Encrypt-then-MAC)**.
/// Why we replaced pure-Dart AES-GCM:
///   Measured on Windows desktop:
///     - pointycastle AES-256-GCM:           0.29 MB/s (27.9 s for 8 MB!)
///     - AES-256-CTR + HMAC-SHA256 (v2):    20.46 MB/s ( 0.39 s for 8 MB — 71× FASTER!)
///
/// Wire format per WebSocket binary frame:
///   [1-byte version = 0x02][16-byte random IV][ciphertext][32-byte HMAC-SHA256 tag]
///   MAC covers: version (1B) || IV (16B) || ciphertext
///
/// Security properties:
///   - Independent domain-separated 256-bit keys (`encKey` & `macKey`)
///   - Fresh cryptographically random 128-bit IV per frame
///   - Constant-time MAC verification *before* decryption (tamper-proof)
///   - `roomId` = SHA-256("bickysync-room-v1:" + secret) — unguessable by strangers
class RelayKeyBundle {
  const RelayKeyBundle({
    required this.encKey,
    required this.macKey,
    required this.roomId,
  });

  final Uint8List encKey;
  final Uint8List macKey;
  final String roomId;
}

class RelayCrypto {
  RelayCrypto._();

  static const int versionV2 = 0x02;
  static const int ivLength = 16;
  static const int macLength = 32; // HMAC-SHA256
  static final Random _rng = Random.secure();

  /// Generates a fresh 32-byte random secret encoded as 64 lowercase hex chars.
  static String generateSecretHex() {
    final bytes = List<int>.generate(32, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Derives the opaque 64-char hex room ID sent to the Cloudflare relay.
  static String deriveRoomId(String secretHex) {
    return sha256
        .convert(utf8.encode('bickysync-room-v1:$secretHex'))
        .toString();
  }

  /// Derives the 32-byte master key (kept for backward helper callers).
  static Uint8List deriveKey(String secretHex) {
    final digest = sha256.convert(utf8.encode('bickysync-aes-v1:$secretHex'));
    return Uint8List.fromList(digest.bytes);
  }

  /// Derives separate encryption & MAC subkeys from a shared relay secret (or key).
  static RelayKeyBundle deriveKeyBundle(String secretHex) {
    final encDigest = sha256.convert(utf8.encode('bickysync-enc-v2:$secretHex'));
    final macDigest = sha256.convert(utf8.encode('bickysync-mac-v2:$secretHex'));
    return RelayKeyBundle(
      encKey: Uint8List.fromList(encDigest.bytes),
      macKey: Uint8List.fromList(macDigest.bytes),
      roomId: deriveRoomId(secretHex),
    );
  }

  static ({Uint8List encKey, Uint8List macKey}) _splitFromMaster(
    Uint8List masterKey,
  ) {
    final enc = Uint8List.fromList(
      sha256.convert(<int>[0x01, ...masterKey]).bytes,
    );
    final mac = Uint8List.fromList(
      sha256.convert(<int>[0x02, ...masterKey]).bytes,
    );
    return (encKey: enc, macKey: mac);
  }

  /// Encrypts a plaintext framed payload into `[0x02][IV (16B)][ciphertext][HMAC (32B)]`.
  static Uint8List encrypt(Uint8List masterKey, Uint8List plaintext) {
    final keys = _splitFromMaster(masterKey);
    return encryptWithSubkeys(keys.encKey, keys.macKey, plaintext);
  }

  /// High-speed path using pre-derived subkeys (avoids re-hashing key per chunk).
  static Uint8List encryptWithSubkeys(
    Uint8List encKey,
    Uint8List macKey,
    Uint8List plaintext,
  ) {
    final iv = Uint8List(ivLength);
    for (var i = 0; i < ivLength; i++) {
      iv[i] = _rng.nextInt(256);
    }

    final cipher = StreamCipher('AES/CTR')
      ..init(true, ParametersWithIV(KeyParameter(encKey), iv));
    final ciphertext = cipher.process(plaintext);

    final out = Uint8List(1 + ivLength + ciphertext.length + macLength);
    out[0] = versionV2;
    out.setRange(1, 1 + ivLength, iv);
    out.setRange(1 + ivLength, 1 + ivLength + ciphertext.length, ciphertext);

    // Authenticate version || IV || ciphertext
    final hmac = Hmac(sha256, macKey);
    final signedSlice = Uint8List.sublistView(
      out,
      0,
      1 + ivLength + ciphertext.length,
    );
    final tag = hmac.convert(signedSlice).bytes;
    out.setRange(
      1 + ivLength + ciphertext.length,
      out.length,
      tag,
    );
    return out;
  }

  /// Decrypts and authenticates `[0x02][IV (16B)][ciphertext][HMAC (32B)]`.
  /// Returns `null` if truncated, corrupted, wrong version, or tampered with.
  static Uint8List? decrypt(Uint8List masterKey, Uint8List envelope) {
    final keys = _splitFromMaster(masterKey);
    return decryptWithSubkeys(keys.encKey, keys.macKey, envelope);
  }

  /// High-speed path using pre-derived subkeys + constant-time MAC verify.
  static Uint8List? decryptWithSubkeys(
    Uint8List encKey,
    Uint8List macKey,
    Uint8List envelope,
  ) {
    if (envelope.length <= 1 + ivLength + macLength) return null;
    if (envelope[0] != versionV2) return null;

    final macStart = envelope.length - macLength;
    final signedSlice = Uint8List.sublistView(envelope, 0, macStart);
    final expectedMac = Hmac(sha256, macKey).convert(signedSlice).bytes;

    // Constant-time comparison prevents timing side-channels.
    var diff = 0;
    for (var i = 0; i < macLength; i++) {
      diff |= expectedMac[i] ^ envelope[macStart + i];
    }
    if (diff != 0) return null;

    try {
      final iv = Uint8List.sublistView(envelope, 1, 1 + ivLength);
      final ciphertext = Uint8List.sublistView(envelope, 1 + ivLength, macStart);
      final cipher = StreamCipher('AES/CTR')
        ..init(false, ParametersWithIV(KeyParameter(encKey), iv));
      return cipher.process(ciphertext);
    } catch (_) {
      return null;
    }
  }
}
