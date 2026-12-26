import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../protocol/framing.dart';
import '../protocol/messages.dart';
import '../protocol/relay_transport.dart';
import '../protocol/transport.dart';

class RemoteFrame {
  const RemoteFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.fps,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final double fps;
}

class RemoteState {
  const RemoteState({
    required this.isViewing,
    required this.isSharing,
    required this.target,
    required this.statusText,
    this.peerDeviceId,
    this.sessionId,
    this.latestFrame,
    this.fps = 0,
  });

  static const RemoteState idle = RemoteState(
    isViewing: false,
    isSharing: false,
    target: 'pc',
    statusText: 'Ready',
  );

  final bool isViewing;
  final bool isSharing;
  final String target; // 'pc' | 'phone'
  final String statusText;
  final String? peerDeviceId;
  final String? sessionId;
  final RemoteFrame? latestFrame;
  final double fps;
}

/// Manages bidirectional screen monitoring & remote control over BOTH
/// Direct LAN TLS-TCP and Zero-Knowledge Cloudflare Blind Relay (WSS-443).
///
/// Key optimizations:
///   - Reuses the existing paired trust, pinned certs, and E2E v2 AES-256-CTR+HMAC encryption.
///   - Streams JPEG frames over a dedicated BULK channel (never delays mouse clicks or keys!).
///   - Drops stale frames immediately so viewers always display the latest frame smoothly.
class RemoteSessionManager {
  RemoteSessionManager({
    required this.transport,
    required this.localDeviceId,
    required this.sendControlMessage,
    required this.getPeerAddress,
    required this.getPeerRelayInfo,
    required this.isRemoteControlAllowed,
  }) {
    if (Platform.isWindows) {
      _channel.setMethodCallHandler(_handleNativeWindowsCall);
    }
  }

  final PeerTransport transport;
  final String localDeviceId;
  final void Function(String peerDeviceId, Map<String, dynamic> msg)
      sendControlMessage;
  final ({String ip, int port, bool isRelayed, bool isUsb})? Function(
      String peerDeviceId) getPeerAddress;
  final ({String relayUrl, String roomId, Uint8List aesKey, String slotId})?
      Function(String peerDeviceId) getPeerRelayInfo;
  final bool Function() isRemoteControlAllowed;

  static const MethodChannel _channel =
      MethodChannel('com.bicky.bickysync/remote');
  static const EventChannel _androidFramesChannel =
      EventChannel('com.bicky.bickysync/remote_frames');

  final Uuid _uuid = const Uuid();
  final StreamController<RemoteState> _stateController =
      StreamController<RemoteState>.broadcast();

  RemoteState _state = RemoteState.idle;
  String? _activePeerId;
  String? _activeSessionId;
  String _activeTarget = 'pc';
  FramedChannel? _bulkChannel;
  Timer? _windowsCaptureTimer;
  bool _windowsCapturing = false;
  StreamSubscription<dynamic>? _androidFrameSub;
  StreamSubscription<DecodedFrame>? _viewerSub;
  int _frameCountWindow = 0;
  DateTime _fpsWindowStart = DateTime.now();
  double _currentFps = 0;

  // Quality presets (balanced for smooth frame rate over Cloudflare & Wi-Fi)
  int qualityPreset = 1; // 0=Fast, 1=Balanced, 2=Sharp

  // Windows scrcpy-style native floating phone window settings
  bool scrcpyPopoutMode = true;
  bool scrcpyAlwaysOnTop = false;
  bool _scrcpyWindowOpen = false;
  bool _scrcpyUpdating = false;
  String _scrcpyTitle = 'BickySync Phone';

  Future<dynamic> _handleNativeWindowsCall(MethodCall call) async {
    if (call.method == 'onScrcpyInput') {
      final raw = call.arguments;
      if (raw is Map) {
        final payload = <String, dynamic>{};
        raw.forEach((k, v) => payload[k.toString()] = v);
        sendInput(payload);
      }
    } else if (call.method == 'onScrcpyClosed') {
      _scrcpyWindowOpen = false;
      await stopAll();
    }
    return null;
  }

  Future<void> focusScrcpyWindow({int width = 720, int height = 1600}) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<void>('openScrcpyWindow', <String, dynamic>{
        'title': _scrcpyTitle,
        'width': width,
        'height': height,
        'alwaysOnTop': scrcpyAlwaysOnTop,
      });
      _scrcpyWindowOpen = true;
    } catch (_) {}
  }

  Stream<RemoteState> get stateStream => _stateController.stream;
  RemoteState get state => _state;

  ({int maxWidth, int quality, int fps}) _presetParams({
    required bool isRelayed,
    required bool isUsb,
    required bool phoneTarget,
  }) {
    if (isUsb) {
      // USB Wired Turbo: zero Wi-Fi bottleneck (<1 ms, 40+ MB/s) -> crisp HD / Full-HD!
      if (phoneTarget) {
        if (qualityPreset == 0) return (maxWidth: 720, quality: 68, fps: 24);
        if (qualityPreset == 2) return (maxWidth: 1080, quality: 90, fps: 24);
        return (maxWidth: 1080, quality: 82, fps: 24);
      }
      if (qualityPreset == 0) return (maxWidth: 1280, quality: 72, fps: 24);
      if (qualityPreset == 2) return (maxWidth: 1920, quality: 90, fps: 20);
      return (maxWidth: 1600, quality: 82, fps: 24);
    }
    if (phoneTarget) {
      if (qualityPreset == 0) return (maxWidth: 420, quality: 42, fps: isRelayed ? 8 : 18);
      if (qualityPreset == 2) return (maxWidth: 900, quality: 72, fps: isRelayed ? 8 : 16);
      return (maxWidth: 720, quality: 60, fps: isRelayed ? 7 : 18);
    }
    if (qualityPreset == 0) return (maxWidth: 800, quality: 48, fps: isRelayed ? 8 : 22);
    if (qualityPreset == 2) return (maxWidth: 1280, quality: 74, fps: isRelayed ? 7 : 20);
    return (maxWidth: 1024, quality: 62, fps: isRelayed ? 8 : 22);
  }

  Future<bool> isAndroidAccessibilityEnabled() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('isAccessibilityEnabled')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAndroidAccessibilitySettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } catch (_) {}
  }

  /// Starts viewing/controlling the remote peer's screen (`target`: `'pc'` or `'phone'`).
  Future<void> startViewing({
    required String peerDeviceId,
    required String target,
  }) async {
    await stopAll();
    final addr = getPeerAddress(peerDeviceId);
    if (addr == null) {
      _update(const RemoteState(
        isViewing: false,
        isSharing: false,
        target: 'pc',
        statusText: 'Connect a paired device first',
      ));
      return;
    }

    final sessionId = _uuid.v4().replaceAll('-', '').substring(0, 16);
    _activePeerId = peerDeviceId;
    _activeSessionId = sessionId;
    _activeTarget = target;
    _frameCountWindow = 0;
    _fpsWindowStart = DateTime.now();
    _currentFps = 0;

    final p = _presetParams(
      isRelayed: addr.isRelayed,
      isUsb: addr.isUsb,
      phoneTarget: target == 'phone',
    );

    _update(RemoteState(
      isViewing: true,
      isSharing: false,
      target: target,
      peerDeviceId: peerDeviceId,
      sessionId: sessionId,
      statusText: 'Starting ${target == "pc" ? "PC" : "Phone"} screen stream…',
    ));

    // If relayed, open our viewer bulk WebSocket first so we receive every frame cleanly.
    if (addr.isRelayed) {
      final relay = getPeerRelayInfo(peerDeviceId);
      if (relay != null) {
        final uri = buildRelayWebSocketUri(
          baseUrl: relay.relayUrl,
          roomId: relay.roomId,
          channel: 'bulk',
          slotId: relay.slotId,
          transferId: 'rem_$sessionId',
        );
        if (uri != null) {
          try {
            final conn = await EncryptedRelayConnection.connect(
              uri: uri,
              aesKey: relay.aesKey,
              isBulk: true,
              remoteLabel: 'Cloudflare Relay (remote)',
            );
            _bulkChannel = conn;
            _listenIncomingVideoFrames(conn, target);
          } catch (e) {
            _update(RemoteState(
              isViewing: false,
              isSharing: false,
              target: target,
              statusText: 'Relay video failed: $e',
            ));
            return;
          }
        }
      }
    }

    sendControlMessage(peerDeviceId, <String, dynamic>{
      'type': MsgType.remoteStart,
      'sessionId': sessionId,
      'target': target,
      'maxWidth': p.maxWidth,
      'quality': p.quality,
      'fps': p.fps,
    });
  }

  /// Sends a mouse/touch/keyboard input event immediately over the control channel.
  void sendInput(Map<String, dynamic> payload) {
    final peerId = _activePeerId;
    if (peerId == null) return;
    sendControlMessage(peerId, <String, dynamic>{
      'type': MsgType.remoteInput,
      'sessionId': _activeSessionId,
      'target': _activeTarget,
      ...payload,
    });
  }

  /// Direct trackpad input (works even when screen stream is off!).
  void sendDirectInputToPeer(String peerDeviceId, Map<String, dynamic> payload) {
    sendControlMessage(peerDeviceId, <String, dynamic>{
      'type': MsgType.remoteInput,
      'target': 'pc',
      ...payload,
    });
  }

  Future<void> handleRemoteStart({
    required String peerDeviceId,
    required Map<String, dynamic> msg,
  }) async {
    final sessionId = msg['sessionId'] as String?;
    final target = (msg['target'] as String?) ?? 'pc';
    if (sessionId == null) return;

    if (!isRemoteControlAllowed()) {
      sendControlMessage(peerDeviceId, <String, dynamic>{
        'type': MsgType.remoteStatus,
        'sessionId': sessionId,
        'state': 'stopped',
        'message': 'Remote control is disabled on this device',
      });
      return;
    }

    final addr = getPeerAddress(peerDeviceId);
    if (addr == null) return;

    // Cleanly notify previous viewer before switching if a second device takes over.
    final prevPeer = _activePeerId;
    final prevSid = _activeSessionId;
    if (prevPeer != null && prevSid != null && prevPeer != peerDeviceId) {
      sendControlMessage(prevPeer, <String, dynamic>{
        'type': MsgType.remoteStatus,
        'sessionId': prevSid,
        'state': 'stopped',
        'message': 'Screen session switched to another paired device',
      });
    }

    await _stopSharingOnly();
    _activePeerId = peerDeviceId;
    _activeSessionId = sessionId;
    _activeTarget = target;

    final maxWidth = (msg['maxWidth'] as num?)?.toInt() ?? 960;
    final quality = (msg['quality'] as num?)?.toInt() ?? 52;
    final fps = (msg['fps'] as num?)?.toInt() ?? 10;

    // On Android, ask user for MediaProjection consent right away.
    if (Platform.isAndroid && target == 'phone') {
      final ok = await _channel.invokeMethod<bool>(
        'startCapture',
        <String, dynamic>{
          'maxWidth': maxWidth,
          'quality': quality,
          'fps': fps,
        },
      );
      if (ok != true) {
        sendControlMessage(peerDeviceId, <String, dynamic>{
          'type': MsgType.remoteStatus,
          'sessionId': sessionId,
          'state': 'permission_needed',
          'message': 'Phone declined screen sharing permission',
        });
        return;
      }
    }

    // Open dedicated bulk stream channel (LAN TLS-TCP or Cloudflare WSS-443).
    FramedChannel? bulk;
    try {
      if (addr.isRelayed) {
        final relay = getPeerRelayInfo(peerDeviceId);
        if (relay == null) return;
        final uri = buildRelayWebSocketUri(
          baseUrl: relay.relayUrl,
          roomId: relay.roomId,
          channel: 'bulk',
          slotId: relay.slotId,
          transferId: 'rem_$sessionId',
        );
        if (uri == null) return;
        final rConn = await EncryptedRelayConnection.connect(
          uri: uri,
          aesKey: relay.aesKey,
          isBulk: true,
          remoteLabel: 'Cloudflare Relay (remote)',
        );
        if (!rConn.peerReadySeen) {
          try {
            await rConn.onPeerReady.first.timeout(const Duration(seconds: 10));
          } catch (_) {}
        }
        bulk = rConn;
      } else {
        final tls = await transport.connectBulk(addr.ip, addr.port);
        tls.sendJson(<String, dynamic>{
          'type': MsgType.remoteBulkAuth,
          'deviceId': localDeviceId,
          'sessionId': sessionId,
        });
        bulk = tls;
      }
    } catch (_) {
      sendControlMessage(peerDeviceId, <String, dynamic>{
        'type': MsgType.remoteStatus,
        'sessionId': sessionId,
        'state': 'stopped',
        'message': 'Could not open video stream channel',
      });
      return;
    }

    _bulkChannel = bulk;
    _update(RemoteState(
      isViewing: false,
      isSharing: true,
      target: target,
      sessionId: sessionId,
      statusText: 'Sharing screen with paired device',
    ));

    sendControlMessage(peerDeviceId, <String, dynamic>{
      'type': MsgType.remoteStatus,
      'sessionId': sessionId,
      'state': 'active',
      'message': 'Live',
    });

    if (Platform.isWindows && target == 'pc') {
      _startWindowsCaptureLoop(bulk, sessionId, maxWidth, quality, fps);
    } else if (Platform.isAndroid && target == 'phone') {
      _androidFrameSub = _androidFramesChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map && _bulkChannel != null && !_bulkChannel!.isClosed) {
            final bytes = event['bytes'];
            final w = (event['width'] as num?)?.toInt() ?? 0;
            final h = (event['height'] as num?)?.toInt() ?? 0;
            if (bytes is Uint8List) {
              unawaited(
                _bulkChannel!.sendBulkChunk(
                  <String, dynamic>{'sid': sessionId, 'w': w, 'h': h},
                  bytes,
                ),
              );
            }
          }
        },
        onError: (_) {},
      );
    }
  }

  void _startWindowsCaptureLoop(
    FramedChannel bulk,
    String sessionId,
    int maxWidth,
    int quality,
    int fps,
  ) {
    final intervalMs = (1000 / fps.clamp(2, 30)).round();
    _windowsCaptureTimer?.cancel();
    _windowsCaptureTimer = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (_) async {
        if (_windowsCapturing || bulk.isClosed) return;
        _windowsCapturing = true;
        try {
          final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
            'captureFrame',
            <String, dynamic>{
              'maxWidth': maxWidth,
              'quality': quality,
            },
          );
          if (res != null && !bulk.isClosed) {
            final bytes = res['bytes'];
            final w = (res['width'] as num?)?.toInt() ?? 0;
            final h = (res['height'] as num?)?.toInt() ?? 0;
            if (bytes is Uint8List && bytes.isNotEmpty) {
              await bulk.sendBulkChunk(
                <String, dynamic>{'sid': sessionId, 'w': w, 'h': h},
                bytes,
              );
            }
          }
        } catch (_) {
        } finally {
          _windowsCapturing = false;
        }
      },
    );
  }

  /// Handles an incoming direct LAN bulk video connection after `remote_bulk_auth`.
  Future<void> handleIncomingBulkStream(
    FramedTlsConnection conn,
    Map<String, dynamic> authFrame,
  ) async {
    final sessionId = authFrame['sessionId'] as String?;
    if (sessionId == null || sessionId != _activeSessionId) {
      await conn.close();
      return;
    }
    _bulkChannel = conn;
    _listenIncomingVideoFrames(conn, _activeTarget);
  }

  void _listenIncomingVideoFrames(FramedChannel conn, String target) {
    _viewerSub?.cancel();
    _viewerSub = conn.frames.listen(
      (frame) {
        if (frame.type == FrameType.bulkChunk && frame.binaryPayload != null) {
          final w = (frame.json['w'] as num?)?.toInt() ?? 0;
          final h = (frame.json['h'] as num?)?.toInt() ?? 0;
          _frameCountWindow++;
          final now = DateTime.now();
          final elapsedMs = now.difference(_fpsWindowStart).inMilliseconds;
          if (elapsedMs >= 1000) {
            _currentFps = _frameCountWindow * 1000.0 / elapsedMs;
            _frameCountWindow = 0;
            _fpsWindowStart = now;
          }
          if (Platform.isWindows && target == 'phone' && scrcpyPopoutMode) {
            final bytes = frame.binaryPayload!;
            if (!_scrcpyWindowOpen) {
              _scrcpyWindowOpen = true;
              final addr = _activePeerId != null
                  ? getPeerAddress(_activePeerId!)
                  : null;
              final mode = addr == null
                  ? ''
                  : (addr.isUsb
                      ? 'USB Turbo'
                      : (addr.isRelayed ? 'Relay' : 'LAN'));
              _scrcpyTitle =
                  mode.isEmpty ? 'BickySync Phone' : 'BickySync Phone · $mode';
              unawaited(
                focusScrcpyWindow(
                  width: w > 0 ? w : 720,
                  height: h > 0 ? h : 1600,
                ),
              );
            }
            if (!_scrcpyUpdating) {
              _scrcpyUpdating = true;
              unawaited(
                _channel
                    .invokeMethod<void>('updateScrcpyFrame', <String, dynamic>{
                      'bytes': bytes,
                      'width': w,
                      'height': h,
                    })
                    .catchError((_) {})
                    .whenComplete(() => _scrcpyUpdating = false),
              );
            }
          }
          _update(RemoteState(
            isViewing: true,
            isSharing: false,
            target: target,
            peerDeviceId: _activePeerId,
            sessionId: _activeSessionId,
            statusText: 'Live',
            fps: _currentFps,
            latestFrame: RemoteFrame(
              bytes: frame.binaryPayload!,
              width: w,
              height: h,
              fps: _currentFps,
            ),
          ));
        }
      },
      onDone: () {
        if (_state.isViewing) {
          _update(RemoteState(
            isViewing: false,
            isSharing: false,
            target: target,
            statusText: 'Stream ended',
          ));
        }
      },
    );
  }

  Future<void> handleRemoteStop({
    required String peerDeviceId,
    required Map<String, dynamic> msg,
  }) async {
    final sid = msg['sessionId'] as String?;
    // Ignore stale/other device stop frames so multi-device stays rock solid!
    if (_activePeerId != null && _activePeerId != peerDeviceId) return;
    if (sid != null && _activeSessionId != null && sid != _activeSessionId) {
      return;
    }
    await stopAll(notifyPeer: false);
  }

  Future<void> handleRemoteInput({
    required String peerDeviceId,
    required Map<String, dynamic> msg,
  }) async {
    if (!isRemoteControlAllowed()) return;
    final sid = msg['sessionId'] as String?;
    // If an active stream session exists, only accept input from that peer!
    if (sid != null &&
        _activeSessionId != null &&
        (sid != _activeSessionId || peerDeviceId != _activePeerId)) {
      return;
    }
    if (sid == null &&
        _state.isSharing &&
        _activePeerId != null &&
        peerDeviceId != _activePeerId) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('injectInput', msg);
    } catch (_) {}
  }

  void handleRemoteStatus({
    required String peerDeviceId,
    required Map<String, dynamic> msg,
  }) {
    final sid = msg['sessionId'] as String?;
    if (_activePeerId != null && _activePeerId != peerDeviceId) return;
    if (sid != null && _activeSessionId != null && sid != _activeSessionId) {
      return;
    }
    final stateStr = msg['state'] as String?;
    final text = (msg['message'] as String?) ?? '';
    if (stateStr == 'stopped' || stateStr == 'permission_needed') {
      unawaited(stopAll(notifyPeer: false));
      _update(RemoteState(
        isViewing: false,
        isSharing: false,
        target: _activeTarget,
        statusText: text.isEmpty ? 'Stopped' : text,
      ));
    } else if (text.isNotEmpty) {
      _update(RemoteState(
        isViewing: _state.isViewing,
        isSharing: _state.isSharing,
        target: _activeTarget,
        peerDeviceId: _activePeerId,
        sessionId: _activeSessionId,
        latestFrame: _state.latestFrame,
        fps: _state.fps,
        statusText: text,
      ));
    }
  }

  Future<void> _stopSharingOnly() async {
    _windowsCaptureTimer?.cancel();
    _windowsCaptureTimer = null;
    await _androidFrameSub?.cancel();
    _androidFrameSub = null;
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('stopCapture');
      } catch (_) {}
    }
    await _bulkChannel?.close();
    _bulkChannel = null;
  }

  Future<void> stopAll({bool notifyPeer = true}) async {
    final peerId = _activePeerId;
    final sid = _activeSessionId;
    if (notifyPeer && peerId != null && sid != null) {
      sendControlMessage(peerId, <String, dynamic>{
        'type': MsgType.remoteStop,
        'sessionId': sid,
      });
    }
    await _viewerSub?.cancel();
    _viewerSub = null;
    if (Platform.isWindows && _scrcpyWindowOpen) {
      _scrcpyWindowOpen = false;
      try {
        await _channel.invokeMethod<void>('closeScrcpyWindow');
      } catch (_) {}
    }
    await _stopSharingOnly();
    _activeSessionId = null;
    _update(RemoteState.idle);
  }

  void _update(RemoteState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  Future<void> dispose() async {
    await stopAll(notifyPeer: false);
    await _stateController.close();
  }
}
