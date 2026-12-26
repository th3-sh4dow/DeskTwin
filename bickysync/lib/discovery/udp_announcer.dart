import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../core/constants.dart';
import '../core/platform_info.dart';

/// Announcement payload heard via UDP multicast or broadcast.
/// Minimal (<512 bytes) so it survives Tailscale MTU & odd routers (report §5.1).
class DiscoveredDevice {
  const DiscoveredDevice({
    required this.deviceIdPrefix,
    required this.name,
    required this.deviceType,
    required this.ip,
    required this.port,
    required this.protoVersion,
    required this.sourceRung,
    required this.lastHeardAt,
    this.fullDeviceId,
    this.isPairingOpen = false,
  });

  final String deviceIdPrefix;
  final String? fullDeviceId;
  final String name;
  final String deviceType;
  final String ip;
  final int port;
  final int protoVersion;
  final String sourceRung; // 'udp_multicast' | 'udp_unicast' | 'remembered' | 'qr' | 'manual'
  final DateTime lastHeardAt;
  final bool isPairingOpen;

  String get key => fullDeviceId ?? '$deviceIdPrefix@$ip:$port';
}

/// Custom multi-interface UDP discovery announcer/listener.
/// Sends to THREE destinations to survive AP filtering differences (report §5.1):
///   1. Link-local multicast group (224.0.0.167)
///   2. Subnet directed broadcast (e.g. 192.168.1.255)
///   3. Limited broadcast (255.255.255.255)
///
/// Only replies when `announce: true` to prevent broadcast storms (LocalSend rule).
class UdpAnnouncer {
  UdpAnnouncer({
    required this.localDeviceId,
    required this.getLocalName,
    required this.getTcpPort,
    required this.isPairingMode,
  });

  final String localDeviceId;
  final String Function() getLocalName;
  final int Function() getTcpPort;
  final bool Function() isPairingMode;

  final StreamController<DiscoveredDevice> _discoveredController =
      StreamController<DiscoveredDevice>.broadcast();
  final List<RawDatagramSocket> _sockets = [];
  RawDatagramSocket? _primarySocket;
  bool _running = false;
  final Random _rng = Random.secure();

  Stream<DiscoveredDevice> get discovered => _discoveredController.stream;
  bool get isRunning => _running;
  String get _prefix =>
      localDeviceId.length >= 16 ? localDeviceId.substring(0, 16) : localDeviceId;

  Future<void> start() async {
    if (_running) return;
    _running = true;

    // Bind main UDP listener on anyIPv4:53319 with reuseAddress so multiple interfaces work.
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        SyncConstants.discoveryUdpPort,
        reuseAddress: true,
        reusePort: false,
      );
      socket.broadcastEnabled = true;
      socket.multicastLoopback = false;
      socket.multicastHops = 1;
      _primarySocket = socket;
      _sockets.add(socket);

      final multicastAddr = InternetAddress(SyncConstants.multicastGroupIpv4);
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        try {
          socket.joinMulticast(multicastAddr, iface);
        } catch (_) {
          // Some virtual adapters refuse multicast join; ignore safely.
        }
      }
      // Fallback join without explicit interface
      try {
        socket.joinMulticast(multicastAddr);
      } catch (_) {}

      socket.listen(
        (event) {
          if (event == RawSocketEvent.read) {
            _handleRead(socket);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Even if port 53319 is busy, fall back to ephemeral sender socket.
      try {
        final fallback = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          0,
          reuseAddress: true,
        );
        fallback.broadcastEnabled = true;
        fallback.multicastHops = 1;
        _primarySocket = fallback;
        _sockets.add(fallback);
        fallback.listen(
          (event) {
            if (event == RawSocketEvent.read) {
              _handleRead(fallback);
            }
          },
          onError: (_) {},
        );
      } catch (_) {}
    }
  }

  /// Sends one minimal announcement packet across multicast + directed + limited broadcast.
  Future<void> sendAnnouncement({bool expectReply = true}) async {
    final socket = _primarySocket;
    if (socket == null || !_running) return;
    final port = getTcpPort();
    if (port <= 0) return;

    final bytes = _buildPayload(announce: expectReply, tcpPort: port);
    final dests = <InternetAddress>{
      InternetAddress(SyncConstants.multicastGroupIpv4),
      InternetAddress('255.255.255.255'),
    };

    final ifaces = await PlatformInfo.listIpv4Interfaces();
    for (final iface in ifaces) {
      if (iface.broadcastIpv4 != null) {
        try {
          dests.add(InternetAddress(iface.broadcastIpv4!));
        } catch (_) {}
      }
    }

    for (final addr in dests) {
      try {
        socket.send(bytes, addr, SyncConstants.discoveryUdpPort);
      } catch (_) {
        // Ignore per-interface send errors (e.g., VPN or isolated adapter).
      }
    }
  }

  /// Sends a unicast reply directly to a peer that asked with `announce: true`.
  void _sendUnicastReply(InternetAddress target) {
    final socket = _primarySocket;
    if (socket == null || !_running) return;
    final port = getTcpPort();
    if (port <= 0) return;
    try {
      final bytes = _buildPayload(announce: false, tcpPort: port);
      socket.send(bytes, target, SyncConstants.discoveryUdpPort);
    } catch (_) {}
  }

  List<int> _buildPayload({required bool announce, required int tcpPort}) {
    final nonce = _rng.nextInt(0x7fffffff);
    // Generic name when not actively pairing to reduce passive LAN fingerprinting (report §5.4).
    final payload = <String, dynamic>{
      'v': 1,
      'id': _prefix,
      'n': getLocalName(),
      't': PlatformInfo.deviceType,
      'p': tcpPort,
      'pv': SyncConstants.protocolVersion,
      'nc': nonce,
      'a': announce,
      'pm': isPairingMode(),
    };
    final encoded = utf8.encode(jsonEncode(payload));
    if (encoded.length > SyncConstants.maxAnnouncementBytes) {
      payload['n'] = PlatformInfo.deviceType == 'desktop' ? 'PC' : 'Phone';
      return utf8.encode(jsonEncode(payload));
    }
    return encoded;
  }

  void _handleRead(RawDatagramSocket socket) {
    Datagram? dg;
    while ((dg = socket.receive()) != null) {
      try {
        final raw = utf8.decode(dg!.data, allowMalformed: true);
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;

        final idPrefix = decoded['id'] as String?;
        final tcpPort = (decoded['p'] as num?)?.toInt();
        if (idPrefix == null || tcpPort == null || tcpPort <= 0) continue;

        // Ignore our own announcements.
        if (idPrefix == _prefix) continue;

        final senderIp = dg.address.address;
        final name = (decoded['n'] as String?) ?? 'Sync device';
        final type = (decoded['t'] as String?) ?? 'other';
        final protoVersion = (decoded['pv'] as num?)?.toInt() ?? 1;
        final announce = decoded['a'] == true;
        final pairingOpen = decoded['pm'] == true;

        final device = DiscoveredDevice(
          deviceIdPrefix: idPrefix,
          name: name,
          deviceType: type,
          ip: senderIp,
          port: tcpPort,
          protoVersion: protoVersion,
          sourceRung: announce ? 'udp_multicast' : 'udp_unicast',
          lastHeardAt: DateTime.now(),
          isPairingOpen: pairingOpen,
        );

        if (!_discoveredController.isClosed) {
          _discoveredController.add(device);
        }

        if (announce) {
          _sendUnicastReply(dg.address);
        }
      } catch (_) {
        // Ignore malformed packets from other LAN apps.
      }
    }
  }

  Future<void> stop() async {
    _running = false;
    for (final s in _sockets) {
      s.close();
    }
    _sockets.clear();
    _primarySocket = null;
    await _discoveredController.close();
  }
}
