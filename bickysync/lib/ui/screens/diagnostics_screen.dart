import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../core/latency_stats.dart';
import '../../core/platform_info.dart';
import '../../data/database.dart';
import '../../engine/sync_engine.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  bool? _batteryUnrestricted;

  @override
  void initState() {
    super.initState();
    _checkAndroidHealth();
  }

  Future<void> _checkAndroidHealth() async {
    if (!Platform.isAndroid) return;
    final svc = ref.read(androidServiceProvider);
    if (svc != null) {
      final unrestricted = await svc.isIgnoringBatteryOptimizations();
      if (mounted) setState(() => _batteryUnrestricted = unrestricted);
    }
  }

  Future<void> _requestBatteryExemption() async {
    await ref.read(androidServiceProvider)?.requestBatteryExemption();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await _checkAndroidHealth();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final ifacesAsync = ref.watch(localInterfacesProvider);
    final profilesAsync = ref.watch(windowsNetworkProfilesProvider);
    final eventsAsync = ref.watch(diagnosticEventsProvider);
    final rejectedAsync = ref.watch(rejectedAttemptsProvider);
    final hasLive = snap?.hasLivePeer ?? false;
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final isAndroid = Platform.isAndroid;

    final profiles = profilesAsync.valueOrNull ?? const <WindowsNetworkProfile>[];
    final publicWifi = Platform.isWindows
        ? profiles
            .where((p) =>
                p.isPublic &&
                !p.interfaceAlias.toLowerCase().contains('warp'))
            .toList()
        : const <WindowsNetworkProfile>[];
    final issueCount = (isAndroid && _batteryUnrestricted == false ? 1 : 0) +
        (publicWifi.isNotEmpty ? 1 : 0);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (isWide)
              PageHeader(
                title: 'Connection health',
                subtitle:
                    'Latency, background limits, network reachability and security.',
                trailing: StatusPill(
                  live: hasLive,
                  label: hasLive ? 'Link live' : 'Waiting',
                ),
              ),
            _HealthHero(
              snap: snap,
              hasLive: hasLive,
              issueCount: issueCount,
              publicWifi: publicWifi,
              onRescan: () => ref.read(syncEngineProvider).triggerRescan(),
            ),
            const SizedBox(height: 14),
            _LatencyCard(
              rtt: snap?.rttLatency,
              opSync: snap?.opSyncLatency,
              onPing: () => ref.read(syncEngineProvider).sendPingNow(),
            ),
            if (isAndroid) ...[
              const SizedBox(height: 14),
              _StatusCard(
                icon: _batteryUnrestricted == true
                    ? Icons.battery_saver_rounded
                    : Icons.battery_alert_rounded,
                color: _batteryUnrestricted == true
                    ? AppTheme.accent
                    : AppTheme.warning,
                title: 'Background sync',
                body: _batteryUnrestricted == null
                    ? 'Checking Android battery settings…'
                    : (_batteryUnrestricted == true
                        ? 'Unrestricted. DeskTwin can keep the encrypted link alive while the screen is off.'
                        : 'Battery optimization is on. Android may delay sync until you unlock the phone.'),
                actionLabel:
                    _batteryUnrestricted == true ? null : 'Allow background sync',
                onAction: _batteryUnrestricted == true
                    ? null
                    : _requestBatteryExemption,
              ),
            ],
            const SizedBox(height: 14),
            _NetworkCard(
              ifacesAsync: ifacesAsync,
              profiles: profiles,
              onRefresh: () {
                ref.invalidate(localInterfacesProvider);
                ref.invalidate(windowsNetworkProfilesProvider);
              },
            ),
            const SizedBox(height: 14),
            _SecurityCard(rejectedAsync: rejectedAsync),
            const SizedBox(height: 14),
            _EventsCard(
              eventsAsync: eventsAsync,
              onClear: () => ref.read(repositoryProvider).clearDiagnostics(),
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthHero extends StatelessWidget {
  const _HealthHero({
    required this.snap,
    required this.hasLive,
    required this.issueCount,
    required this.publicWifi,
    required this.onRescan,
  });

  final SyncEngineSnapshot? snap;
  final bool hasLive;
  final int issueCount;
  final List<WindowsNetworkProfile> publicWifi;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final isRunning = snap?.isRunning == true;
    final String title;
    if (hasLive) {
      title = issueCount == 0
          ? 'Link looks healthy.'
          : 'Connected, with $issueCount ${issueCount == 1 ? 'check' : 'checks'} to clear.';
    } else if (isRunning) {
      title = issueCount == 0
          ? 'Waiting for a paired device.'
          : 'Not connected yet.';
    } else {
      title = 'Sync engine is stopped.';
    }

    final String body;
    if (hasLive) {
      body = publicWifi.isNotEmpty
          ? 'Your link is live. This network is marked Public, which can interfere with automatic discovery next time.'
          : 'Traffic is moving over an encrypted link. Latency and delivery checks are below.';
    } else if (issueCount > 0) {
      body =
          'Clear the highlighted checks below, then rescan. If nothing appears, pair once with the QR code.';
    } else {
      body =
          'Keep DeskTwin open on both devices. It tries USB first, then direct Wi-Fi, then the encrypted relay.';
    }

    final statusColor =
        hasLive ? AppTheme.accent : (isRunning ? AppTheme.warning : AppTheme.danger);

    return AppCard(
      padding: null,
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -24,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(210, 210),
                painter: SignalArcsPainter(color: statusColor),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusPill(
                      live: hasLive,
                      label: hasLive
                          ? 'CONNECTED'
                          : (isRunning ? 'SEARCHING' : 'STOPPED'),
                    ),
                    const Spacer(),
                    Pill(
                      label: issueCount == 0
                          ? 'ALL CLEAR'
                          : '$issueCount TO CHECK',
                      color: issueCount == 0 ? AppTheme.accent : AppTheme.warning,
                      icon: issueCount == 0
                          ? Icons.check_circle_outline_rounded
                          : Icons.error_outline_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontSize: 28,
                        height: 1.08,
                      ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Text(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textSecondary,
                          height: 1.45,
                        ),
                  ),
                ),
                if (!hasLive && isRunning) ...[
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: onRescan,
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: const Text('Rescan network'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LatencyCard extends StatelessWidget {
  const _LatencyCard({
    required this.rtt,
    required this.opSync,
    required this.onPing,
  });

  final LatencySnapshot? rtt;
  final LatencySnapshot? opSync;
  final VoidCallback onPing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.speed_rounded,
                color: AppTheme.accent,
                size: 40,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Latency', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 1),
                    Text(
                      'Never just an average — p50, p95, p99 and max',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onPing,
                icon: const Icon(Icons.network_ping_rounded, size: 17),
                label: const Text('Ping'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final rttBlock = _LatencyBlock(
                label: 'Control round-trip',
                count: rtt?.count ?? 0,
                p50: rtt?.p50Ms,
                p95: rtt?.p95Ms,
                p99: rtt?.p99Ms,
                max: rtt?.maxMs,
              );
              final syncBlock = _LatencyBlock(
                label: 'Op sync delivery',
                count: opSync?.count ?? 0,
                p50: opSync?.p50Ms,
                p95: opSync?.p95Ms,
                p99: opSync?.p99Ms,
                max: opSync?.maxMs,
              );
              if (constraints.maxWidth >= 660) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: rttBlock),
                    const SizedBox(
                      height: 146,
                      child: VerticalDivider(width: 32),
                    ),
                    Expanded(child: syncBlock),
                  ],
                );
              }
              return Column(
                children: [
                  rttBlock,
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Divider(),
                  ),
                  syncBlock,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LatencyBlock extends StatelessWidget {
  const _LatencyBlock({
    required this.label,
    required this.count,
    required this.p50,
    required this.p95,
    required this.p99,
    required this.max,
  });

  final String label;
  final int count;
  final double? p50;
  final double? p95;
  final double? p99;
  final double? max;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.titleSmall),
            ),
            Text(
              '$count ${count == 1 ? 'sample' : 'samples'}',
              style: const TextStyle(
                fontFamily: AppTheme.monoFamily,
                fontSize: 10.5,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatMs(p50),
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: AppTheme.accent,
                    fontSize: 32,
                    height: 1,
                  ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                'typical (p50)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textMuted,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.bg.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              _SmallMetric(label: 'p95', value: formatMs(p95), color: AppTheme.accentCyan),
              _SmallMetric(label: 'p99', value: formatMs(p99), color: AppTheme.warning),
              _SmallMetric(label: 'MAX', value: formatMs(max), color: AppTheme.textPrimary),
            ],
          ),
        ),
      ],
    );
  }
}

class _SmallMetric extends StatelessWidget {
  const _SmallMetric({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.monoFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlyphTile(icon: icon, color: color, size: 42, iconSize: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(body, style: Theme.of(context).textTheme.bodySmall),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NetworkCard extends StatelessWidget {
  const _NetworkCard({
    required this.ifacesAsync,
    required this.profiles,
    required this.onRefresh,
  });

  final AsyncValue<List<NetworkInterfaceInfo>> ifacesAsync;
  final List<WindowsNetworkProfile> profiles;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.lan_rounded,
                color: AppTheme.accentCyan,
                size: 40,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Network & firewall',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 1),
                    Text(
                      Platform.isWindows
                          ? 'Local addresses and Windows network profile'
                          : 'Addresses this device can be reached on',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh network info',
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded, size: 21),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ifacesAsync.when(
            data: (ifaces) {
              if (ifaces.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'No active IPv4 interfaces found.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < ifaces.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _InterfaceRow(info: ifaces[i]),
                  ],
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
            error: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Could not list network interfaces.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppTheme.danger),
              ),
            ),
          ),
          if (Platform.isWindows && profiles.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            Text(
              'WINDOWS NETWORK PROFILE',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    color: AppTheme.textMuted,
                  ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < profiles.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _ProfileRow(profile: profiles[i]),
            ],
          ],
        ],
      ),
    );
  }
}

class _InterfaceRow extends StatelessWidget {
  const _InterfaceRow({required this.info});

  final NetworkInterfaceInfo info;

  @override
  Widget build(BuildContext context) {
    final tags = [
      if (info.isTailscale) 'Tailscale',
      if (info.isVirtual) 'Virtual',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.settings_ethernet_rounded,
              size: 18, color: AppTheme.textMuted),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              tags.isEmpty ? info.name : '${info.name} · ${tags.join(' · ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                  ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            info.ipv4,
            style: const TextStyle(
              fontFamily: AppTheme.monoFamily,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.accentCyan,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.profile});

  final WindowsNetworkProfile profile;

  @override
  Widget build(BuildContext context) {
    final color = profile.isPublic ? AppTheme.warning : AppTheme.accent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(
            profile.isPublic
                ? Icons.shield_outlined
                : Icons.verified_user_outlined,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '${profile.interfaceAlias} · ${profile.networkName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          Pill(label: profile.category.toUpperCase(), color: color),
        ],
      ),
    );
  }
}

class _SecurityCard extends StatelessWidget {
  const _SecurityCard({required this.rejectedAsync});

  final AsyncValue<List<RejectedAttempt>> rejectedAsync;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.security_rounded,
                color: AppTheme.warning,
                size: 40,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Unknown connection attempts',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 1),
                    Text(
                      'Devices that failed identity or pairing checks',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          rejectedAsync.when(
            data: (rows) {
              if (rows.isEmpty) {
                return Row(
                  children: [
                    const Icon(Icons.verified_user_rounded,
                        size: 17, color: AppTheme.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'None recorded. No unknown device has tried to connect.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.textSecondary,
                            ),
                      ),
                    ),
                  ],
                );
              }
              final shown = rows.take(15).toList();
              return Column(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${shown[i].claimedName} · ${shown[i].remoteIp}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  shown[i].reason,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatClockTime(
                              DateTime.fromMillisecondsSinceEpoch(
                                shown[i].timestampMs,
                              ),
                            ),
                            style: const TextStyle(
                              fontFamily: AppTheme.monoFamily,
                              fontSize: 10.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _EventsCard extends StatelessWidget {
  const _EventsCard({required this.eventsAsync, required this.onClear});

  final AsyncValue<List<DiagnosticEvent>> eventsAsync;
  final VoidCallback onClear;

  Color _categoryColor(String category) {
    switch (category) {
      case 'security':
        return AppTheme.warning;
      case 'transport':
      case 'file':
        return AppTheme.accentCyan;
      case 'sync':
        return AppTheme.accent;
      default:
        return AppTheme.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.receipt_long_rounded,
                color: AppTheme.textSecondary,
                size: 40,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Engine events',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 1),
                    Text(
                      'Most recent 30 discovery, transport and sync events',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onClear,
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          eventsAsync.when(
            data: (events) {
              if (events.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'No events recorded yet.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              }
              final shown = events.take(30).toList();
              return Column(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 60,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                formatClockTime(
                                  DateTime.fromMillisecondsSinceEpoch(
                                    shown[i].timestampMs,
                                  ),
                                ),
                                style: const TextStyle(
                                  fontFamily: AppTheme.monoFamily,
                                  fontSize: 10,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Pill(
                              label: shown[i].category.toUpperCase(),
                              color: _categoryColor(shown[i].category),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              shown[i].detail != null
                                  ? '${shown[i].message} — ${shown[i].detail}'
                                  : shown[i].message,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12.3,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
