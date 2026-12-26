import 'dart:io';

class NetworkInterfaceInfo {
  const NetworkInterfaceInfo({
    required this.name,
    required this.ipv4,
    this.broadcastIpv4,
    this.isTailscale = false,
    this.isVirtual = false,
  });

  final String name;
  final String ipv4;
  final String? broadcastIpv4;
  final bool isTailscale;
  final bool isVirtual;
}

class WindowsNetworkProfile {
  const WindowsNetworkProfile({
    required this.interfaceAlias,
    required this.networkName,
    required this.category,
  });

  final String interfaceAlias;
  final String networkName;
  final String category; // Public, Private, DomainAuthenticated

  bool get isPublic => category.toLowerCase() == 'public';
}

class PlatformInfo {
  PlatformInfo._();

  static String get deviceType {
    if (Platform.isWindows) return 'desktop';
    if (Platform.isAndroid) return 'mobile';
    return 'other';
  }

  static String get defaultDeviceName {
    final host = Platform.localHostname.trim();
    if (host.isNotEmpty && host.toLowerCase() != 'localhost') {
      return host;
    }
    return Platform.isWindows ? 'Windows PC' : 'Android Phone';
  }

  static Future<List<NetworkInterfaceInfo>> listIpv4Interfaces() async {
    final results = <NetworkInterfaceInfo>[];
    final prefixMap = await _getWindowsPrefixLengths();
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        final lowerName = iface.name.toLowerCase();
        final isVirtual = lowerName.contains('vmware') ||
            lowerName.contains('virtualbox') ||
            lowerName.contains('vbox') ||
            lowerName.contains('hyper-v') ||
            lowerName.contains('wsl') ||
            lowerName.contains('vethernet');
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('127.') || ip.startsWith('169.254.')) continue;
          final isTailscale = _isTailscaleIp(ip) ||
              lowerName.contains('tailscale');
          final prefixLen = prefixMap[ip] ?? 24;
          results.add(
            NetworkInterfaceInfo(
              name: iface.name,
              ipv4: ip,
              broadcastIpv4: _computeBroadcast(ip, prefixLen),
              isTailscale: isTailscale,
              isVirtual: isVirtual,
            ),
          );
        }
      }
    } catch (_) {
      // Ignore interface enumeration failures gracefully
    }
    // Prefer physical LAN IPs first, then Tailscale, then virtual adapters
    results.sort((a, b) {
      int score(NetworkInterfaceInfo i) {
        if (!i.isVirtual && !i.isTailscale && _isPrivateLan(i.ipv4)) return 0;
        if (i.isTailscale) return 1;
        if (!i.isVirtual) return 2;
        return 3;
      }
      return score(a).compareTo(score(b));
    });
    return results;
  }

  static bool _isPrivateLan(String ip) {
    return ip.startsWith('192.168.') ||
        ip.startsWith('10.') ||
        _is172Private(ip);
  }

  static bool _is172Private(String ip) {
    if (!ip.startsWith('172.')) return false;
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final second = int.tryParse(parts[1]) ?? -1;
    return second >= 16 && second <= 31;
  }

  /// Tailscale CGNAT range: 100.64.0.0/10 (100.64.x.x - 100.127.x.x)
  static bool _isTailscaleIp(String ip) {
    if (!ip.startsWith('100.')) return false;
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final second = int.tryParse(parts[1]) ?? -1;
    return second >= 64 && second <= 127;
  }

  /// Computes the exact directed IPv4 broadcast address for any CIDR prefix
  /// (fixes `/19` campus networks like 10.84.21.158/19 -> 10.84.31.255).
  static String? _computeBroadcast(String ip, int prefixLen) {
    final parts = ip.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null)) return null;
    final clamped = prefixLen.clamp(0, 32);
    final ipInt = (parts[0]! << 24) |
        (parts[1]! << 16) |
        (parts[2]! << 8) |
        parts[3]!;
    final mask = clamped == 0 ? 0 : (0xFFFFFFFF << (32 - clamped)) & 0xFFFFFFFF;
    final bcast = ipInt | (~mask & 0xFFFFFFFF);
    return '${(bcast >> 24) & 0xFF}.${(bcast >> 16) & 0xFF}.'
        '${(bcast >> 8) & 0xFF}.${bcast & 0xFF}';
  }

  static Future<Map<String, int>> _getWindowsPrefixLengths() async {
    if (!Platform.isWindows) return const {};
    try {
      final result = await Process.run(
        'powershell',
        <String>[
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          r'Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { "$($_.IPAddress)|$($_.PrefixLength)" }',
        ],
      ).timeout(const Duration(seconds: 3));
      if (result.exitCode != 0) return const {};
      final map = <String, int>{};
      for (final raw in (result.stdout as String).split(RegExp(r'\r?\n'))) {
        final parts = raw.trim().split('|');
        if (parts.length == 2) {
          final len = int.tryParse(parts[1]);
          if (len != null && len > 0 && len <= 32) {
            map[parts[0]] = len;
          }
        }
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  /// Inspects Windows network profiles (Public blocks LAN discovery & inbound TCP).
  static Future<List<WindowsNetworkProfile>> getWindowsNetworkProfiles() async {
    if (!Platform.isWindows) return const [];
    try {
      final result = await Process.run(
        'powershell',
        <String>[
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          r'Get-NetConnectionProfile | ForEach-Object { "$($_.InterfaceAlias)|$($_.Name)|$($_.NetworkCategory)" }',
        ],
      ).timeout(const Duration(seconds: 4));
      if (result.exitCode != 0) return const [];
      final lines = (result.stdout as String)
          .split(RegExp(r'\r?\n'))
          .map((l) => l.trim())
          .where((l) => l.contains('|'));
      return lines.map((line) {
        final parts = line.split('|');
        return WindowsNetworkProfile(
          interfaceAlias: parts.isNotEmpty ? parts[0] : 'Unknown',
          networkName: parts.length > 1 ? parts[1] : 'Unknown',
          category: parts.length > 2 ? parts[2] : 'Unknown',
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }
}
