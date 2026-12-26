import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';

import '../core/constants.dart';
import '../core/latency_stats.dart';
import '../core/platform_info.dart';
import '../crypto/identity.dart';
import '../crypto/relay_crypto.dart';
import '../crypto/secret_store.dart';
import '../data/database.dart';
import '../data/repositories.dart';
import '../discovery/discovery_service.dart';
import '../discovery/udp_announcer.dart';
import '../platform/notifier.dart';
import '../platform/usb_tunnel.dart';
import '../protocol/framing.dart';
import '../protocol/messages.dart';
import '../protocol/relay_transport.dart';
import '../protocol/transport.dart';
import 'clipboard_manager.dart';
import 'file_transfer_manager.dart';
import 'note_sync_manager.dart';
import 'pairing_manager.dart';
import 'remote_session_manager.dart';

enum SessionStatus { disconnected, connecting, handshaking, syncing, live }

class PeerSessionState {
  const PeerSessionState({
    required this.deviceId,
    required this.name,
    required this.deviceType,
    required this.remoteIp,
    required this.remotePort,
    required this.status,
    required this.connectedAt,
    required this.lastActivityAt,
    required this.capabilities,
    this.isRelayed = false,
    this.isUsb = false,
    this.lastRttMs,
  });

  final String deviceId;
  final String name;
  final String deviceType;
  final String remoteIp;
  final int remotePort;
  final SessionStatus status;
  final DateTime connectedAt;
  final DateTime lastActivityAt;
  final List<String> capabilities;
  final bool isRelayed;
  final bool isUsb;
  final double? lastRttMs;
}

class SyncEngineSnapshot {
  const SyncEngineSnapshot({
    required this.isRunning,
    required this.boundPort,
    required this.deviceName,
    required this.shortDeviceId,
    required this.sessions,
    required this.pendingPairings,
    required this.rttLatency,
    required this.opSyncLatency,
    required this.lastClipboardBanner,
    required this.lastSyncAt,
    required this.discoveryStatus,
    required this.lastActiveRung,
    required this.isPairingMode,
    this.relayUrl = '',
  });

  final bool isRunning;
  final int? boundPort;
  final String deviceName;
  final String shortDeviceId;
  final List<PeerSessionState> sessions;
  final List<PendingPairingRequest> pendingPairings;
  final LatencySnapshot rttLatency;
  final LatencySnapshot opSyncLatency;
  final String? lastClipboardBanner;
  final DateTime? lastSyncAt;
  final String discoveryStatus;
  final String? lastActiveRung;
  final bool isPairingMode;
  final String relayUrl;

  bool get hasLivePeer => sessions.any((s) => s.status == SessionStatus.live);
  PeerSessionState? get primarySession =>
      sessions.isNotEmpty ? sessions.first : null;
}

class _ActivePeerSession {
  _ActivePeerSession({
    required this.conn,
    required this.deviceId,
    required this.name,
    required this.deviceType,
    required this.certFingerprint,
    required this.remoteIp,
    required this.remotePort,
    required this.capabilities,
    required this.isPaired,
  });

  final FramedChannel conn;
  final String deviceId;
  String name;
  String deviceType;
  final String certFingerprint;
  final String remoteIp;
  final int remotePort;
  List<String> capabilities;
  bool isPaired;
  SessionStatus status = SessionStatus.handshaking;
  final DateTime connectedAt = DateTime.now();
  DateTime lastActivityAt = DateTime.now();
  double? lastRttMs;
  int? lastPingSentUs;
  int _pendingAckCount = 0;
  int _lastAppliedSeq = 0;
  Timer? _ackTimer;
  StreamSubscription<DecodedFrame>? frameSub;
  StreamSubscription<void>? relayReadySub;
  StreamSubscription<void>? relayLeftSub;

  PeerSessionState toState() => PeerSessionState(
        deviceId: deviceId,
        name: name,
        deviceType: deviceType,
        remoteIp: remoteIp,
        remotePort: remotePort,
        status: status,
        connectedAt: connectedAt,
        lastActivityAt: lastActivityAt,
        capabilities: capabilities,
        isRelayed: conn.isRelayed,
        isUsb: remoteIp == '127.0.0.1' && !conn.isRelayed,
        lastRttMs: lastRttMs,
      );
}

/// Core long-lived local-first sync engine.
/// Owns TLS server, discovery ladder, pairing, heartbeat, op-log sync,
/// clipboard sync, and dedicated bulk file transfers.
class SyncEngine {
  SyncEngine({
    required this.repository,
    required this.identity,
  });

  final SyncRepository repository;
  final DeviceIdentity identity;

  late final PeerTransport transport;
  late final UdpAnnouncer announcer;
  late final DiscoveryService discovery;
  late final NoteSyncManager noteSync;
  late final ClipboardSyncManager clipboardSync;
  late final FileTransferManager fileTransfers;
  late final RemoteSessionManager remote;
  late final UsbTunnelManager usbTunnel;
  final PairingTokenManager tokenManager = PairingTokenManager();
  final SecureKeyStore _secretStore = SecureKeyStore();

  final LatencyStats _rttStats = LatencyStats();
  final LatencyStats _opSyncStats = LatencyStats();

  final Map<String, _ActivePeerSession> _sessions = {};
  final Map<String, _ActivePeerSession> _unpairedPendingSessions = {};
  final Map<String, PendingPairingRequest> _pendingPairings = {};
  final Map<String, String> _relaySecrets = {};
  final Map<String, DateTime> _lastDialAttempt = {};
  final Map<String, DateTime> _lastIncomingFromIp = {};
  final Set<String> _diallingKeys = {};
  final Set<String> _relayConnectingIds = {};

  final StreamController<SyncEngineSnapshot> _stateController =
      StreamController<SyncEngineSnapshot>.broadcast();
  final StreamController<String> _toastController =
      StreamController<String>.broadcast();

  StreamSubscription<FramedTlsConnection>? _incomingSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<ReceivedFileEvent>? _fileReceivedSub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  Timer? _relayFallbackTimer;

  bool _running = false;
  String _deviceName = PlatformInfo.defaultDeviceName;
  String _relayUrl = SyncConstants.defaultRelayUrl;
  String? _activePairingQrSecret;
  String? _activeShortPairCode;
  EncryptedRelayConnection? _activePairingRelayConn;
  EncryptedRelayConnection? _activeCodeRelayConn;
  bool _autoSendClipboard = true;
  bool _sensitiveClipboardFilter = true;
  bool _allowRemoteControl = true;
  String? _lastClipboardBanner;
  DateTime? _lastSyncAt;
  int _reconnectBackoffIdx = 0;

  Stream<SyncEngineSnapshot> get stateStream => _stateController.stream;
  Stream<String> get toastStream => _toastController.stream;
  String get deviceName => _deviceName;
  String get relayUrl => _relayUrl;
  String? get activeShortPairCode => _activeShortPairCode;
  int? get boundPort => transport.boundPort;
  String get _localSlotId =>
      identity.deviceId.length >= 16 ? identity.deviceId.substring(0, 16) : identity.deviceId;

  SyncEngineSnapshot get snapshot => SyncEngineSnapshot(
        isRunning: _running,
        boundPort: transport.boundPort,
        deviceName: _deviceName,
        shortDeviceId: identity.shortId,
        sessions: _sessions.values.map((s) => s.toState()).toList(),
        pendingPairings: _pendingPairings.values.toList(),
        rttLatency: _rttStats.snapshot(),
        opSyncLatency: _opSyncStats.snapshot(),
        lastClipboardBanner: _lastClipboardBanner,
        lastSyncAt: _lastSyncAt,
        discoveryStatus: discovery.lastStatusText,
        lastActiveRung: discovery.lastActiveRung,
        isPairingMode: discovery.isPairingMode,
        relayUrl: _relayUrl,
      );

  Future<void> start() async {
    if (_running) return;
    _running = true;

    // Load persisted preferences
    _deviceName =
        await repository.getSetting('device_name') ?? PlatformInfo.defaultDeviceName;
    _relayUrl =
        (await repository.getSetting(SyncConstants.keyRelayUrl))?.trim() ??
            SyncConstants.defaultRelayUrl;
    _autoSendClipboard =
        await repository.getBoolSetting('auto_send_clipboard', defaultValue: true);
    _sensitiveClipboardFilter = await repository.getBoolSetting(
      'sensitive_clipboard_filter',
      defaultValue: true,
    );
    _allowRemoteControl = await repository.getBoolSetting(
      'allow_remote_control',
      defaultValue: true,
    );
    final customDir = await repository.getSetting('download_dir');

    // Load cached E2E relay secrets for already-paired peers.
    for (final peer in await repository.getAllPeers()) {
      final sec = await _secretStore.read(
        '${SyncConstants.keyRelaySecretPrefix}${peer.deviceId}',
      );
      if (sec != null && sec.isNotEmpty) {
        _relaySecrets[peer.deviceId] = sec;
      }
    }

    transport = RawTlsTcpTransport(identity: identity);
    final port = await transport.startServer();

    announcer = UdpAnnouncer(
      localDeviceId: identity.deviceId,
      getLocalName: () => _deviceName,
      getTcpPort: () => transport.boundPort ?? 0,
      isPairingMode: () => discovery.isPairingMode,
    );

    discovery = DiscoveryService(
      announcer: announcer,
      repository: repository,
      onCandidate: _handleDiscoveredCandidate,
    );

    noteSync = NoteSyncManager(
      repository: repository,
      localDeviceId: identity.deviceId,
      sendLiveOp: _broadcastLiveOp,
      sendOpsBatch: _sendOpsBatchToPeer,
      onOpAppliedLatencyMs: (ms) {
        _opSyncStats.addSampleMs(ms);
        _lastSyncAt = DateTime.now();
        _emitState();
      },
    );
    await noteSync.init();

    clipboardSync = ClipboardSyncManager(
      sendClipboardText: _broadcastClipboard,
      onClipboardReceived: (text, fromName) {
        final preview = text.length > 42 ? '${text.substring(0, 42)}…' : text;
        _lastClipboardBanner = 'Copied from $fromName: "$preview"';
        _lastSyncAt = DateTime.now();
        _emitToast('Clipboard updated from $fromName');
        _emitState();
      },
      isAutoSendEnabled: () => _autoSendClipboard && snapshot.hasLivePeer,
      isSensitiveFilterEnabled: () => _sensitiveClipboardFilter,
    );

    fileTransfers = FileTransferManager(
      repository: repository,
      transport: transport,
      localDeviceId: identity.deviceId,
      sendControlMessage: _sendControlToPeer,
      getPeerAddress: (peerId) {
        final s = _sessions[peerId];
        if (s == null) return null;
        return (
          ip: s.remoteIp,
          port: s.remotePort,
          isRelayed: s.conn.isRelayed,
        );
      },
      getPeerRelayInfo: (peerId) {
        if (_relayUrl.isEmpty) return null;
        final secret = _relaySecrets[peerId];
        if (secret == null || secret.isEmpty) return null;
        return (
          relayUrl: _relayUrl,
          roomId: RelayCrypto.deriveRoomId(secret),
          aesKey: RelayCrypto.deriveKey(secret),
          slotId: _localSlotId,
        );
      },
      shouldAutoAcceptFromPeer: (peerId) async {
        final peer = await repository.getPeerById(peerId);
        return peer?.autoAcceptFiles ?? true;
      },
    );
    fileTransfers.setCustomDownloadDir(customDir);

    remote = RemoteSessionManager(
      transport: transport,
      localDeviceId: identity.deviceId,
      sendControlMessage: _sendControlToPeer,
      getPeerAddress: (peerId) {
        final s = _sessions[peerId];
        if (s == null) return null;
        return (
          ip: s.remoteIp,
          port: s.remotePort,
          isRelayed: s.conn.isRelayed,
          isUsb: !s.conn.isRelayed && s.remoteIp == '127.0.0.1',
        );
      },
      getPeerRelayInfo: (peerId) {
        if (_relayUrl.isEmpty) return null;
        final secret = _relaySecrets[peerId];
        if (secret == null || secret.isEmpty) return null;
        return (
          relayUrl: _relayUrl,
          roomId: RelayCrypto.deriveRoomId(secret),
          aesKey: RelayCrypto.deriveKey(secret),
          slotId: _localSlotId,
        );
      },
      isRemoteControlAllowed: () => _allowRemoteControl,
    );

    // Trigger native OS notification (heads-up banner on Android / Toast on Windows)
    // the moment any file finishes arriving and passes SHA-256 verification!
    _fileReceivedSub = fileTransfers.receivedFilesStream.listen((evt) {
      unawaited(
        AppNotifier.showFileReceived(
          fileName: evt.fileName,
          localPath: evt.localPath,
          peerName: evt.peerName,
          totalBytes: evt.totalBytes,
        ),
      );
    });

    _incomingSub = transport.incomingControl.listen(_handleIncomingConnection);

    await repository.logDiagnostic(
      'transport',
      'TLS-TCP server listening on port $port',
      detail: 'Device ID ${identity.shortId}',
    );

    await discovery.start();
    clipboardSync.startDesktopWatcher();

    // Heartbeat timer: ping every 25s, declare dead after 75s silence (report §4.5).
    _heartbeatTimer = Timer.periodic(
      SyncConstants.heartbeatInterval,
      (_) => _runHeartbeat(),
    );

    // Watch network interface changes -> immediate reconnect burst.
    _connectivitySub = Connectivity().onConnectivityChanged.listen((_) {
      unawaited(discovery.triggerSearch(reason: 'network_change'));
      _scheduleRelayFallback();
    });

    // If paired peers aren't reachable on LAN within a few seconds, fall back to
    // the zero-knowledge Cloudflare Blind Relay (WSS port 443).
    _scheduleRelayFallback();

    // Auto-detect USB cable (`adb forward` + `adb reverse`) for <1 ms Wired Turbo mode!
    usbTunnel = UsbTunnelManager(
      onTunnelReady: _tryUpgradeToUsbTunnel,
    );
    unawaited(usbTunnel.start());

    _emitState();
  }

  /// Tier-1 transport: upgrades EVERY plugged-in Android phone on its own USB
  /// forwarded port (`127.0.0.1:53328`, `53329`, …) so 2+ phones stay live
  /// simultaneously without colliding!
  Future<void> _tryUpgradeToUsbTunnel(List<int> localPorts) async {
    if (!_running) return;
    final peers = await repository.getAllPeers();
    for (final localPort in localPorts) {
      // Skip if this exact USB port is already bound to a live USB session.
      final portBound = _sessions.values.any(
        (s) =>
            !s.conn.isRelayed &&
            s.remoteIp == '127.0.0.1' &&
            s.remotePort == localPort,
      );
      if (portBound) continue;

      for (final peer in peers) {
        final current = _sessions[peer.deviceId];
        if (current != null &&
            !current.conn.isRelayed &&
            current.remoteIp == '127.0.0.1') {
          continue; // This peer already has its own USB tunnel!
        }
        try {
          await _dialPeer(
            host: '127.0.0.1',
            port: localPort,
            expectedDeviceId: peer.deviceId,
            initiatePair: false,
          );
          break; // Port matched this peer — move to next USB port!
        } catch (e) {
          await repository.logDiagnostic(
            'usb',
            'USB dial attempt failed',
            detail: '127.0.0.1:$localPort -> $e',
          );
        }
      }
    }
  }

  Future<void> connectUsbNow() async {
    await usbTunnel.checkNow(autoDial: true);
    if (!snapshot.sessions.any((s) => s.isUsb)) {
      _emitToast('No USB phone ready yet — enable USB Debugging & open BickySync on phone');
    }
  }

  // ---------- Public actions ----------

  Future<void> setRelayUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    _relayUrl = cleaned;
    await repository.setSetting(SyncConstants.keyRelayUrl, cleaned);
    await repository.logDiagnostic(
      'relay',
      cleaned.isEmpty ? 'Cloudflare relay disabled' : 'Cloudflare relay configured',
      detail: cleaned.isEmpty ? null : cleaned,
    );
    if (cleaned.isNotEmpty) {
      unawaited(_connectMissingPeersViaRelay());
    }
    _emitState();
  }

  Future<void> setDeviceName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _deviceName = trimmed;
    await repository.setSetting('device_name', trimmed);
    _emitState();
  }

  bool get allowRemoteControl => _allowRemoteControl;

  Future<void> setAllowRemoteControl(bool enabled) async {
    _allowRemoteControl = enabled;
    await repository.setSetting('allow_remote_control', enabled.toString());
    if (!enabled) {
      await remote.stopAll(notifyPeer: true);
    }
    _emitState();
  }

  Future<void> setAutoSendClipboard(bool enabled) async {
    _autoSendClipboard = enabled;
    await repository.setSetting('auto_send_clipboard', enabled.toString());
    _emitState();
  }

  Future<void> setSensitiveClipboardFilter(bool enabled) async {
    _sensitiveClipboardFilter = enabled;
    await repository.setSetting(
      'sensitive_clipboard_filter',
      enabled.toString(),
    );
    _emitState();
  }

  Future<void> setDownloadDir(String path) async {
    await repository.setSetting('download_dir', path.trim());
    fileTransfers.setCustomDownloadDir(path.trim());
  }

  Future<PairingQrPayload> generatePairingQr() async {
    final ifaces = await PlatformInfo.listIpv4Interfaces();
    final ips = ifaces.map((i) => i.ipv4).toList();
    discovery.setPairingMode(true);
    String? qrSecret;
    if (_relayUrl.isNotEmpty) {
      qrSecret = RelayCrypto.generateSecretHex();
      _activePairingQrSecret = qrSecret;
      _activeShortPairCode = tokenManager.generateShortPairCode();
      // Listen on BOTH the high-entropy QR room AND the short 6-char code room
      // so pairing works via camera QR OR by typing the 6-char code!
      unawaited(_openPairingRelayListener(qrSecret, isShortCode: false));
      unawaited(
        _openPairingRelayListener(
          PairingTokenManager.deriveSecretFromShortCode(_activeShortPairCode!),
          isShortCode: true,
        ),
      );
    }
    _emitState();
    return PairingQrPayload(
      deviceId: identity.deviceId,
      name: _deviceName,
      deviceType: PlatformInfo.deviceType,
      ips: ips,
      port: transport.boundPort ?? SyncConstants.defaultControlPort,
      token: tokenManager.issueToken(),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      relayUrl: _relayUrl.isNotEmpty ? _relayUrl : null,
      relaySecret: qrSecret,
    );
  }

  Future<void> connectFromQr(PairingQrPayload qr) async {
    if (qr.deviceId == identity.deviceId) return;
    _emitToast('QR scanned — connecting to ${qr.name}…');
    await repository.logDiagnostic(
      'discovery',
      'QR scanned for ${qr.name}',
      detail: 'LAN ${qr.ips.length} IP(s), relay=${qr.relayUrl != null}',
    );

    // Persist relay URL & secret from QR if present (enables remote/isolated Wi-Fi pairing!).
    if (qr.relayUrl != null &&
        qr.relayUrl!.isNotEmpty &&
        qr.relaySecret != null &&
        qr.relaySecret!.isNotEmpty) {
      if (_relayUrl.isEmpty) {
        await setRelayUrl(qr.relayUrl!);
      }
      await _saveRelaySecret(qr.deviceId, qr.relaySecret!);
    }

    // Rung 1: Race LAN / Tailscale direct IPs in parallel (fast 1.8s timeout so
    // isolated campus/hostel Wi-Fi falls back to Cloudflare Relay immediately!).
    final lanSuccess = await _tryQrLanAddresses(qr);
    if (lanSuccess) return;

    // Rung 2: Fallback straight to Cloudflare Blind Relay (E2E AES-256-GCM over WSS-443)!
    final activeRelay = (qr.relayUrl != null && qr.relayUrl!.isNotEmpty)
        ? qr.relayUrl!
        : _relayUrl;
    final activeSecret = (qr.relaySecret != null && qr.relaySecret!.isNotEmpty)
        ? qr.relaySecret!
        : _relaySecrets[qr.deviceId];
    if (activeRelay.isNotEmpty &&
        activeSecret != null &&
        activeSecret.isNotEmpty) {
      _emitToast('LAN blocked — connecting via Cloudflare E2E Relay…');
      await _dialViaRelay(
        relayBaseUrl: activeRelay,
        secretHex: activeSecret,
        expectedDeviceId: qr.deviceId,
        expectedName: qr.name,
        expectedType: qr.deviceType,
        pairToken: qr.token,
        initiatePair: true,
      );
      return;
    }

    _emitToast('Could not reach ${qr.name}. Check Wi-Fi / Firewall / Relay URL.');
  }

  Future<bool> _tryQrLanAddresses(PairingQrPayload qr) async {
    if (qr.ips.isEmpty) return false;
    final completer = Completer<bool>();
    var remaining = qr.ips.length;
    for (final ip in qr.ips) {
      unawaited(() async {
        try {
          await _dialPeer(
            host: ip,
            port: qr.port,
            expectedDeviceId: qr.deviceId,
            pairToken: qr.token,
            initiatePair: true,
          );
          if (!completer.isCompleted) completer.complete(true);
        } catch (e) {
          await repository.logDiagnostic(
            'discovery',
            'QR candidate failed: $ip:${qr.port}',
            detail: e.toString(),
          );
        } finally {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(false);
          }
        }
      }());
    }
    return completer.future.timeout(
      const Duration(milliseconds: 2200),
      onTimeout: () => false,
    );
  }

  Future<void> _saveRelaySecret(String peerDeviceId, String secretHex) async {
    _relaySecrets[peerDeviceId] = secretHex;
    await _secretStore.write(
      '${SyncConstants.keyRelaySecretPrefix}$peerDeviceId',
      secretHex,
    );
  }

  /// Pairs via a human-typed 6-character code (e.g. `K7M-4P9`) over the Cloudflare Blind Relay.
  Future<void> connectWithShortCode(String rawCode) async {
    final normalized = PairingTokenManager.normalizeShortCode(rawCode);
    if (normalized.length != 6) {
      _emitToast('Enter a valid 6-character code (e.g. K7M-4P9)');
      return;
    }
    if (_relayUrl.isEmpty) {
      _emitToast('Set Cloudflare Relay URL in Settings first');
      return;
    }
    final secretHex = PairingTokenManager.deriveSecretFromShortCode(normalized);
    final pretty = '${normalized.substring(0, 3)}-${normalized.substring(3)}';
    _emitToast('Connecting via Cloudflare Relay (code $pretty)…');
    await repository.logDiagnostic(
      'relay',
      'Joining Cloudflare E2E Relay with code $pretty',
    );
    await _dialViaRelay(
      relayBaseUrl: _relayUrl,
      secretHex: secretHex,
      expectedDeviceId: '',
      expectedName: 'PC ($pretty)',
      expectedType: 'desktop',
      initiatePair: true,
    );
  }

  Future<void> _openPairingRelayListener(
    String secretHex, {
    bool isShortCode = false,
  }) async {
    if (_relayUrl.isEmpty) return;
    // Close any previous unused listener socket of the same type cleanly.
    final prev = isShortCode ? _activeCodeRelayConn : _activePairingRelayConn;
    if (isShortCode) {
      _activeCodeRelayConn = null;
    } else {
      _activePairingRelayConn = null;
    }
    if (prev != null) {
      unawaited(prev.close());
    }

    final roomId = RelayCrypto.deriveRoomId(secretHex);
    final aesKey = RelayCrypto.deriveKey(secretHex);
    final uri = buildRelayWebSocketUri(
      baseUrl: _relayUrl,
      roomId: roomId,
      channel: 'control',
      slotId: _localSlotId,
    );
    if (uri == null) return;
    try {
      final conn = await EncryptedRelayConnection.connect(
        uri: uri,
        aesKey: aesKey,
        isBulk: false,
        remoteLabel: 'Cloudflare Relay (WSS-443)',
      );
      if (isShortCode) {
        _activeCodeRelayConn = conn;
      } else {
        _activePairingRelayConn = conn;
      }
      await repository.logDiagnostic(
        'relay',
        isShortCode
            ? 'Listening on Cloudflare E2E Relay for code ${_activeShortPairCode ?? ""}'
            : 'Listening on Cloudflare E2E Relay for QR pair',
      );
      if (conn.peerReadySeen) {
        conn.sendJson(_buildHelloMessage());
      }
      final readySub = conn.onPeerReady.listen((_) {
        if (!conn.isClosed) {
          conn.sendJson(_buildHelloMessage());
        }
      });

      // Lossless single-frame wait — subsequent frames (like pair_request) stay queued!
      conn.nextFrame(timeout: SyncConstants.pairingWindowDuration).then(
        (firstFrame) async {
          await readySub.cancel();
          if (isShortCode && identical(_activeCodeRelayConn, conn)) {
            _activeCodeRelayConn = null;
          } else if (!isShortCode && identical(_activePairingRelayConn, conn)) {
            _activePairingRelayConn = null;
          }
          if (firstFrame.type == FrameType.json &&
              firstFrame.json['type'] == MsgType.hello) {
            final remoteId = firstFrame.json['deviceId'] as String?;
            if (remoteId != null && remoteId.isNotEmpty) {
              await _saveRelaySecret(remoteId, secretHex);
              await _attachRelaySession(
                conn: conn,
                hello: firstFrame.json,
                initiatePair: false,
                secretHex: secretHex,
              );
            }
          }
        },
        onError: (_) async {
          await readySub.cancel();
          await conn.close();
        },
      );
    } catch (e) {
      await repository.logDiagnostic(
        'relay',
        'Pairing relay listener failed',
        detail: e.toString(),
      );
    }
  }

  void _scheduleRelayFallback() {
    _relayFallbackTimer?.cancel();
    if (_relayUrl.isEmpty || !_running) return;
    _relayFallbackTimer = Timer(SyncConstants.relayFallbackDelay, () {
      if (_running && _relayUrl.isNotEmpty) {
        unawaited(_connectMissingPeersViaRelay());
      }
    });
  }

  Future<void> _connectMissingPeersViaRelay() async {
    if (_relayUrl.isEmpty || !_running) return;
    final peers = await repository.getAllPeers();
    for (final peer in peers) {
      if (_sessions.containsKey(peer.deviceId)) continue;
      if (_relayConnectingIds.contains(peer.deviceId)) continue;
      final secret = _relaySecrets[peer.deviceId];
      if (secret == null || secret.isEmpty) continue;
      _relayConnectingIds.add(peer.deviceId);
      unawaited(
        _dialViaRelay(
          relayBaseUrl: _relayUrl,
          secretHex: secret,
          expectedDeviceId: peer.deviceId,
          expectedName: peer.name,
          expectedType: peer.deviceType,
          initiatePair: false,
        ).whenComplete(() => _relayConnectingIds.remove(peer.deviceId)),
      );
    }
  }

  Future<void> _dialViaRelay({
    required String relayBaseUrl,
    required String secretHex,
    required String expectedDeviceId,
    required String expectedName,
    required String expectedType,
    String? pairToken,
    required bool initiatePair,
  }) async {
    final roomId = RelayCrypto.deriveRoomId(secretHex);
    final aesKey = RelayCrypto.deriveKey(secretHex);
    final uri = buildRelayWebSocketUri(
      baseUrl: relayBaseUrl,
      roomId: roomId,
      channel: 'control',
      slotId: _localSlotId,
    );
    if (uri == null) return;

    try {
      final conn = await EncryptedRelayConnection.connect(
        uri: uri,
        aesKey: aesKey,
        isBulk: false,
        remoteLabel: 'Cloudflare Relay (WSS-443)',
      );
      conn.sendJson(_buildHelloMessage());

      // Also resend hello once the peer signals `peer_ready`.
      final readySub = conn.onPeerReady.listen((_) {
        if (!conn.isClosed) {
          conn.sendJson(_buildHelloMessage());
        }
      });

      final helloFrame = await conn.nextFrame(
        timeout: initiatePair
            ? const Duration(seconds: 25)
            : const Duration(seconds: 55),
      );
      await readySub.cancel();

      if (helloFrame.type != FrameType.json ||
          helloFrame.json['type'] != MsgType.hello) {
        await conn.close();
        return;
      }

      await _attachRelaySession(
        conn: conn,
        hello: helloFrame.json,
        initiatePair: initiatePair,
        pairToken: pairToken,
        secretHex: secretHex,
      );
    } catch (e) {
      await repository.logDiagnostic(
        'relay',
        'Relay connect waiting/failed for $expectedName',
        detail: e.toString(),
      );
    }
  }

  Future<void> _attachRelaySession({
    required EncryptedRelayConnection conn,
    required Map<String, dynamic> hello,
    required bool initiatePair,
    required String secretHex,
    String? pairToken,
  }) async {
    final remoteId = hello['deviceId'] as String?;
    final name = (hello['name'] as String?) ?? 'Sync device';
    final deviceType = (hello['deviceType'] as String?) ?? 'other';
    final capabilities = (hello['capabilities'] as List?)
            ?.whereType<String>()
            .toList() ??
        const <String>[];
    final peerEpochId = hello['epochId'] as String?;
    final peerMaxSeq = (hello['maxSeq'] as num?)?.toInt() ?? 0;

    if (remoteId == null || remoteId.isEmpty) {
      await conn.close();
      return;
    }

    // If a DIRECT LAN session is already live, prefer LAN and drop the relay socket.
    final existing = _sessions[remoteId];
    if (existing != null && !existing.conn.isRelayed) {
      await conn.close();
      return;
    }
    if (existing != null && existing.conn.isRelayed) {
      await existing.conn.close();
    }

    final pairedPeer = await repository.getPeerById(remoteId);
    final session = _ActivePeerSession(
      conn: conn,
      deviceId: remoteId,
      name: name,
      deviceType: deviceType,
      certFingerprint: remoteId,
      remoteIp: 'Cloudflare Relay',
      remotePort: 443,
      capabilities: capabilities,
      isPaired: pairedPeer != null,
    );

    // Attach lossless handler — drains any buffered pair_request / op frames immediately!
    conn.attachMessageHandler(
      (frame) => unawaited(_handleSessionFrame(session, frame)),
      onClosed: () => _handleSessionClosed(session),
    );
    // Keep UI honest & auto-reconnect if remote peer drops from Cloudflare Relay.
    session.relayLeftSub = conn.onPeerLeft.listen((_) {
      unawaited(conn.close());
    });

    if (pairedPeer != null) {
      _sessions[remoteId] = session;
      session.status = SessionStatus.syncing;
      await _saveRelaySecret(remoteId, secretHex);
      await repository.logDiagnostic(
        'relay',
        'Connected to $name via Cloudflare Blind Relay',
        detail: 'E2E AES-256-CTR + HMAC-SHA256 over WSS-443',
      );
      if (peerEpochId != null) {
        final epochChanged = pairedPeer.lastEpochId != null &&
            pairedPeer.lastEpochId!.isNotEmpty &&
            pairedPeer.lastEpochId != peerEpochId;
        if (epochChanged) {
          await noteSync.pushFullStateToPeer(remoteId);
        } else {
          await noteSync.pushMissingOpsToPeer(remoteId, peerMaxSeq);
        }
        await repository.updatePeerCheckpoint(
          deviceId: remoteId,
          epochId: peerEpochId,
          ackedSeq: peerMaxSeq,
        );
      }
      session.status = SessionStatus.live;
      _sendPing(session);
      _emitToast('Connected to $name via Cloudflare Relay (E2E)');
      _emitState();
    } else {
      _unpairedPendingSessions[remoteId] = session;
      if (initiatePair) {
        final code = PairingTokenManager.computeCode(
          identity.certFingerprintHex,
          remoteId,
        );
        _pendingPairings[remoteId] = PendingPairingRequest(
          deviceId: remoteId,
          name: name,
          deviceType: deviceType,
          remoteIp: 'Cloudflare Relay',
          remotePort: 443,
          certFingerprint: remoteId,
          verificationCode: code,
          isIncoming: false,
          createdAt: DateTime.now(),
        );
        conn.sendJson(<String, dynamic>{
          'type': MsgType.pairRequest,
          'deviceId': identity.deviceId,
          'name': _deviceName,
          'deviceType': PlatformInfo.deviceType,
          'token': pairToken,
          'relaySecret': secretHex,
          'timestampMs': DateTime.now().millisecondsSinceEpoch,
        });
        _emitState();
      }
    }
  }

  Future<void> connectManual(String ip, int port, {bool requestPair = true}) async {
    try {
      await _dialPeer(
        host: ip.trim(),
        port: port,
        initiatePair: requestPair,
      );
    } catch (e) {
      await repository.logDiagnostic(
        'transport',
        'Manual connect failed',
        detail: '$ip:$port -> $e',
      );
      _emitToast('Failed to connect to $ip:$port');
    }
  }

  Future<void> requestPairWithDiscovered(DiscoveredDevice device) async {
    try {
      await _dialPeer(
        host: device.ip,
        port: device.port,
        expectedDeviceId: device.fullDeviceId,
        initiatePair: true,
      );
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('No route to host') || msg.contains('errno = 113')) {
        _emitToast(
          'Wi-Fi blocks direct LAN to ${device.name} — use QR code or 6-char Relay code!',
        );
      } else {
        _emitToast('Could not reach ${device.name}: $e');
      }
    }
  }

  Future<void> acceptPairing(String deviceId) async {
    final req = _pendingPairings.remove(deviceId);
    final session = _unpairedPendingSessions.remove(deviceId) ?? _sessions[deviceId];
    if (req == null || session == null) {
      _emitState();
      return;
    }

    await repository.upsertPeer(
      PeersCompanion.insert(
        deviceId: req.deviceId,
        name: req.name,
        deviceType: req.deviceType,
        certFingerprint: req.certFingerprint,
        lastKnownIp: Value(
          req.remoteIp == 'Cloudflare Relay' ? null : req.remoteIp,
        ),
        lastKnownPort: Value(req.remotePort),
        highestProtoVersion: const Value(SyncConstants.protocolVersion),
        pairedAtMs: DateTime.now().millisecondsSinceEpoch,
        lastSeenMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );

    session.isPaired = true;
    session.status = SessionStatus.syncing;
    _sessions[deviceId] = session;

    session.conn.sendJson(<String, dynamic>{
      'type': MsgType.pairAccept,
      'deviceId': identity.deviceId,
      'name': _deviceName,
      'timestampMs': DateTime.now().millisecondsSinceEpoch,
    });

    await repository.logDiagnostic(
      'security',
      'Paired with ${req.name}',
      detail: 'Pinned cert ${req.certFingerprint.substring(0, 12)}...',
    );

    _emitToast('Paired with ${req.name}!');
    await _sendCheckpoint(session);
    session.status = SessionStatus.live;
    discovery.setConnectedToAllPaired(true);
    _emitState();
  }

  Future<void> rejectPairing(String deviceId) async {
    final req = _pendingPairings.remove(deviceId);
    final session = _unpairedPendingSessions.remove(deviceId);
    if (session != null) {
      session.conn.sendJson(<String, dynamic>{
        'type': MsgType.pairReject,
        'timestampMs': DateTime.now().millisecondsSinceEpoch,
      });
      await session.conn.flush();
      await session.conn.close();
    }
    if (req != null) {
      await repository.logRejectedAttempt(
        claimedName: req.name,
        remoteIp: req.remoteIp,
        fingerprint: req.certFingerprint,
        reason: 'Pairing rejected by user',
      );
    }
    _emitState();
  }

  Future<void> unpairPeer(String deviceId) async {
    final session = _sessions.remove(deviceId);
    if (session != null) {
      session.conn.sendJson(<String, dynamic>{
        'type': MsgType.unpair,
        'deviceId': identity.deviceId,
        'timestampMs': DateTime.now().millisecondsSinceEpoch,
      });
      await session.conn.flush();
      await session.conn.close();
    }
    await repository.deletePeer(deviceId);
    await repository.logDiagnostic('security', 'Unpaired peer ${deviceId.substring(0, 12)}');
    _updateDiscoveryConnectedFlag();
    _emitState();
  }

  Future<bool> sendCurrentClipboardNow() async {
    if (!snapshot.hasLivePeer) {
      _emitToast('No paired device connected');
      return false;
    }
    final ok = await clipboardSync.checkAndSendIfChanged(force: true);
    if (ok) {
      _emitToast('Clipboard sent!');
    } else {
      _emitToast('Clipboard is empty or filtered as sensitive');
    }
    return ok;
  }

  Future<void> triggerRescan() async {
    await discovery.triggerSearch(reason: 'manual_scan');
    _emitState();
  }

  Future<void> sendPingNow() async {
    for (final s in _sessions.values) {
      if (s.status == SessionStatus.live) {
        _sendPing(s);
      }
    }
  }

  Future<void> sendFilesToPrimaryPeer(
    List<String> filePaths, {
    String? peerDeviceId,
  }) async {
    final live =
        _sessions.values.where((s) => s.status == SessionStatus.live).toList();
    if (live.isEmpty) {
      _emitToast('Connect a paired device first to send files');
      return;
    }
    final target = peerDeviceId != null
        ? live.firstWhere(
            (s) => s.deviceId == peerDeviceId,
            orElse: () => live.first,
          )
        : live.first;
    await fileTransfers.offerFiles(
      peerDeviceId: target.deviceId,
      peerName: target.name,
      filePaths: filePaths,
    );
    _emitToast('Offering ${filePaths.length} file(s) to ${target.name}');
  }

  // ---------- Discovery & Connection Management ----------

  Future<void> _handleDiscoveredCandidate(DiscoveredDevice device) async {
    if (!_running) return;

    final peers = await repository.getAllPeers();
    Peer? matchedPeer;
    for (final p in peers) {
      if (device.fullDeviceId != null && p.deviceId == device.fullDeviceId) {
        matchedPeer = p;
        break;
      }
      if (p.deviceId.startsWith(device.deviceIdPrefix)) {
        matchedPeer = p;
        break;
      }
    }
    if (matchedPeer == null) return; // Only auto-connect to paired peers.
    final existingSession = _sessions[matchedPeer.deviceId];
    // Allow direct LAN connection to upgrade an active relay session!
    if (existingSession != null && !existingSession.conn.isRelayed) return;

    // Deterministic tiebreak rule (report §5.1): lower deviceId dials first;
    // still allow dial after 1.5s fallback in case the other device missed the announcement.
    final lastTry = _lastDialAttempt[matchedPeer.deviceId];
    if (lastTry != null &&
        DateTime.now().difference(lastTry) < const Duration(seconds: 2)) {
      return;
    }

    final dialKey = '${matchedPeer.deviceId}@${device.ip}:${device.port}';
    if (_diallingKeys.contains(dialKey)) return;
    _diallingKeys.add(dialKey);
    _lastDialAttempt[matchedPeer.deviceId] = DateTime.now();

    try {
      await _dialPeer(
        host: device.ip,
        port: device.port,
        expectedDeviceId: matchedPeer.deviceId,
        initiatePair: false,
      );
    } catch (_) {
      // Quietly fail during background discovery races.
    } finally {
      _diallingKeys.remove(dialKey);
    }
  }

  Future<void> _dialPeer({
    required String host,
    required int port,
    String? expectedDeviceId,
    String? pairToken,
    required bool initiatePair,
  }) async {
    final conn = await transport.connectControl(host, port);
    final peerCert = conn.peerCertificate;
    if (peerCert == null) {
      await conn.close();
      throw StateError('Peer did not present a TLS certificate');
    }
    final certFp = DeviceIdentity.fingerprintFromX509(peerCert);

    // If we expected a specific pinned peer, enforce BEFORE sending any payload.
    if (expectedDeviceId != null && certFp != expectedDeviceId) {
      await repository.logRejectedAttempt(
        claimedName: host,
        remoteIp: host,
        fingerprint: certFp,
        reason: 'TLS certificate fingerprint mismatch',
      );
      await conn.close();
      throw StateError('TLS fingerprint mismatch (possible spoofing attempt)');
    }

    final helloMsg = _buildHelloMessage();
    // Attach ECDSA signature bound to the server's TLS certificate fingerprint
    // so the server cryptographically verifies our identity inside TLS 1.3!
    helloMsg['certPem'] = identity.certPem;
    helloMsg['sig'] = identity.signChallenge(certFp);
    conn.sendJson(helloMsg);

    await _attachControlSession(
      conn: conn,
      remoteIp: host,
      remotePort: port,
      certFp: certFp,
      isOutgoing: true,
      initiatePair: initiatePair,
      pairToken: pairToken,
    );
  }

  Future<void> _handleIncomingConnection(FramedTlsConnection conn) async {
    final remoteIp = conn.remoteAddress;

    // Wait briefly for the first frame so we can route BULK vs CONTROL (lossless!).
    DecodedFrame firstFrame;
    try {
      firstFrame = await conn.nextFrame(timeout: SyncConstants.handshakeTimeout);
    } catch (_) {
      await conn.close();
      return;
    }

    if (firstFrame.type == FrameType.json &&
        firstFrame.json['type'] == MsgType.remoteBulkAuth) {
      final claimed = firstFrame.json['deviceId'] as String?;
      final paired = claimed != null ? await repository.getPeerById(claimed) : null;
      if (paired == null) {
        await conn.close();
        return;
      }
      await remote.handleIncomingBulkStream(conn, firstFrame.json);
      return;
    }

    if (firstFrame.type == FrameType.json &&
        firstFrame.json['type'] == MsgType.bulkAuth) {
      // Token validation inside handleIncomingBulkConnection protects the upload!
      await fileTransfers.handleIncomingBulkConnection(conn, firstFrame.json);
      return;
    }

    // Rate-limit duplicate incoming control connections from same non-USB IP within 1s.
    // Loopback USB tunnels (127.0.0.1) are exempt so 2+ phones can connect simultaneously!
    if (remoteIp != '127.0.0.1') {
      final last = _lastIncomingFromIp[remoteIp];
      if (last != null &&
          DateTime.now().difference(last) < SyncConstants.peerRateLimitWindow) {
        conn.sendJson(<String, dynamic>{
          'type': MsgType.error,
          'code': SyncErrorCode.rateLimited,
          'message': 'Too many connections, wait 1 second',
        });
        await conn.flush();
        await conn.close();
        return;
      }
      _lastIncomingFromIp[remoteIp] = DateTime.now();
    }

    // Cryptographic client identity verification inside TLS 1.3:
    // Accept either a native mTLS client cert OR an ECDSA-signed `hello` bound
    // to our own server certificate fingerprint (required on dart:io BoringSSL).
    String? certFp;
    final peerCert = conn.peerCertificate;
    if (peerCert != null) {
      certFp = DeviceIdentity.fingerprintFromX509(peerCert);
    } else if (firstFrame.type == FrameType.json &&
        firstFrame.json['type'] == MsgType.hello) {
      final clientCertPem = firstFrame.json['certPem'] as String?;
      final clientSig = firstFrame.json['sig'] as String?;
      if (clientCertPem != null &&
          clientCertPem.contains('BEGIN CERTIFICATE') &&
          clientSig != null &&
          DeviceIdentity.verifyChallenge(
            certPem: clientCertPem,
            challenge: identity.certFingerprintHex,
            sigHex: clientSig,
          )) {
        certFp = DeviceIdentity.fingerprintFromPem(clientCertPem);
      }
    }

    if (certFp == null) {
      await repository.logRejectedAttempt(
        claimedName: (firstFrame.json['name'] as String?) ?? 'Unknown',
        remoteIp: remoteIp,
        reason: 'Missing or invalid client TLS identity proof',
      );
      await conn.close();
      return;
    }

    // Send our hello right away.
    conn.sendJson(_buildHelloMessage());

    await _attachControlSession(
      conn: conn,
      remoteIp: remoteIp,
      remotePort: SyncConstants.defaultControlPort,
      certFp: certFp,
      isOutgoing: false,
      initiatePair: false,
      initialHelloFrame: firstFrame,
    );
  }

  Future<void> _attachControlSession({
    required FramedTlsConnection conn,
    required String remoteIp,
    required int remotePort,
    required String certFp,
    required bool isOutgoing,
    required bool initiatePair,
    String? pairToken,
    DecodedFrame? initialHelloFrame,
  }) async {
    DecodedFrame helloFrame;
    try {
      helloFrame = initialHelloFrame ??
          await conn.nextFrame(timeout: SyncConstants.handshakeTimeout);
    } catch (_) {
      await conn.close();
      return;
    }

    if (helloFrame.type != FrameType.json ||
        helloFrame.json['type'] != MsgType.hello) {
      await conn.close();
      return;
    }

    final hello = helloFrame.json;
    final claimedId = hello['deviceId'] as String?;
    final name = (hello['name'] as String?) ?? 'Sync device';
    final deviceType = (hello['deviceType'] as String?) ?? 'other';
    final protoVersion = (hello['protoVersion'] as num?)?.toInt() ?? 1;
    final announcedPort = remoteIp == '127.0.0.1'
        ? (isOutgoing ? remotePort : SyncConstants.usbForwardPort)
        : ((hello['tcpPort'] as num?)?.toInt() ?? remotePort);
    final capabilities = (hello['capabilities'] as List?)
            ?.whereType<String>()
            .toList() ??
        const <String>[];
    final peerEpochId = hello['epochId'] as String?;
    final peerMaxSeq = (hello['maxSeq'] as num?)?.toInt() ?? 0;

    // Critical security rule (KDE Connect v8 lesson, report §1 & §6.1):
    // Identity claim inside JSON MUST match the TLS certificate fingerprint!
    if (claimedId == null || claimedId != certFp) {
      await repository.logRejectedAttempt(
        claimedName: name,
        remoteIp: remoteIp,
        fingerprint: certFp,
        reason: 'Identity mismatch: JSON claim does not match TLS certificate',
      );
      conn.sendJson(<String, dynamic>{
        'type': MsgType.error,
        'code': SyncErrorCode.identityMismatch,
      });
      await conn.flush();
      await conn.close();
      return;
    }

    // Check if paired.
    final pairedPeer = await repository.getPeerById(certFp);

    // Downgrade guard (report §6.1): reject silent protocol downgrade on paired peer.
    if (pairedPeer != null && protoVersion < pairedPeer.highestProtoVersion) {
      await repository.logRejectedAttempt(
        claimedName: name,
        remoteIp: remoteIp,
        fingerprint: certFp,
        reason:
            'Protocol downgrade refused ($protoVersion < ${pairedPeer.highestProtoVersion})',
      );
      conn.sendJson(<String, dynamic>{
        'type': MsgType.error,
        'code': SyncErrorCode.versionTooOld,
      });
      await conn.flush();
      await conn.close();
      return;
    }

    // Single-session-per-peer rule (LocalSend 409 rule).
    // Priority upgrade ladder: USB (127.0.0.1) > Direct LAN > Cloudflare Relay!
    final incomingIsUsb = remoteIp == '127.0.0.1';
    final existingSession = _sessions[certFp];
    if (pairedPeer != null && existingSession != null) {
      final existingIsUsb =
          existingSession.remoteIp == '127.0.0.1' && !existingSession.conn.isRelayed;
      if (existingSession.conn.isRelayed || (incomingIsUsb && !existingIsUsb)) {
        await existingSession.conn.close();
        _sessions.remove(certFp);
      } else {
        conn.sendJson(<String, dynamic>{
          'type': MsgType.error,
          'code': SyncErrorCode.busy,
        });
        await conn.flush();
        await conn.close();
        return;
      }
    }

    // Exchange & persist shared relaySecret inside pinned mutual TLS 1.3!
    final incomingSecret = hello['relaySecret'] as String?;
    if (pairedPeer != null &&
        incomingSecret != null &&
        incomingSecret.length == 64 &&
        _relaySecrets[certFp] != incomingSecret) {
      await _saveRelaySecret(certFp, incomingSecret);
    } else if (pairedPeer != null && !_relaySecrets.containsKey(certFp)) {
      if (identity.deviceId.compareTo(certFp) < 0) {
        final generated = RelayCrypto.generateSecretHex();
        await _saveRelaySecret(certFp, generated);
        conn.sendJson(<String, dynamic>{
          'type': MsgType.hello,
          ..._buildHelloMessage(),
          'relaySecret': generated,
        });
      }
    }

    final session = _ActivePeerSession(
      conn: conn,
      deviceId: certFp,
      name: name,
      deviceType: deviceType,
      certFingerprint: certFp,
      remoteIp: remoteIp,
      remotePort: announcedPort,
      capabilities: capabilities,
      isPaired: pairedPeer != null,
    );

    conn.attachMessageHandler(
      (frame) => unawaited(_handleSessionFrame(session, frame)),
      onClosed: () => _handleSessionClosed(session),
    );

    if (pairedPeer != null) {
      _sessions[certFp] = session;
      session.status = SessionStatus.syncing;
      _reconnectBackoffIdx = 0;

      // Remember latest working LAN/Tailscale IP (never overwrite with USB 127.0.0.1!).
      if (remoteIp != '127.0.0.1') {
        final isTailscale = remoteIp.startsWith('100.');
        await repository.updatePeerAddress(
          deviceId: certFp,
          ip: remoteIp,
          port: announcedPort,
          isTailscale: isTailscale,
        );
      }
      if (protoVersion > pairedPeer.highestProtoVersion) {
        await repository.updatePeerHighestProto(certFp, protoVersion);
      }

      await repository.logDiagnostic(
        remoteIp == '127.0.0.1' ? 'usb' : 'transport',
        remoteIp == '127.0.0.1'
            ? 'Connected to $name via USB Wired Turbo'
            : 'Connected to $name',
        detail: remoteIp == '127.0.0.1'
            ? 'USB cable tunnel (<1 ms RTT, full speed)'
            : '$remoteIp:$announcedPort (TLS pinned, TCP_NODELAY)',
      );
      if (remoteIp == '127.0.0.1') {
        _emitToast('USB Wired Turbo active with $name (<1 ms)');
      }

      // Catch-up check (Syncthing epochId + maxSeq pattern).
      if (peerEpochId != null) {
        final epochChanged = pairedPeer.lastEpochId != null &&
            pairedPeer.lastEpochId!.isNotEmpty &&
            pairedPeer.lastEpochId != peerEpochId;
        if (epochChanged) {
          await repository.logDiagnostic(
            'sync',
            'Peer epoch changed — triggering full state sync',
            detail: name,
          );
          await noteSync.pushFullStateToPeer(certFp);
          await repository.updatePeerCheckpoint(
            deviceId: certFp,
            epochId: peerEpochId,
            ackedSeq: peerMaxSeq,
          );
        } else {
          await noteSync.pushMissingOpsToPeer(certFp, peerMaxSeq);
          await repository.updatePeerCheckpoint(
            deviceId: certFp,
            epochId: peerEpochId,
            ackedSeq: peerMaxSeq,
          );
        }
      }

      session.status = SessionStatus.live;
      _sendPing(session);
      _updateDiscoveryConnectedFlag();
      _emitState();
    } else {
      // Unpaired device — keep isolated until explicit pairing approval.
      _unpairedPendingSessions[certFp] = session;
      if (initiatePair) {
        final code = PairingTokenManager.computeCode(
          identity.certFingerprintHex,
          certFp,
        );
        _pendingPairings[certFp] = PendingPairingRequest(
          deviceId: certFp,
          name: name,
          deviceType: deviceType,
          remoteIp: remoteIp,
          remotePort: announcedPort,
          certFingerprint: certFp,
          verificationCode: code,
          isIncoming: false,
          createdAt: DateTime.now(),
        );
        conn.sendJson(<String, dynamic>{
          'type': MsgType.pairRequest,
          'deviceId': identity.deviceId,
          'name': _deviceName,
          'deviceType': PlatformInfo.deviceType,
          'token': pairToken,
          'timestampMs': DateTime.now().millisecondsSinceEpoch,
        });
        _emitState();
      }
    }
  }

  Future<void> _handleSessionFrame(
    _ActivePeerSession session,
    DecodedFrame frame,
  ) async {
    if (frame.type != FrameType.json) return;
    session.lastActivityAt = DateTime.now();
    final msg = frame.json;
    final type = msg['type'] as String?;
    if (type == null) return;

    // Pairing messages allowed before trust is pinned.
    switch (type) {
      case MsgType.hello:
        // Ignore duplicate hello resent on Cloudflare relay `peer_ready` event.
        return;

      case MsgType.pairRequest:
        final token = msg['token'] as String?;
        final hasValidQrToken = tokenManager.verifyAndConsume(token);
        final reqRelaySecret = msg['relaySecret'] as String?;
        if (reqRelaySecret != null && reqRelaySecret.length == 64) {
          await _saveRelaySecret(session.deviceId, reqRelaySecret);
        } else if (_activePairingQrSecret != null &&
            _activePairingQrSecret!.length == 64) {
          await _saveRelaySecret(session.deviceId, _activePairingQrSecret!);
        }
        final code = PairingTokenManager.computeCode(
          identity.certFingerprintHex,
          session.certFingerprint,
        );
        _pendingPairings[session.deviceId] = PendingPairingRequest(
          deviceId: session.deviceId,
          name: (msg['name'] as String?) ?? session.name,
          deviceType: (msg['deviceType'] as String?) ?? session.deviceType,
          remoteIp: session.remoteIp,
          remotePort: session.remotePort,
          certFingerprint: session.certFingerprint,
          verificationCode: code,
          isIncoming: true,
          createdAt: DateTime.now(),
        );
        if (hasValidQrToken) {
          // One-time QR token proves physical screen-scan -> auto-approve pairing!
          await acceptPairing(session.deviceId);
        } else {
          await repository.logDiagnostic(
            'security',
            'Pairing request from ${session.name}',
            detail: 'SAS code: $code',
          );
          _emitToast('${session.name} wants to pair (Code: $code)');
          _emitState();
        }
        return;

      case MsgType.pairAccept:
        final req = _pendingPairings.remove(session.deviceId);
        _unpairedPendingSessions.remove(session.deviceId);
        await repository.upsertPeer(
          PeersCompanion.insert(
            deviceId: session.deviceId,
            name: req?.name ?? session.name,
            deviceType: req?.deviceType ?? session.deviceType,
            certFingerprint: session.certFingerprint,
            lastKnownIp: Value(
              session.remoteIp == 'Cloudflare Relay' ? null : session.remoteIp,
            ),
            lastKnownPort: Value(session.remotePort),
            highestProtoVersion: const Value(SyncConstants.protocolVersion),
            pairedAtMs: DateTime.now().millisecondsSinceEpoch,
            lastSeenMs: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
        session.isPaired = true;
        session.status = SessionStatus.live;
        _sessions[session.deviceId] = session;
        await _sendCheckpoint(session);
        _emitToast('Paired with ${session.name}!');
        _updateDiscoveryConnectedFlag();
        _emitState();
        return;

      case MsgType.pairReject:
        _pendingPairings.remove(session.deviceId);
        _unpairedPendingSessions.remove(session.deviceId);
        _emitToast('${session.name} declined pairing');
        await session.conn.close();
        _emitState();
        return;

      case MsgType.unpair:
        await repository.deletePeer(session.deviceId);
        _sessions.remove(session.deviceId);
        _emitToast('${session.name} unpaired');
        await session.conn.close();
        _updateDiscoveryConnectedFlag();
        _emitState();
        return;
    }

    // All remaining messages REQUIRE a paired, TLS-pinned session.
    if (!session.isPaired) {
      await repository.logRejectedAttempt(
        claimedName: session.name,
        remoteIp: session.remoteIp,
        fingerprint: session.certFingerprint,
        reason: 'Unpaired peer sent $type',
      );
      await session.conn.close();
      return;
    }

    switch (type) {
      case MsgType.ping:
        session.conn.sendJson(<String, dynamic>{
          'type': MsgType.pong,
          'ts': msg['ts'],
        });
        break;

      case MsgType.pong:
        final sentUs = (msg['ts'] as num?)?.toInt();
        if (sentUs != null) {
          final rttMs =
              (DateTime.now().microsecondsSinceEpoch - sentUs) / 1000.0;
          if (rttMs >= 0 && rttMs < 15000) {
            session.lastRttMs = rttMs;
            _rttStats.addSampleMs(rttMs);
            _emitState();
          }
        }
        break;

      case MsgType.checkpoint:
        final peerMaxSeq = (msg['maxSeq'] as num?)?.toInt() ?? 0;
        final peerEpochId = msg['epochId'] as String?;
        if (peerEpochId != null) {
          await noteSync.pushMissingOpsToPeer(session.deviceId, peerMaxSeq);
          await repository.updatePeerCheckpoint(
            deviceId: session.deviceId,
            epochId: peerEpochId,
            ackedSeq: peerMaxSeq,
          );
        }
        break;

      case MsgType.op:
        final rawOp = msg['op'];
        if (rawOp is Map<String, dynamic>) {
          final op = SyncOpEnvelope.fromJson(rawOp);
          final applied = await noteSync.applyRemoteOp(op);
          if (applied) {
            _lastSyncAt = DateTime.now();
            _scheduleBatchedAck(session, op.seq);
          }
        }
        break;

      case MsgType.ops:
        final rawList = msg['ops'];
        if (rawList is List) {
          var maxSeq = 0;
          for (final item in rawList) {
            if (item is Map<String, dynamic>) {
              final op = SyncOpEnvelope.fromJson(item);
              await noteSync.applyRemoteOp(op);
              if (op.seq > maxSeq) maxSeq = op.seq;
            }
          }
          _lastSyncAt = DateTime.now();
          if (maxSeq > 0) {
            _sendAck(session, maxSeq);
          }
          _emitState();
        }
        break;

      case MsgType.ack:
        final ackedSeq = (msg['seq'] as num?)?.toInt();
        final epochId = msg['epochId'] as String?;
        if (ackedSeq != null && epochId != null) {
          await repository.updatePeerCheckpoint(
            deviceId: session.deviceId,
            epochId: epochId,
            ackedSeq: ackedSeq,
          );
        }
        break;

      case MsgType.clipboard:
        final text = msg['text'] as String?;
        if (text != null) {
          await clipboardSync.applyRemoteClipboard(text, session.name);
        }
        break;

      case MsgType.fileOffer:
        await fileTransfers.handleFileOffer(
          peerDeviceId: session.deviceId,
          peerName: session.name,
          msg: msg,
        );
        break;

      case MsgType.fileAccept:
        await fileTransfers.handleFileAccept(msg);
        break;

      case MsgType.fileReject:
        await fileTransfers.handleFileReject(msg);
        break;

      case MsgType.fileCancel:
        final tid = msg['transferId'] as String?;
        if (tid != null) {
          await fileTransfers.cancelTransfer(tid);
        }
        break;

      case MsgType.remoteStart:
        await remote.handleRemoteStart(
          peerDeviceId: session.deviceId,
          msg: msg,
        );
        break;

      case MsgType.remoteStop:
        await remote.handleRemoteStop(
          peerDeviceId: session.deviceId,
          msg: msg,
        );
        break;

      case MsgType.remoteInput:
        await remote.handleRemoteInput(
          peerDeviceId: session.deviceId,
          msg: msg,
        );
        break;

      case MsgType.remoteStatus:
        remote.handleRemoteStatus(
          peerDeviceId: session.deviceId,
          msg: msg,
        );
        break;
    }
  }

  void _handleSessionClosed(_ActivePeerSession session) {
    session._ackTimer?.cancel();
    unawaited(session.relayLeftSub?.cancel());
    unawaited(session.relayReadySub?.cancel());
    // CRITICAL: ignore delayed close callbacks from a replaced session so a
    // Relay -> USB upgrade (or multi-device switch) never wipes the live entry!
    final isCurrent = identical(_sessions[session.deviceId], session);
    if (isCurrent) {
      _sessions.remove(session.deviceId);
    }
    if (identical(_unpairedPendingSessions[session.deviceId], session)) {
      _unpairedPendingSessions.remove(session.deviceId);
      _pendingPairings.remove(session.deviceId);
    }
    if (!isCurrent) return;

    unawaited(
      remote.handleRemoteStop(
        peerDeviceId: session.deviceId,
        msg: const <String, dynamic>{},
      ),
    );
    _updateDiscoveryConnectedFlag();
    _emitState();

    if (session.isPaired && _running) {
      unawaited(
        repository.logDiagnostic(
          'transport',
          'Disconnected from ${session.name}',
          detail: 'Scheduling reconnect',
        ),
      );
      _scheduleReconnect();
      _scheduleRelayFallback();
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final steps = SyncConstants.reconnectBackoffSteps;
    final delay = steps[_reconnectBackoffIdx.clamp(0, steps.length - 1)];
    if (_reconnectBackoffIdx < steps.length - 1) _reconnectBackoffIdx++;
    _reconnectTimer = Timer(delay, () {
      if (_running && _sessions.isEmpty) {
        unawaited(discovery.triggerSearch(reason: 'reconnect_backoff'));
      }
    });
  }

  void _runHeartbeat() {
    final now = DateTime.now();
    final stale = <_ActivePeerSession>[];
    for (final s in _sessions.values) {
      // For relayed sessions, a fresh Cloudflare edge pong keeps the socket alive.
      final lastLife = (s.conn is EncryptedRelayConnection)
          ? ((s.conn as EncryptedRelayConnection).lastPongAt.isAfter(s.lastActivityAt)
              ? (s.conn as EncryptedRelayConnection).lastPongAt
              : s.lastActivityAt)
          : s.lastActivityAt;
      final silence = now.difference(lastLife);
      if (s.conn.isClosed || silence > SyncConstants.heartbeatTimeout) {
        stale.add(s);
      } else {
        _sendPing(s);
      }
    }
    for (final s in stale) {
      if (s.conn.isClosed) {
        _handleSessionClosed(s);
      } else {
        unawaited(s.conn.close());
      }
    }
    // Self-healing: always keep paired peers reconnected via LAN or Cloudflare Relay!
    if (_running && _relayUrl.isNotEmpty) {
      unawaited(_connectMissingPeersViaRelay());
    }
  }

  void _sendPing(_ActivePeerSession session) {
    final nowUs = DateTime.now().microsecondsSinceEpoch;
    session.lastPingSentUs = nowUs;
    session.conn.sendJson(<String, dynamic>{
      'type': MsgType.ping,
      'ts': nowUs,
    });
  }

  void _scheduleBatchedAck(_ActivePeerSession session, int seq) {
    if (seq > session._lastAppliedSeq) session._lastAppliedSeq = seq;
    session._pendingAckCount++;
    if (session._pendingAckCount >= SyncConstants.ackBatchCount) {
      session._ackTimer?.cancel();
      _sendAck(session, session._lastAppliedSeq);
      session._pendingAckCount = 0;
      return;
    }
    session._ackTimer?.cancel();
    session._ackTimer = Timer(SyncConstants.ackBatchWindow, () {
      if (!session.conn.isClosed) {
        _sendAck(session, session._lastAppliedSeq);
        session._pendingAckCount = 0;
      }
    });
  }

  void _sendAck(_ActivePeerSession session, int seq) {
    session.conn.sendJson(<String, dynamic>{
      'type': MsgType.ack,
      'epochId': identity.epochId,
      'seq': seq,
    });
  }

  Future<void> _sendCheckpoint(_ActivePeerSession session) async {
    final maxSeq = await noteSync.getLocalMaxSeq();
    session.conn.sendJson(<String, dynamic>{
      'type': MsgType.checkpoint,
      'epochId': identity.epochId,
      'maxSeq': maxSeq,
    });
  }

  Map<String, dynamic> _buildHelloMessage() => <String, dynamic>{
        'type': MsgType.hello,
        'deviceId': identity.deviceId,
        'name': _deviceName,
        'deviceType': PlatformInfo.deviceType,
        'protoVersion': SyncConstants.protocolVersion,
        'capabilities': SyncConstants.localCapabilities,
        'tcpPort': transport.boundPort ?? SyncConstants.defaultControlPort,
        'epochId': identity.epochId,
      };

  void _broadcastLiveOp(SyncOpEnvelope op) {
    final msg = <String, dynamic>{'type': MsgType.op, 'op': op.toJson()};
    for (final s in _sessions.values) {
      if (s.status == SessionStatus.live) {
        s.conn.sendJson(msg);
      }
    }
  }

  void _sendOpsBatchToPeer(String peerDeviceId, List<SyncOpEnvelope> ops) {
    final s = _sessions[peerDeviceId];
    if (s == null || ops.isEmpty) return;
    s.conn.sendJson(<String, dynamic>{
      'type': MsgType.ops,
      'ops': ops.map((o) => o.toJson()).toList(),
    });
  }

  void _broadcastClipboard(String text) {
    final msg = <String, dynamic>{
      'type': MsgType.clipboard,
      'text': text,
      'ts': DateTime.now().millisecondsSinceEpoch,
    };
    for (final s in _sessions.values) {
      if (s.status == SessionStatus.live) {
        s.conn.sendJson(msg);
      }
    }
  }

  void _sendControlToPeer(String peerDeviceId, Map<String, dynamic> msg) {
    _sessions[peerDeviceId]?.conn.sendJson(msg);
  }

  void _updateDiscoveryConnectedFlag() {
    unawaited(() async {
      final peers = await repository.getAllPeers();
      // Only pause LAN probing when every paired peer has a DIRECT (non-relayed)
      // LAN/Tailscale link! If connected over Cloudflare Relay, keep gentle LAN
      // discovery running so moving to home Wi-Fi/Hotspot auto-upgrades to full speed.
      final allDirect = peers.isNotEmpty &&
          peers.every((p) {
            final s = _sessions[p.deviceId];
            return s != null && !s.conn.isRelayed;
          });
      discovery.setConnectedToAllPaired(allDirect);
    }());
  }

  void _emitState() {
    if (!_stateController.isClosed) {
      _stateController.add(snapshot);
    }
  }

  void _emitToast(String message) {
    if (!_toastController.isClosed) {
      _toastController.add(message);
    }
  }

  Future<void> stop() async {
    _running = false;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    _relayFallbackTimer?.cancel();
    await _activePairingRelayConn?.close();
    _activePairingRelayConn = null;
    await _activeCodeRelayConn?.close();
    _activeCodeRelayConn = null;
    await _incomingSub?.cancel();
    await _connectivitySub?.cancel();
    await _fileReceivedSub?.cancel();
    noteSync.dispose();
    clipboardSync.dispose();
    for (final s in _sessions.values) {
      s._ackTimer?.cancel();
      await s.frameSub?.cancel();
      await s.relayReadySub?.cancel();
      await s.relayLeftSub?.cancel();
      await s.conn.close();
    }
    _sessions.clear();
    await discovery.stop();
    await usbTunnel.dispose();
    await remote.dispose();
    await fileTransfers.dispose();
    await transport.stopServer();
    await _stateController.close();
    await _toastController.close();
  }
}
