import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../core/constants.dart';
import '../crypto/relay_crypto.dart';
import 'framing.dart';

/// Builds a normalized `wss://` WebSocket URI for the Cloudflare Blind Relay.
Uri? buildRelayWebSocketUri({
  required String baseUrl,
  required String roomId,
  required String channel, // 'control' | 'bulk'
  required String slotId,
  String? transferId,
}) {
  final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.isEmpty) return null;

  var normalized = trimmed;
  if (normalized.startsWith('https://')) {
    normalized = 'wss://${normalized.substring(8)}';
  } else if (normalized.startsWith('http://')) {
    normalized = 'ws://${normalized.substring(7)}';
  } else if (!normalized.startsWith('wss://') &&
      !normalized.startsWith('ws://')) {
    normalized = 'wss://$normalized';
  }

  final uri = Uri.tryParse('$normalized/ws/$roomId');
  if (uri == null || uri.host.isEmpty) return null;

  return uri.replace(
    queryParameters: <String, String>{
      'ch': channel,
      'sid': slotId,
      if (transferId != null && transferId.isNotEmpty) 'tid': transferId,
    },
  );
}

/// Abstract bidirectional framed channel shared by direct TLS-TCP and
/// E2E AES-256-GCM Cloudflare Blind Relay connections.
abstract class FramedChannel {
  Stream<DecodedFrame> get frames;
  bool get isClosed;
  bool get isRelayed;
  String get remoteLabel;

  void sendJson(Map<String, dynamic> message);
  Future<void> sendBulkChunk(
    Map<String, dynamic> header,
    Uint8List chunk, {
    bool flush = false,
  });
  Future<void> flush();
  Future<void> close();
}

/// Encrypted WebSocket connection through the Cloudflare Blind Relay (port 443 WSS).
///
/// Key reliability guarantee:
///   Uses a **queued frame buffer** (single-subscription `StreamController`) and
///   remembers `peerReadySeen` so NO frame (`hello`, `pair_request`, `op`, etc.)
///   is EVER dropped during async awaits like DPAPI writes or DB lookups.
class EncryptedRelayConnection implements FramedChannel {
  EncryptedRelayConnection._({
    required this.socket,
    required this.aesKey,
    required this.isBulk,
    required this.remoteLabel,
    required int maxFrameBytes,
  })  : _encKey = Uint8List.fromList(
          sha256.convert(<int>[0x01, ...aesKey]).bytes,
        ),
        _macKey = Uint8List.fromList(
          sha256.convert(<int>[0x02, ...aesKey]).bytes,
        ),
        _decoder = FrameDecoder(maxFrameBytes: maxFrameBytes) {
    _sub = socket.listen(
      (dynamic data) {
        if (data is String) {
          if (data == 'pong') {
            _lastPongAt = DateTime.now();
          } else if (data == 'peer_ready') {
            _peerReadySeen = true;
            _lastPongAt = DateTime.now();
            if (!_peerReadyController.isClosed) {
              _peerReadyController.add(null);
            }
          } else if (data == 'peer_left') {
            if (!_peerLeftController.isClosed) {
              _peerLeftController.add(null);
            }
          }
          return;
        }
        if (data is List<int>) {
          final bytes = data is Uint8List ? data : Uint8List.fromList(data);
          final plain = RelayCrypto.decryptWithSubkeys(_encKey, _macKey, bytes);
          if (plain == null) {
            // Invalid HMAC tag / tampered ciphertext — drop safely.
            return;
          }
          _lastPongAt = DateTime.now();
          try {
            final decoded = _decoder.addBytes(plain);
            for (final frame in decoded) {
              if (_activeHandler != null) {
                _activeHandler!(frame);
              } else {
                _pendingFrames.addLast(frame);
              }
              if (!_framesController.isClosed) {
                _framesController.add(frame);
              }
            }
          } catch (_) {
            unawaited(close());
          }
        }
      },
      onDone: () {
        _closed = true;
        _pingTimer?.cancel();
        if (!_framesController.isClosed) _framesController.close();
        if (!_peerReadyController.isClosed) _peerReadyController.close();
        if (!_peerLeftController.isClosed) _peerLeftController.close();
        _onClosed?.call();
      },
      onError: (_) {
        unawaited(close());
      },
    );

    // 15s edge ping keeps Cloudflare WSS alive past WARP/NAT idle timeouts.
    _pingTimer = Timer.periodic(SyncConstants.relayEdgePingInterval, (_) {
      if (_closed) return;
      if (DateTime.now().difference(_lastPongAt) > const Duration(seconds: 70)) {
        unawaited(close());
        return;
      }
      try {
        socket.add('ping');
      } catch (_) {
        unawaited(close());
      }
    });
  }

  final WebSocket socket;
  final Uint8List aesKey;
  final Uint8List _encKey;
  final Uint8List _macKey;
  final bool isBulk;
  @override
  final String remoteLabel;

  final FrameDecoder _decoder;
  // Single-subscription controller buffers every frame until listened to (zero drops!).
  final StreamController<DecodedFrame> _framesController =
      StreamController<DecodedFrame>();
  final StreamController<void> _peerReadyController =
      StreamController<void>.broadcast();
  final StreamController<void> _peerLeftController =
      StreamController<void>.broadcast();
  final Queue<DecodedFrame> _pendingFrames = Queue<DecodedFrame>();
  void Function(DecodedFrame frame)? _activeHandler;
  void Function()? _onClosed;
  bool _peerReadySeen = false;
  DateTime _lastPongAt = DateTime.now();

  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  bool _closed = false;

  @override
  Stream<DecodedFrame> get frames => _framesController.stream;
  Stream<void> get onPeerReady => _peerReadyController.stream;
  Stream<void> get onPeerLeft => _peerLeftController.stream;
  bool get peerReadySeen => _peerReadySeen;
  DateTime get lastPongAt => _lastPongAt;

  /// Attaches a lossless message handler and IMMEDIATELY drains any buffered frames
  /// that arrived while waiting on async DB/DPAPI operations.
  void attachMessageHandler(
    void Function(DecodedFrame frame) onFrame, {
    void Function()? onClosed,
  }) {
    _activeHandler = onFrame;
    _onClosed = onClosed;
    while (_pendingFrames.isNotEmpty) {
      onFrame(_pendingFrames.removeFirst());
    }
    if (_closed && onClosed != null) {
      onClosed();
    }
  }

  /// Waits for the very next frame losslessly (never drops subsequent frames!).
  Future<DecodedFrame> nextFrame({required Duration timeout}) {
    if (_pendingFrames.isNotEmpty) {
      return Future.value(_pendingFrames.removeFirst());
    }
    final completer = Completer<DecodedFrame>();
    final prevHandler = _activeHandler;
    Timer? timer;
    timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        _activeHandler = prevHandler;
        completer.completeError(
          TimeoutException('Timed out waiting for relay frame', timeout),
        );
      }
    });
    _activeHandler = (DecodedFrame frame) {
      if (!completer.isCompleted) {
        timer?.cancel();
        _activeHandler = prevHandler;
        completer.complete(frame);
      } else {
        _pendingFrames.addLast(frame);
      }
    };
    return completer.future;
  }

  @override
  bool get isClosed => _closed;
  @override
  bool get isRelayed => true;

  static Future<EncryptedRelayConnection> connect({
    required Uri uri,
    required Uint8List aesKey,
    required bool isBulk,
    required String remoteLabel,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final ws = await WebSocket.connect(uri.toString()).timeout(timeout);
    ws.pingInterval = null; // We use app-level edge "ping" text frames.
    return EncryptedRelayConnection._(
      socket: ws,
      aesKey: aesKey,
      isBulk: isBulk,
      remoteLabel: remoteLabel,
      maxFrameBytes: isBulk
          ? SyncConstants.maxBulkFrameBytes
          : SyncConstants.maxControlFrameBytes,
    );
  }

  @override
  void sendJson(Map<String, dynamic> message) {
    if (_closed) return;
    final plain = FrameCodec.encodeJson(message);
    final encrypted = RelayCrypto.encryptWithSubkeys(_encKey, _macKey, plain);
    try {
      socket.add(encrypted);
    } catch (_) {}
  }

  @override
  Future<void> sendBulkChunk(
    Map<String, dynamic> header,
    Uint8List chunk, {
    bool flush = false,
  }) async {
    if (_closed) return;
    final plain = FrameCodec.encodeBulkChunk(header, chunk);
    final encrypted = RelayCrypto.encryptWithSubkeys(_encKey, _macKey, plain);
    try {
      socket.add(encrypted);
    } catch (_) {}
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pingTimer?.cancel();
    await _sub?.cancel();
    try {
      await socket.close(1000, 'bye').timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!_framesController.isClosed) await _framesController.close();
    if (!_peerReadyController.isClosed) await _peerReadyController.close();
    if (!_peerLeftController.isClosed) await _peerLeftController.close();
    _onClosed?.call();
  }
}
