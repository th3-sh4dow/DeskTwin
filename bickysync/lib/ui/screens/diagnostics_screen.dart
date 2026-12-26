import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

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

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final ifacesAsync = ref.watch(localInterfacesProvider);
    final profilesAsync = ref.watch(windowsNetworkProfilesProvider);
    final eventsAsync = ref.watch(diagnosticEventsProvider);
    final rejectedAsync = ref.watch(rejectedAttemptsProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Latency percentile card (report §10 — never averages alone)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.speed_rounded, color: AppTheme.accent),
                    const SizedBox(width: 8),
                    const Text(
                      'Latency Telemetry (p50 / p95 / p99 / max)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          ref.read(syncEngineProvider).sendPingNow(),
                      icon: const Icon(Icons.network_ping, size: 16),
                      label: const Text('Ping'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _LatencyRow(
                  label: 'Control RTT',
                  count: snap?.rttLatency.count ?? 0,
                  p50: snap?.rttLatency.p50Ms,
                  p95: snap?.rttLatency.p95Ms,
                  p99: snap?.rttLatency.p99Ms,
                  max: snap?.rttLatency.maxMs,
                ),
                const Divider(height: 18),
                _LatencyRow(
                  label: 'Op Sync',
                  count: snap?.opSyncLatency.count ?? 0,
                  p50: snap?.opSyncLatency.p50Ms,
                  p95: snap?.opSyncLatency.p95Ms,
                  p99: snap?.opSyncLatency.p99Ms,
                  max: snap?.opSyncLatency.maxMs,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Android Background & Battery Health (report §8.2 & §8.4)
        if (Platform.isAndroid) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _batteryUnrestricted == true
                        ? Icons.battery_saver_rounded
                        : Icons.warning_amber_rounded,
                    color: _batteryUnrestricted == true
                        ? AppTheme.accent
                        : AppTheme.warning,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Android Background Sync Health',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          _batteryUnrestricted == true
                              ? 'Unrestricted battery ✓ — specialUse FGS keeps link live in Doze.'
                              : 'Battery optimization is ON — background sync may be delayed until screen turns on.',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (_batteryUnrestricted != true)
                    FilledButton.tonal(
                      onPressed: () async {
                        await ref
                            .read(androidServiceProvider)
                            ?.requestBatteryExemption();
                        await Future<void>.delayed(
                            const Duration(milliseconds: 500));
                        await _checkAndroidHealth();
                      },
                      child: const Text('Fix'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Network Interfaces & Windows Firewall Profile
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lan_rounded, color: AppTheme.accentCyan),
                    const SizedBox(width: 8),
                    const Text(
                      'Local Interfaces & Firewall Check',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 18),
                      onPressed: () {
                        ref.invalidate(localInterfacesProvider);
                        ref.invalidate(windowsNetworkProfilesProvider);
                      },
                    ),
                  ],
                ),
                ifacesAsync.when(
                  data: (ifaces) => Column(
                    children: ifaces
                        .map(
                          (i) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${i.name}${i.isTailscale ? " (Tailscale)" : i.isVirtual ? " (Virtual)" : ""}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                Text(
                                  i.ipv4,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12.5,
                                    color: AppTheme.accentCyan,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const Text('Could not list interfaces'),
                ),
                if (Platform.isWindows) ...[
                  const Divider(height: 20),
                  profilesAsync.when(
                    data: (profiles) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: profiles
                          .map(
                            (p) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Icon(
                                    p.isPublic
                                        ? Icons.shield_outlined
                                        : Icons.verified_user_outlined,
                                    size: 16,
                                    color: p.isPublic
                                        ? AppTheme.warning
                                        : AppTheme.accent,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${p.interfaceAlias} — ${p.networkName}',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                  Text(
                                    p.category,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: p.isPublic
                                          ? AppTheme.warning
                                          : AppTheme.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Rejected / Unknown Device Security Log (Syncthing intrusion visibility)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.security_rounded, color: AppTheme.warning),
                    SizedBox(width: 8),
                    Text(
                      'Rejected / Unknown Attempts',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                rejectedAsync.when(
                  data: (rows) {
                    if (rows.isEmpty) {
                      return const Text(
                        'None recorded — no unauthorized devices tried to connect.',
                        style: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12.5),
                      );
                    }
                    return Column(
                      children: rows
                          .take(15)
                          .map(
                            (r) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${r.claimedName} (${r.remoteIp})'),
                              subtitle: Text(r.reason,
                                  style: const TextStyle(fontSize: 11.5)),
                              trailing: Text(
                                formatClockTime(
                                  DateTime.fromMillisecondsSinceEpoch(
                                      r.timestampMs),
                                ),
                                style: const TextStyle(
                                    fontFamily: 'monospace', fontSize: 11),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Event Log
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Engine Events',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          ref.read(repositoryProvider).clearDiagnostics(),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                eventsAsync.when(
                  data: (events) => Column(
                    children: events
                        .take(30)
                        .map(
                          (e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatClockTime(
                                    DateTime.fromMillisecondsSinceEpoch(
                                        e.timestampMs),
                                  ),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceElevated,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    e.category,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.accentCyan,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    e.detail != null
                                        ? '${e.message} — ${e.detail}'
                                        : e.message,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LatencyRow extends StatelessWidget {
  const _LatencyRow({
    required this.label,
    required this.count,
    this.p50,
    this.p95,
    this.p99,
    this.max,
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
        Text(
          '$label ($count samples)',
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _cell('p50', formatMs(p50), AppTheme.accent),
            _cell('p95', formatMs(p95), AppTheme.accentCyan),
            _cell('p99', formatMs(p99), AppTheme.warning),
            _cell('max', formatMs(max), AppTheme.textPrimary),
          ],
        ),
      ],
    );
  }

  Widget _cell(String k, String v, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k,
                style: const TextStyle(
                    fontSize: 10.5, color: AppTheme.textSecondary)),
            Text(
              v,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: color,
              ),
            ),
          ],
        ),
      );
}
