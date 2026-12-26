import 'dart:convert';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:bickysync/core/hlc.dart';
import 'package:bickysync/core/latency_stats.dart';
import 'package:bickysync/crypto/identity.dart';
import 'package:bickysync/crypto/relay_crypto.dart';
import 'package:bickysync/engine/clipboard_manager.dart';
import 'package:bickysync/engine/pairing_manager.dart';
import 'package:bickysync/protocol/framing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HLC (Hybrid Logical Clock)', () {
    test('ticks forward monotonically even when physical clock regresses', () {
      var h = Hlc.zero('devA');
      h = Hlc.tick(h, 'devA', nowMs: 1000);
      expect(h.wallMs, 1000);
      expect(h.counter, 0);

      // Clock jumps backward to 900 ms
      final h2 = Hlc.tick(h, 'devA', nowMs: 900);
      expect(h2.wallMs, 1000);
      expect(h2.counter, 1);
      expect(h2.isAfter(h), isTrue);
    });

    test('deterministic tiebreak by deviceId when wallMs and counter match', () {
      const a = Hlc(wallMs: 5000, counter: 2, deviceId: 'device_a');
      const b = Hlc(wallMs: 5000, counter: 2, deviceId: 'device_b');
      expect(b.isAfter(a), isTrue);
      expect(a.isAfter(b), isFalse);
    });

    test('merge handles remote clock ahead of local wall clock', () {
      const local = Hlc(wallMs: 1000, counter: 1, deviceId: 'devA');
      const remote = Hlc(wallMs: 5000, counter: 3, deviceId: 'devB');
      final merged = Hlc.merge(local, remote, 'devA', nowMs: 1005);
      expect(merged.wallMs, 5000);
      expect(merged.counter, 4);
      expect(merged.isAfter(remote), isTrue);
      expect(merged.isAfter(local), isTrue);
    });

    test('parse round-trip preserves fields', () {
      const original = Hlc(wallMs: 1700000000123, counter: 7, deviceId: 'abc:123');
      final parsed = Hlc.parse(original.toString());
      expect(parsed, original);
    });
  });

  group('LatencyStats percentiles', () {
    test('reports accurate p50, p95, p99, max', () {
      final stats = LatencyStats(capacity: 100);
      for (var i = 1; i <= 100; i++) {
        stats.addSampleMs(i.toDouble());
      }
      final snap = stats.snapshot();
      expect(snap.count, 100);
      expect(snap.lastMs, 100.0);
      expect(snap.p50Ms, closeTo(50.0, 1.0));
      expect(snap.p95Ms, closeTo(95.0, 1.0));
      expect(snap.p99Ms, closeTo(99.0, 1.0));
      expect(snap.maxMs, 100.0);
    });
  });

  group('FrameCodec & FrameDecoder', () {
    test('handles fragmented reads and coalesced JSON frames', () {
      final f1 = FrameCodec.encodeJson({'type': 'ping', 'ts': 12345});
      final f2 = FrameCodec.encodeJson({'type': 'op', 'seq': 9, 'body': 'hello'});
      final combined = Uint8List.fromList([...f1, ...f2]);

      final decoder = FrameDecoder(maxFrameBytes: 64 * 1024);
      final received = <DecodedFrame>[];

      // Feed 3 bytes at a time to simulate extreme TCP fragmentation
      for (var i = 0; i < combined.length; i += 3) {
        final end = (i + 3).clamp(0, combined.length);
        received.addAll(decoder.addBytes(combined.sublist(i, end)));
      }

      expect(received.length, 2);
      expect(received[0].json['type'], 'ping');
      expect(received[0].json['ts'], 12345);
      expect(received[1].json['type'], 'op');
      expect(received[1].json['body'], 'hello');
    });

    test('round-trips bulk binary chunk frames cleanly', () {
      final payload = Uint8List.fromList(List.generate(5000, (i) => i % 251));
      final encoded = FrameCodec.encodeBulkChunk(
        {'tid': 'tx-1', 'off': 1024},
        payload,
      );

      final decoder = FrameDecoder(maxFrameBytes: 1024 * 1024);
      final frames = decoder.addBytes(encoded);
      expect(frames.length, 1);
      expect(frames[0].type, FrameType.bulkChunk);
      expect(frames[0].json['tid'], 'tx-1');
      expect(frames[0].json['off'], 1024);
      expect(frames[0].binaryPayload, payload);
    });
  });

  group('Pairing & Security', () {
    test('SAS verification code is symmetric regardless of order', () {
      const fpA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const fpB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      final code1 = DeviceIdentity.computeVerificationCode(fpA, fpB);
      final code2 = DeviceIdentity.computeVerificationCode(fpB, fpA);
      expect(code1, code2);
      expect(code1.length, 6);
    });

    test('QR payload encodes and decodes cleanly', () {
      const qr = PairingQrPayload(
        deviceId: 'deadbeef12345678',
        name: 'Bicky-PC',
        deviceType: 'desktop',
        ips: ['192.168.1.10', '100.80.1.2'],
        port: 53318,
        token: 'tok-xyz',
        createdAtMs: 1700000000000,
      );
      final decoded = PairingQrPayload.tryDecode(qr.encode());
      expect(decoded, isNotNull);
      expect(decoded!.deviceId, qr.deviceId);
      expect(decoded.ips, qr.ips);
      expect(decoded.port, qr.port);
      expect(decoded.token, qr.token);
      expect(PairingQrPayload.tryDecode(jsonEncode({'foo': 'bar'})), isNull);
    });
  });

  group('Clipboard sensitive filter', () {
    test('flags OTPs, private keys, and API tokens', () {
      expect(ClipboardSyncManager.looksSensitive('482910'), isTrue);
      expect(ClipboardSyncManager.looksSensitive('sk-proj-12345678901234567890'), isTrue);
      expect(ClipboardSyncManager.looksSensitive('-----BEGIN PRIVATE KEY-----\nabc'), isTrue);
      expect(ClipboardSyncManager.looksSensitive('Meet me at 5pm for coffee'), isFalse);
      expect(ClipboardSyncManager.looksSensitive('https://flutter.dev'), isFalse);
    });
  });

  group('RelayCrypto (AES-256-GCM E2E Blind Relay)', () {
    test('encrypt/decrypt round-trip preserves exact bytes and rejects tampering', () {
      final secret = RelayCrypto.generateSecretHex();
      expect(secret.length, 64);

      final key = RelayCrypto.deriveKey(secret);
      final roomId = RelayCrypto.deriveRoomId(secret);
      expect(roomId.length, 64);
      expect(roomId, isNot(secret));

      final plain = Uint8List.fromList(utf8.encode('secret note over Cloudflare relay!'));
      final enc = RelayCrypto.encrypt(key, plain);
      expect(enc[0], RelayCrypto.versionV2);
      expect(enc.length, greaterThan(plain.length + RelayCrypto.ivLength + RelayCrypto.macLength));

      final dec = RelayCrypto.decrypt(key, enc);
      expect(dec, plain);

      // Tamper with one byte -> constant-time HMAC-SHA256 MUST reject it
      final tampered = Uint8List.fromList(enc);
      tampered[tampered.length - 1] ^= 0xFF;
      expect(RelayCrypto.decrypt(key, tampered), isNull);

      // Tamper with ciphertext byte -> MUST reject it
      final tamperedBody = Uint8List.fromList(enc);
      tamperedBody[RelayCrypto.ivLength + 2] ^= 0x01;
      expect(RelayCrypto.decrypt(key, tamperedBody), isNull);

      // Wrong key -> MUST reject it
      final wrongKey = RelayCrypto.deriveKey(RelayCrypto.generateSecretHex());
      expect(RelayCrypto.decrypt(wrongKey, enc), isNull);
    });

    test('short 6-char pair code normalizes dashes/case consistently', () {
      final mgr = PairingTokenManager();
      final code = mgr.generateShortPairCode();
      expect(code.length, 7); // XXX-YYY
      expect(code[3], '-');

      final s1 = PairingTokenManager.deriveSecretFromShortCode(code);
      final s2 = PairingTokenManager.deriveSecretFromShortCode(
        code.replaceAll('-', '').toLowerCase(),
      );
      expect(s1.length, 64);
      expect(s1, s2);
    });
  });

  group('ECDSA challenge-response inside TLS 1.3', () {
    DeviceIdentity makeIdentity(String cn) {
      final pair = CryptoUtils.generateEcKeyPair(curve: 'prime256v1');
      final privKey = pair.privateKey as ECPrivateKey;
      final pubKey = pair.publicKey as ECPublicKey;
      final csr = X509Utils.generateEccCsrPem({'CN': cn, 'O': 'BickySync'}, privKey, pubKey);
      final certPem = X509Utils.generateSelfSignedCertificate(privKey, csr, 365);
      final keyPem = CryptoUtils.encodeEcPrivateKeyToPem(privKey);
      final fp = DeviceIdentity.fingerprintFromPem(certPem);
      return DeviceIdentity(
        deviceId: fp,
        certPem: certPem,
        privateKeyPem: keyPem,
        certFingerprintHex: fp,
        epochId: DeviceIdentity.generateEpochId(),
      );
    }

    test('verifies valid signature and rejects tampered challenge or wrong cert', () {
      final alice = makeIdentity('alice');
      final bob = makeIdentity('bob');

      final sig = alice.signChallenge(bob.certFingerprintHex);
      expect(
        DeviceIdentity.verifyChallenge(
          certPem: alice.certPem,
          challenge: bob.certFingerprintHex,
          sigHex: sig,
        ),
        isTrue,
      );
      // Tampered challenge must fail
      expect(
        DeviceIdentity.verifyChallenge(
          certPem: alice.certPem,
          challenge: '${bob.certFingerprintHex}x',
          sigHex: sig,
        ),
        isFalse,
      );
      // Wrong cert must fail
      expect(
        DeviceIdentity.verifyChallenge(
          certPem: bob.certPem,
          challenge: bob.certFingerprintHex,
          sigHex: sig,
        ),
        isFalse,
      );
    });
  });
}
