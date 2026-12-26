import 'dart:async';

import '../core/constants.dart';
import '../data/database.dart';
import '../data/repositories.dart';
import 'udp_announcer.dart';

/// Orchestrates the discovery ladder (report §5):
///   1. Remembered unicast addresses (LAN IP, then Tailscale IP)
///   2. Custom UDP announcement (multicast + directed + limited broadcast)
///   3. QR code / Manual IP (user-triggered escape hatch)
///
/// Burst cadence on start/resume/network-change, then backoff to conserve battery.
class DiscoveryService {
  DiscoveryService({
    required this.announcer,
    required this.repository,
    required this.onCandidate,
  });

  final UdpAnnouncer announcer;
  final SyncRepository repository;
  final Future<void> Function(DiscoveredDevice device) onCandidate;

  final Map<String, DiscoveredDevice> _devices = {};
  final StreamController<List<DiscoveredDevice>> _devicesController =
      StreamController<List<DiscoveredDevice>>.broadcast();

  StreamSubscription<DiscoveredDevice>? _announcerSub;
  Timer? _searchTimer;
  Timer? _pairingExpiryTimer;
  bool _pairingMode = false;
  bool _connectedToAllPaired = false;
  int _backoffIndex = 0;
  bool _started = false;
  final List<Timer> _burstTimers = [];

  String lastStatusText = 'Idle';
  DateTime? lastBurstAt;
  String? lastActiveRung;

  Stream<List<DiscoveredDevice>> get devicesStream => _devicesController.stream;
  List<DiscoveredDevice> get currentDevices => _devices.values.toList()
    ..sort((a, b) => b.lastHeardAt.compareTo(a.lastHeardAt));
  bool get isPairingMode => _pairingMode;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await announcer.start();
    _announcerSub = announcer.discovered.listen(_onUdpDevice);
    await triggerSearch(reason: 'startup');
  }

  /// Called when app resumes, Wi-Fi changes, or user taps Scan.
  Future<void> triggerSearch({required String reason}) async {
    if (!_started) return;
    _backoffIndex = 0;
    lastBurstAt = DateTime.now();
    lastStatusText = 'Searching ($reason)';
    await repository.logDiagnostic('discovery', 'Search burst triggered', detail: reason);

    // Rung 1: Try remembered unicast addresses for paired peers FIRST (instant, no DTIM wait).
    final peers = await repository.getAllPeers();
    if (peers.isNotEmpty) {
      unawaited(_raceRememberedPeers(peers));
    }

    // Rung 2: Fire UDP announcement burst (t = 0, 0.3, 1, 2, 4s).
    _cancelBurstTimers();
    for (final delay in SyncConstants.discoveryBurstDelays) {
      if (delay == Duration.zero) {
        unawaited(announcer.sendAnnouncement(expectReply: true));
      } else {
        _burstTimers.add(
          Timer(delay, () {
            unawaited(announcer.sendAnnouncement(expectReply: true));
          }),
        );
      }
    }

    _scheduleNextSearchTick();
  }

  Future<void> _raceRememberedPeers(List<Peer> peers) async {
    for (final peer in peers) {
      final candidates = <(String ip, String rung)>[];
      if (peer.lastKnownIp != null && peer.lastKnownIp!.isNotEmpty) {
        candidates.add((peer.lastKnownIp!, 'remembered_lan'));
      }
      if (peer.tailscaleIp != null && peer.tailscaleIp!.isNotEmpty) {
        candidates.add((peer.tailscaleIp!, 'remembered_tailscale'));
      }
      for (var i = 0; i < candidates.length; i++) {
        final (ip, rung) = candidates[i];
        if (i > 0) {
          await Future<void>.delayed(SyncConstants.candidateStaggerDelay);
        }
        lastActiveRung = rung;
        unawaited(
          onCandidate(
            DiscoveredDevice(
              deviceIdPrefix: peer.deviceId.substring(0, 16),
              fullDeviceId: peer.deviceId,
              name: peer.name,
              deviceType: peer.deviceType,
              ip: ip,
              port: peer.lastKnownPort,
              protoVersion: peer.highestProtoVersion,
              sourceRung: rung,
              lastHeardAt: DateTime.now(),
            ),
          ),
        );
      }
    }
  }

  void setConnectedToAllPaired(bool connected) {
    _connectedToAllPaired = connected;
    if (connected && !_pairingMode) {
      lastStatusText = 'Connected (listener idle)';
      _cancelBurstTimers();
    } else if (!connected && _started) {
      _scheduleNextSearchTick();
    }
  }

  void setPairingMode(bool enabled) {
    _pairingMode = enabled;
    _pairingExpiryTimer?.cancel();
    if (enabled) {
      _pairingExpiryTimer = Timer(SyncConstants.pairingWindowDuration, () {
        _pairingMode = false;
        unawaited(repository.logDiagnostic('discovery', 'Pairing window closed'));
      });
      unawaited(triggerSearch(reason: 'pairing_mode'));
    }
  }

  void _onUdpDevice(DiscoveredDevice device) {
    lastActiveRung = device.sourceRung;
    final key = '${device.deviceIdPrefix}@${device.ip}:${device.port}';
    _devices[key] = device;
    // Prune stale devices older than 90s
    final cutoff = DateTime.now().subtract(const Duration(seconds: 90));
    _devices.removeWhere((_, d) => d.lastHeardAt.isBefore(cutoff));
    if (!_devicesController.isClosed) {
      _devicesController.add(currentDevices);
    }
    unawaited(onCandidate(device));
  }

  /// Adds a manually entered or QR-scanned peer candidate and dials immediately.
  Future<void> addManualCandidate({
    required String ip,
    required int port,
    String? name,
    String? deviceId,
    String rung = 'manual',
  }) async {
    lastActiveRung = rung;
    final device = DiscoveredDevice(
      deviceIdPrefix: deviceId != null && deviceId.length >= 16
          ? deviceId.substring(0, 16)
          : 'manual',
      fullDeviceId: deviceId,
      name: name ?? ip,
      deviceType: 'other',
      ip: ip.trim(),
      port: port,
      protoVersion: SyncConstants.protocolVersion,
      sourceRung: rung,
      lastHeardAt: DateTime.now(),
    );
    _devices[device.key] = device;
    if (!_devicesController.isClosed) {
      _devicesController.add(currentDevices);
    }
    await repository.logDiagnostic(
      'discovery',
      'Added candidate via $rung',
      detail: '$ip:$port',
    );
    await onCandidate(device);
  }

  void _scheduleNextSearchTick() {
    _searchTimer?.cancel();
    if (!_started) return;

    Duration delay;
    if (_pairingMode) {
      delay = const Duration(seconds: 3);
    } else if (_connectedToAllPaired) {
      // Save battery & radio when already connected — listener stays up.
      delay = const Duration(minutes: 2);
    } else {
      final steps = SyncConstants.discoveryBackoffSteps;
      delay = steps[_backoffIndex.clamp(0, steps.length - 1)];
      if (_backoffIndex < steps.length - 1) _backoffIndex++;
    }

    _searchTimer = Timer(delay, () async {
      if (!_started) return;
      if (!_connectedToAllPaired || _pairingMode) {
        await announcer.sendAnnouncement(expectReply: true);
      }
      _scheduleNextSearchTick();
    });
  }

  void _cancelBurstTimers() {
    for (final t in _burstTimers) {
      t.cancel();
    }
    _burstTimers.clear();
  }

  Future<void> stop() async {
    _started = false;
    _cancelBurstTimers();
    _searchTimer?.cancel();
    _pairingExpiryTimer?.cancel();
    await _announcerSub?.cancel();
    await announcer.stop();
    await _devicesController.close();
  }
}
