import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  final void Function(int tabIndex) onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshotAsync = ref.watch(engineSnapshotProvider);
    final peersAsync = ref.watch(pairedPeersProvider);
    final notesAsync = ref.watch(activeNotesProvider);
    final transfersAsync = ref.watch(fileTransfersProvider);
    final profilesAsync = ref.watch(windowsNetworkProfilesProvider);

    final snap = snapshotAsync.valueOrNull;
    final sessions = snap?.sessions ?? const [];
    final selectedId = ref.watch(selectedPeerIdProvider);
    final hasLive = snap?.hasLivePeer ?? false;
    final primary = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Pairing approval banner(s)
        if (snap != null && snap.pendingPairings.isNotEmpty)
          ...snap.pendingPairings.map(
            (req) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                color: const Color(0xFF132620),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppTheme.accent, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_user,
                              color: AppTheme.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              req.isIncoming
                                  ? '${req.name} wants to pair'
                                  : 'Waiting for ${req.name} to confirm',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTheme.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Text(
                              req.formattedCode,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                                color: AppTheme.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Text(
                              'Verify this 6-digit code matches on both screens before accepting.',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (req.isIncoming) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => ref
                                  .read(syncEngineProvider)
                                  .rejectPairing(req.deviceId),
                              child: const Text('Decline'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () => ref
                                  .read(syncEngineProvider)
                                  .acceptPairing(req.deviceId),
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Pair & Trust'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Windows Public network warning banner (common cause of invisible devices)
        profilesAsync.maybeWhen(
          data: (profiles) {
            final publicWifi = profiles.where((p) =>
                p.isPublic &&
                !p.interfaceAlias.toLowerCase().contains('warp'));
            if (publicWifi.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                color: const Color(0xFF231D11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppTheme.warning),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: AppTheme.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Wi-Fi "${publicWifi.first.networkName}" is set to Public. '
                          'Windows Firewall may block auto-discovery. Switch to Private in Windows Settings or use QR / Tailscale.',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      TextButton(
                        onPressed: () => onNavigate(5),
                        child: const Text('Details'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),

        // Hero connection card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasLive
                            ? AppTheme.accent
                            : (snap?.isRunning == true
                                ? AppTheme.warning
                                : AppTheme.danger),
                        boxShadow: hasLive
                            ? [
                                BoxShadow(
                                  color: AppTheme.accent.withValues(alpha: 0.5),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        hasLive
                            ? (primary?.isUsb == true
                                ? 'CONNECTED • USB TURBO'
                                : (primary?.isRelayed == true
                                    ? 'CONNECTED • CLOUDFLARE RELAY'
                                    : 'CONNECTED • LAN DIRECT'))
                            : 'WAITING FOR PAIRED DEVICE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: hasLive
                              ? (primary?.isUsb == true
                                  ? const Color(0xFF34D399)
                                  : (primary?.isRelayed == true
                                      ? AppTheme.accentCyan
                                      : AppTheme.accent))
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (snap != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Text(
                          sessions.length > 1
                              ? '${sessions.length} devices · :${snap.boundPort ?? "—"}'
                              : 'Port ${snap.boundPort ?? "—"}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
                if (sessions.length > 1) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: sessions.map((s) {
                        final isSel = primary?.deviceId == s.deviceId;
                        final badge = s.isUsb
                            ? 'USB'
                            : (s.isRelayed ? 'Relay' : 'LAN');
                        final dotColor = s.isUsb
                            ? const Color(0xFF34D399)
                            : (s.isRelayed
                                ? AppTheme.accentCyan
                                : AppTheme.accent);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: isSel,
                            onSelected: (_) => ref
                                .read(selectedPeerIdProvider.notifier)
                                .state = s.deviceId,
                            avatar: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: dotColor,
                              ),
                            ),
                            label: Text(
                              '${s.name} · $badge'
                              '${s.lastRttMs != null ? " (${s.lastRttMs!.round()}ms)" : ""}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  hasLive && primary != null
                      ? primary.name
                      : (peersAsync.valueOrNull?.isNotEmpty == true
                          ? 'Reconnecting to ${peersAsync.valueOrNull!.first.name}…'
                          : 'No device paired yet'),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasLive && primary != null
                      ? (primary.isUsb
                          ? 'USB cable TLS 1.3 · Max speed files & smooth 24 FPS remote control (zero Wi-Fi used)'
                          : (primary.isRelayed
                              ? 'WSS port 443 · AES-256-CTR + HMAC-SHA256 relay (campus/remote safe)'
                              : '${primary.remoteIp}:${primary.remotePort} · '
                                  'TCP_NODELAY control + dedicated bulk channel'))
                      : 'Pair once with QR or 6-char code — auto-upgrades USB Cable > LAN Direct > Cloudflare Relay.',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MetricChip(
                      label: 'RTT',
                      value: formatMs(primary?.lastRttMs),
                      accent: hasLive ? AppTheme.accent : null,
                    ),
                    _MetricChip(
                      label: 'Op Sync p50',
                      value: formatMs(snap?.opSyncLatency.p50Ms),
                      accent: AppTheme.accentCyan,
                    ),
                    _MetricChip(
                      label: 'Last Sync',
                      value: formatRelativeTime(snap?.lastSyncAt),
                    ),
                    _MetricChip(
                      label: 'Discovery',
                      value: snap?.lastActiveRung ?? 'idle',
                    ),
                  ],
                ),
                if (snap?.lastClipboardBanner != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.content_paste,
                            size: 15, color: AppTheme.accentCyan),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            snap!.lastClipboardBanner!,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Quick actions grid
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 620;
            final tiles = [
              _QuickActionCard(
                icon: Icons.upload_file_rounded,
                title: 'Send File',
                subtitle: 'Bulk TLS + SHA-256',
                color: AppTheme.accent,
                onTap: () async {
                  if (!hasLive) {
                    onNavigate(4);
                    return;
                  }
                  final result = await FilePicker.pickFiles(
                    allowMultiple: true,
                  );
                  if (result == null) return;
                  final paths = result.paths.whereType<String>().toList();
                  if (paths.isNotEmpty) {
                    await ref
                        .read(syncEngineProvider)
                        .sendFilesToPrimaryPeer(paths);
                    onNavigate(1);
                  }
                },
              ),
              _QuickActionCard(
                icon: Icons.content_copy_rounded,
                title: 'Send Clipboard',
                subtitle: 'One-tap ephemeral push',
                color: AppTheme.accentCyan,
                onTap: () =>
                    ref.read(syncEngineProvider).sendCurrentClipboardNow(),
              ),
              _QuickActionCard(
                icon: Icons.qr_code_2_rounded,
                title: 'Pair Device',
                subtitle: 'QR or 6-digit code',
                color: const Color(0xFFA78BFA),
                onTap: () => onNavigate(4),
              ),
              _QuickActionCard(
                icon: Icons.radar_rounded,
                title: 'Rescan LAN',
                subtitle: 'Unicast + UDP burst',
                color: AppTheme.warning,
                onTap: () => ref.read(syncEngineProvider).triggerRescan(),
              ),
            ];
            if (isWide) {
              return Row(
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    Expanded(child: tiles[i]),
                    if (i < tiles.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }
            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.55,
              children: tiles,
            );
          },
        ),

        const SizedBox(height: 18),

        // Bottom summary row: Recent Transfers & Recent Notes
        LayoutBuilder(
          builder: (context, constraints) {
            final recentTransfers =
                (transfersAsync.valueOrNull ?? []).take(4).toList();
            final recentNotes = (notesAsync.valueOrNull ?? []).take(4).toList();

            final transfersCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Recent Transfers',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => onNavigate(1),
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    if (recentTransfers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No file transfers yet. Drop a file on the Files tab to send at full LAN speed.',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 13),
                        ),
                      )
                    else
                      ...recentTransfers.map(
                        (t) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            t.direction == 'send'
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            color: t.status == 'completed'
                                ? AppTheme.accent
                                : AppTheme.accentCyan,
                            size: 20,
                          ),
                          title: Text(t.fileName,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${formatBytes(t.totalBytes)} · ${t.status}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );

            final notesCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Recent Notes',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => onNavigate(3),
                          child: const Text('Open'),
                        ),
                      ],
                    ),
                    if (recentNotes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No notes yet. Local SQLite updates instantaneously and syncs in milliseconds.',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 13),
                        ),
                      )
                    else
                      ...recentNotes.map(
                        (n) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.sticky_note_2_outlined,
                              size: 20, color: AppTheme.textSecondary),
                          title: Text(
                            n.title.isEmpty ? 'Untitled note' : n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            n.body.isEmpty ? 'Empty' : n.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onTap: () => onNavigate(3),
                        ),
                      ),
                  ],
                ),
              ),
            );

            if (constraints.maxWidth > 760) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: transfersCard),
                  const SizedBox(width: 14),
                  Expanded(child: notesCard),
                ],
              );
            }
            return Column(
              children: [
                transfersCard,
                const SizedBox(height: 14),
                notesCard,
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: accent ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14.5),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                    fontSize: 11.5, color: AppTheme.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
