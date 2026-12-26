import 'dart:async';
import 'dart:io';

import '../core/constants.dart';

class UsbDeviceTunnel {
  const UsbDeviceTunnel({
    required this.serial,
    required this.model,
    required this.localPort,
    required this.tunnelActive,
  });

  final String serial;
  final String model;
  final int localPort;
  final bool tunnelActive;
}

class UsbTunnelStatus {
  const UsbTunnelStatus({
    required this.adbAvailable,
    required this.deviceAttached,
    required this.tunnelActive,
    this.deviceSerial,
    this.deviceModel,
    this.localPort = SyncConstants.usbForwardPort,
    this.devices = const <UsbDeviceTunnel>[],
  });

  static const UsbTunnelStatus unavailable = UsbTunnelStatus(
    adbAvailable: false,
    deviceAttached: false,
    tunnelActive: false,
  );

  final bool adbAvailable;
  final bool deviceAttached;
  final bool tunnelActive;
  final String? deviceSerial;
  final String? deviceModel;
  final int localPort;
  final List<UsbDeviceTunnel> devices;

  List<int> get activePorts =>
      devices.where((d) => d.tunnelActive).map((d) => d.localPort).toList();
}

/// Manages automatic multi-device USB wired tunnels on Windows:
///   - Gives EVERY plugged-in Android phone its own local TCP port
///     (53328, 53329, 53330, ...) using `adb -s <serial> forward`.
///   - Also sets `adb -s <serial> reverse tcp:53328 tcp:53318` on each phone
///     (safe because each phone has its own loopback namespace!).
/// Result: 2+ phones can stay connected simultaneously over USB with <1 ms RTT
/// and zero `more than one device` collisions!
class UsbTunnelManager {
  UsbTunnelManager({required this.onTunnelReady});

  final Future<void> Function(List<int> localPorts) onTunnelReady;

  final StreamController<UsbTunnelStatus> _statusController =
      StreamController<UsbTunnelStatus>.broadcast();

  UsbTunnelStatus _status = UsbTunnelStatus.unavailable;
  final Map<String, int> _portBySerial = <String, int>{};
  Timer? _pollTimer;
  String? _adbPath;
  bool _checking = false;
  bool _disposed = false;

  Stream<UsbTunnelStatus> get statusStream => _statusController.stream;
  UsbTunnelStatus get status => _status;

  int _allocatePort(String serial) {
    final existing = _portBySerial[serial];
    if (existing != null) return existing;
    final used = _portBySerial.values.toSet();
    var port = SyncConstants.usbForwardPort;
    while (used.contains(port)) {
      port++;
    }
    _portBySerial[serial] = port;
    return port;
  }

  Future<void> start() async {
    if (!Platform.isWindows) return;
    _adbPath = await _findAdb();
    if (_adbPath == null) {
      _update(UsbTunnelStatus.unavailable);
      return;
    }
    await checkNow(autoDial: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(checkNow(autoDial: true));
    });
  }

  Future<UsbTunnelStatus> checkNow({bool autoDial = true}) async {
    if (!Platform.isWindows || _disposed || _checking) return _status;
    _checking = true;
    try {
      final adb = _adbPath ?? await _findAdb();
      if (adb == null) {
        _update(UsbTunnelStatus.unavailable);
        return _status;
      }
      _adbPath = adb;

      final res = await Process.run(
        adb,
        const <String>['devices', '-l'],
      ).timeout(const Duration(seconds: 4));

      if (res.exitCode != 0) {
        _portBySerial.clear();
        _update(const UsbTunnelStatus(
          adbAvailable: true,
          deviceAttached: false,
          tunnelActive: false,
        ));
        return _status;
      }

      final detected = <({String serial, String model})>[];
      for (final raw in (res.stdout as String).split(RegExp(r'\r?\n'))) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('List of devices')) continue;
        if (RegExp(r'\sdevice(\s|$)').hasMatch(line)) {
          final serial = line.split(RegExp(r'\s+')).first;
          final modelMatch = RegExp(r'model:(\S+)').firstMatch(line);
          final model = modelMatch?.group(1)?.replaceAll('_', ' ') ?? serial;
          detected.add((serial: serial, model: model));
        }
      }

      // Drop stale port assignments for unplugged devices.
      final attachedSerials = detected.map((d) => d.serial).toSet();
      _portBySerial.removeWhere((serial, _) => !attachedSerials.contains(serial));

      if (detected.isEmpty) {
        _update(const UsbTunnelStatus(
          adbAvailable: true,
          deviceAttached: false,
          tunnelActive: false,
        ));
        return _status;
      }

      final tunnels = <UsbDeviceTunnel>[];
      for (final dev in detected) {
        final localPort = _allocatePort(dev.serial);
        final fwd = await Process.run(
          adb,
          <String>[
            '-s',
            dev.serial,
            'forward',
            'tcp:$localPort',
            'tcp:${SyncConstants.defaultControlPort}',
          ],
        ).timeout(const Duration(seconds: 4));

        await Process.run(
          adb,
          <String>[
            '-s',
            dev.serial,
            'reverse',
            'tcp:${SyncConstants.usbForwardPort}',
            'tcp:${SyncConstants.defaultControlPort}',
          ],
        ).timeout(const Duration(seconds: 4));

        tunnels.add(UsbDeviceTunnel(
          serial: dev.serial,
          model: dev.model,
          localPort: localPort,
          tunnelActive: fwd.exitCode == 0,
        ));
      }

      final activeTunnels = tunnels.where((t) => t.tunnelActive).toList();
      final first = activeTunnels.isNotEmpty ? activeTunnels.first : tunnels.first;

      _update(UsbTunnelStatus(
        adbAvailable: true,
        deviceAttached: true,
        tunnelActive: activeTunnels.isNotEmpty,
        deviceSerial: first.serial,
        deviceModel: tunnels.length == 1
            ? first.model
            : '${tunnels.length} USB phones',
        localPort: first.localPort,
        devices: tunnels,
      ));

      if (activeTunnels.isNotEmpty && autoDial) {
        try {
          await onTunnelReady(activeTunnels.map((t) => t.localPort).toList())
              .timeout(const Duration(seconds: 10));
        } catch (_) {}
      }
      return _status;
    } catch (_) {
      return _status;
    } finally {
      _checking = false;
    }
  }

  Future<String?> _findAdb() async {
    // 1. Check PATH directly
    try {
      final res = await Process.run('adb', const <String>['version'])
          .timeout(const Duration(seconds: 3));
      if (res.exitCode == 0) return 'adb';
    } catch (_) {}

    // 2. Check common Android SDK locations on Windows
    final candidates = <String>[
      if (Platform.environment['ANDROID_HOME'] != null)
        '${Platform.environment['ANDROID_HOME']}\\platform-tools\\adb.exe',
      if (Platform.environment['ANDROID_SDK_ROOT'] != null)
        '${Platform.environment['ANDROID_SDK_ROOT']}\\platform-tools\\adb.exe',
      if (Platform.environment['LOCALAPPDATA'] != null)
        '${Platform.environment['LOCALAPPDATA']}\\Android\\Sdk\\platform-tools\\adb.exe',
    ];
    for (final path in candidates) {
      if (await File(path).exists()) return path;
    }
    return null;
  }

  void _update(UsbTunnelStatus next) {
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _pollTimer?.cancel();
    await _statusController.close();
  }
}
