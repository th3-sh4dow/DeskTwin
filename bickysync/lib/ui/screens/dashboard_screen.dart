import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../engine/sync_engine.dart';
import '../../providers/app_providers.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  final ValueChanged<AppDestination> onNavigate;

  Future<void> _sendFile(
    BuildContext context,
    WidgetRef ref, {
    required bool hasLive,
  }) async {
    if (!hasLive) {
      onNavigate(AppDestination.pair);
      return;
    }
    final result = await FilePicker.pickFiles(allowMultiple: true);
    if (result == null) return;
    final paths = result.paths.whereType<String>().toList();
    if (paths.isEmpty) return;
    await ref.read(syncEngineProvider).sendFilesToPrimaryPeer(paths);
    onNavigate(AppDestination.files);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshotAsync = ref.watch(engineSnapshotProvider);
    final peersAsync = ref.watch(pairedPeersProvider);
    final notesAsync = ref.watch(activeNotesProvider);
    final transfersAsync = ref.watch(fileTransfersProvider);
    final profilesAsync = ref.watch(windowsNetworkProfilesProvider);

    final snap = snapshotAsync.valueOrNull;
    final sessions = snap?.sessions ?? const <PeerSessionState>[];
    final selectedId = ref.watch(selectedPeerIdProvider);
    final hasLive = snap?.hasLivePeer ?? false;
    final primary = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );
    final peers = peersAsync.valueOrNull ?? const <Peer>[];
    final notes = notesAsync.valueOrNull ?? const <Note>[];
    final transfers = transfersAsync.valueOrNull ?? const <FileTransfer>[];
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final recentCount = isWide ? 4 : 3;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (snap != null && snap.pendingPairings.isNotEmpty) ...[
              ...snap.pendingPairings.map(
                (req) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PairingApprovalCard(
                    request: req,
                    onAccept: () => ref
                        .read(syncEngineProvider)
                        .acceptPairing(req.deviceId),
                    onDecline: () => ref
                        .read(syncEngineProvider)
                        .rejectPairing(req.deviceId),
                  ),
                ),
              ),
            ],
            profilesAsync.maybeWhen(
              data: (profiles) {
                final publicWifi = profiles.where(
                  (p) =>
                      p.isPublic &&
                      !p.interfaceAlias.toLowerCase().contains('warp'),
                );
                if (publicWifi.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _WifiNotice(
                    networkName: publicWifi.first.networkName,
                    onDetails: () => onNavigate(AppDestination.diagnostics),
                  ),
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),
            _ConnectionHero(
              snap: snap,
              sessions: sessions,
              primary: primary,
              hasLive: hasLive,
              selectedId: selectedId,
              firstPairedName: peers.isEmpty ? null : peers.first.name,
              isWide: isWide,
              onSelectPeer: (id) =>
                  ref.read(selectedPeerIdProvider.notifier).state = id,
              onPair: () => onNavigate(AppDestination.pair),
              onRescan: () => ref.read(syncEngineProvider).triggerRescan(),
            ),
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Quick actions',
              padding: EdgeInsets.only(bottom: 10),
            ),
            _QuickActions(
              isWide: isWide,
              hasLive: hasLive,
              onSendFile: () => _sendFile(context, ref, hasLive: hasLive),
              onSendClipboard: () =>
                  ref.read(syncEngineProvider).sendCurrentClipboardNow(),
              onPair: () => onNavigate(AppDestination.pair),
              onRescan: () => ref.read(syncEngineProvider).triggerRescan(),
            ),
            const SizedBox(height: 24),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _RecentTransfersCard(
                      transfers: transfers.take(recentCount).toList(),
                      onViewAll: () => onNavigate(AppDestination.files),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _RecentNotesCard(
                      notes: notes.take(recentCount).toList(),
                      onOpen: () => onNavigate(AppDestination.notes),
                    ),
                  ),
                ],
              )
            else ...[
              _RecentTransfersCard(
                transfers: transfers.take(recentCount).toList(),
                onViewAll: () => onNavigate(AppDestination.files),
              ),
              const SizedBox(height: 12),
              _RecentNotesCard(
                notes: notes.take(recentCount).toList(),
                onOpen: () => onNavigate(AppDestination.notes),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConnectionHero extends StatelessWidget {
  const _ConnectionHero({
    required this.snap,
    required this.sessions,
    required this.primary,
    required this.hasLive,
    required this.selectedId,
    required this.firstPairedName,
    required this.isWide,
    required this.onSelectPeer,
    required this.onPair,
    required this.onRescan,
  });

  final SyncEngineSnapshot? snap;
  final List<PeerSessionState> sessions;
  final PeerSessionState? primary;
  final bool hasLive;
  final String? selectedId;
  final String? firstPairedName;
  final bool isWide;
  final ValueChanged<String> onSelectPeer;
  final VoidCallback onPair;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUsb = primary?.isUsb == true;
    final isRelayed = primary?.isRelayed == true;
    final routeColor = hasLive
        ? (isUsb
            ? AppTheme.accent
            : (isRelayed ? AppTheme.accentCyan : AppTheme.accent))
        : (snap?.isRunning == true ? AppTheme.warning : AppTheme.danger);

    final String eyebrow;
    if (hasLive) {
      eyebrow = isUsb
          ? 'USB TURBO'
          : (isRelayed ? 'RELAY LINK' : 'DIRECT LINK');
    } else if (snap?.isRunning == true) {
      eyebrow = firstPairedName == null ? 'NOT PAIRED' : 'SEARCHING';
    } else {
      eyebrow = 'ENGINE STOPPED';
    }

    final String title;
    if (hasLive && primary != null) {
      title = primary!.name;
    } else if (firstPairedName != null) {
      title = 'Looking for $firstPairedName';
    } else {
      title = 'No device paired yet';
    }

    final String description;
    if (hasLive && primary != null) {
      if (primary!.isUsb) {
        description =
            'USB cable link. Files and remote traffic stay off Wi-Fi.';
      } else if (primary!.isRelayed) {
        description =
            'Encrypted relay link. Works even when Wi-Fi blocks direct connections.';
      } else {
        description =
            '${primary!.remoteIp}:${primary!.remotePort} · direct on your network.';
      }
    } else if (firstPairedName != null) {
      description =
          'Trying USB first, then direct Wi-Fi, then the encrypted relay. Keep the other device’s app open.';
    } else {
      description =
          'Pair once. After that both devices reconnect on their own over USB, Wi-Fi, or relay.';
    }

    return AppCard(
      padding: null,
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -18,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(220, 220),
                painter: SignalArcsPainter(color: routeColor),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isWide ? 24 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusPill(live: hasLive, label: eyebrow),
                    const Spacer(),
                    Text(
                      'PORT ${snap?.boundPort ?? '—'}',
                      style: const TextStyle(
                        fontFamily: AppTheme.monoFamily,
                        fontSize: 10.5,
                        color: AppTheme.textMuted,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontSize: isWide ? 42 : 32,
                    height: 1.02,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
                if (sessions.length > 1) ...[
                  const SizedBox(height: 16),
                  PeerChoiceStrip(
                    label: 'Link',
                    sessions: sessions,
                    selectedId: primary?.deviceId ?? selectedId,
                    onSelected: onSelectPeer,
                  ),
                ],
                const SizedBox(height: 18),
                _MetricStrip(
                  metrics: [
                    (
                      'RTT',
                      formatMs(primary?.lastRttMs),
                      hasLive ? AppTheme.accent : null,
                    ),
                    (
                      'OP SYNC P50',
                      formatMs(snap?.opSyncLatency.p50Ms),
                      AppTheme.accentCyan,
                    ),
                    ('LAST SYNC', formatRelativeTime(snap?.lastSyncAt), null),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.radar_rounded,
                        size: 14, color: AppTheme.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Discovery · ${snap?.lastActiveRung ?? snap?.discoveryStatus ?? 'idle'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.monoFamily,
                          fontSize: 10.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                if (snap?.lastClipboardBanner != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentCyan.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.accentCyan.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.content_paste_rounded,
                          size: 15,
                          color: AppTheme.accentCyan,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            snap!.lastClipboardBanner!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!hasLive) ...[
                  const SizedBox(height: 18),
                  if (firstPairedName == null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onPair,
                        icon: const Icon(Icons.qr_code_scanner_rounded,
                            size: 19),
                        label: const Text('Pair a device'),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: onRescan,
                          icon: const Icon(Icons.radar_rounded, size: 18),
                          label: const Text('Rescan network'),
                        ),
                        OutlinedButton.icon(
                          onPressed: onPair,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Pair new'),
                        ),
                      ],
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

class _MetricStrip extends StatelessWidget {
  const _MetricStrip({required this.metrics});

  final List<(String, String, Color?)> metrics;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.bg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < metrics.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: AppTheme.border,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metrics[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metrics[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.monoFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: metrics[i].$3 ?? AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.isWide,
    required this.hasLive,
    required this.onSendFile,
    required this.onSendClipboard,
    required this.onPair,
    required this.onRescan,
  });

  final bool isWide;
  final bool hasLive;
  final VoidCallback onSendFile;
  final VoidCallback onSendClipboard;
  final VoidCallback onPair;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return SizedBox(
        height: 108,
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: _WideAction(
                icon: Icons.upload_file_rounded,
                title: 'Send file',
                subtitle: 'Bulk TLS · SHA-256',
                color: AppTheme.accent,
                primary: true,
                onTap: onSendFile,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: _WideAction(
                icon: Icons.content_copy_rounded,
                title: 'Send clipboard',
                subtitle: 'Ephemeral push',
                color: AppTheme.accentCyan,
                onTap: onSendClipboard,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: _WideAction(
                icon: Icons.qr_code_2_rounded,
                title: 'Pair device',
                subtitle: 'QR or 6-char code',
                color: AppTheme.warning,
                onTap: onPair,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: _WideAction(
                icon: Icons.radar_rounded,
                title: 'Rescan LAN',
                subtitle: 'Unicast + UDP burst',
                color: AppTheme.accentCyan,
                onTap: onRescan,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 122,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: _PrimaryAction(
                  icon: Icons.upload_file_rounded,
                  title: 'Send file',
                  subtitle: hasLive
                      ? 'Bulk TLS · SHA-256 verified'
                      : 'Pair a device first',
                  onTap: onSendFile,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    Expanded(
                      child: _CompactAction(
                        icon: Icons.content_copy_rounded,
                        color: AppTheme.accentCyan,
                        title: 'Send clipboard',
                        onTap: onSendClipboard,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: _CompactAction(
                        icon: Icons.radar_rounded,
                        color: AppTheme.warning,
                        title: 'Rescan LAN',
                        onTap: onRescan,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          onTap: onPair,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          radius: 18,
          child: Row(
            children: [
              const GlyphTile(
                icon: Icons.qr_code_2_rounded,
                color: AppTheme.accentCyan,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pair a new device',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'QR or 6-character code',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppTheme.textMuted),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.accent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.accentInk.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: AppTheme.accentInk, size: 21),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.north_east_rounded,
                    color: AppTheme.accentInk,
                    size: 20,
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.accentInk,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.bodyFamily,
                      fontSize: 11.5,
                      color: AppTheme.accentInk.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactAction extends StatelessWidget {
  const _CompactAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 12.5,
                        height: 1.15,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WideAction extends StatelessWidget {
  const _WideAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? AppTheme.accentInk : AppTheme.textPrimary;
    return Material(
      color: primary ? AppTheme.accent : AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: primary ? AppTheme.accent : AppTheme.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              GlyphTile(
                icon: icon,
                color: primary ? AppTheme.accentInk : color,
                size: 42,
                iconSize: 21,
                solid: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: fg,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: primary
                                ? AppTheme.accentInk.withValues(alpha: 0.7)
                                : AppTheme.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentTransfersCard extends StatelessWidget {
  const _RecentTransfersCard({
    required this.transfers,
    required this.onViewAll,
  });

  final List<FileTransfer> transfers;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent transfers',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                child: const Text('View all'),
              ),
            ],
          ),
          if (transfers.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 2, 6, 8),
              child: Text(
                'Nothing sent or received yet.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...transfers.map((t) {
              final completed = t.status == 'completed';
              final failed = t.status == 'failed' || t.status == 'rejected';
              return _RecentRow(
                icon: t.direction == 'send'
                    ? Icons.north_east_rounded
                    : Icons.south_west_rounded,
                color: completed
                    ? AppTheme.accent
                    : (failed ? AppTheme.danger : AppTheme.accentCyan),
                title: t.fileName,
                subtitle: '${formatBytes(t.totalBytes)} · ${t.status}',
                onTap: onViewAll,
              );
            }),
        ],
      ),
    );
  }
}

class _RecentNotesCard extends StatelessWidget {
  const _RecentNotesCard({required this.notes, required this.onOpen});

  final List<Note> notes;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent notes',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: onOpen,
                child: const Text('Open notes'),
              ),
            ],
          ),
          if (notes.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 2, 6, 8),
              child: Text(
                'No notes yet. Start one and it syncs in milliseconds.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...notes.map(
              (n) => _RecentRow(
                icon: n.conflictOfId != null
                    ? Icons.call_split_rounded
                    : Icons.notes_rounded,
                color: n.conflictOfId != null
                    ? AppTheme.warning
                    : AppTheme.textSecondary,
                title: n.title.isEmpty ? 'Untitled note' : n.title,
                subtitle: n.body.isEmpty ? 'Empty note' : n.body,
                onTap: onOpen,
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            GlyphTile(icon: icon, color: color, size: 36, iconSize: 18),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WifiNotice extends StatelessWidget {
  const _WifiNotice({required this.networkName, required this.onDetails});

  final String networkName;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppTheme.warning.withValues(alpha: 0.07),
      borderColor: AppTheme.warning.withValues(alpha: 0.36),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.wifi_tethering_error_rounded,
                color: AppTheme.warning, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wi-Fi “$networkName” is set to Public',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Windows Firewall may block auto-discovery. Switch this network to Private in Windows Settings, or pair with the QR code.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: onDetails,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(right: 12),
                  ),
                  child: const Text('Open connection health'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
