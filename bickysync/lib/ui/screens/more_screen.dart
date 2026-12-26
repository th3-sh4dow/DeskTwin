import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../platform/file_opener.dart';
import '../../providers/app_providers.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

/// Compact-layout hub for secondary destinations: Pair, Health and Settings.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key, required this.onOpen});

  final ValueChanged<AppDestination> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final peers = ref.watch(pairedPeersProvider).valueOrNull ?? const [];
    final hasLive = snap?.hasLivePeer ?? false;
    final pending = snap?.pendingPairings.length ?? 0;

    return ListView(
      padding: appPagePadding(context, top: 8),
      children: [
        AppCard(
          color: AppTheme.surface,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const AppMark(size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THIS DEVICE',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 9.5,
                            color: AppTheme.textMuted,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      snap?.deviceName ?? 'DeskTwin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${peers.length} paired ${peers.length == 1 ? 'device' : 'devices'}'
                      ' · port ${snap?.boundPort ?? '—'}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontFamily: AppTheme.monoFamily,
                            fontSize: 11.5,
                          ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                live: hasLive,
                compact: true,
                label: hasLive ? 'Live' : 'Waiting',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionHeader(
          title: 'Setup & tools',
          padding: EdgeInsets.only(bottom: 10),
        ),
        AppListAction(
          icon: Icons.qr_code_scanner_rounded,
          iconColor: AppTheme.accent,
          title: 'Pair a device',
          subtitle: pending > 0
              ? '$pending pairing ${pending == 1 ? 'request needs' : 'requests need'} your approval'
              : 'Scan a QR code, enter a 6-character code, or pick a nearby PC',
          onTap: () => onOpen(AppDestination.pair),
        ),
        const SizedBox(height: 10),
        AppListAction(
          icon: Icons.monitor_heart_rounded,
          iconColor: AppTheme.accentCyan,
          title: 'Connection health',
          subtitle: hasLive
              ? 'Latency, background sync, network and security checks'
              : 'Diagnose discovery, Wi-Fi, firewall and background limits',
          onTap: () => onOpen(AppDestination.diagnostics),
        ),
        const SizedBox(height: 10),
        AppListAction(
          icon: Icons.tune_rounded,
          iconColor: AppTheme.warning,
          title: 'Settings',
          subtitle: 'Device name, clipboard, storage, relay and paired devices',
          onTap: () => onOpen(AppDestination.settings),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const GlyphTile(
                    icon: Icons.star_rounded,
                    color: AppTheme.warning,
                    size: 38,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Built by ${SyncConstants.authorName} (${SyncConstants.authorHandle})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Open source (MIT) · Star the repo on GitHub!',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () =>
                      FileOpener.openUrl(SyncConstants.githubRepoUrl),
                  icon: const Icon(Icons.star_rounded, size: 18),
                  label: const Text('Star DeskTwin on GitHub'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 14, color: AppTheme.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Local-first. No account, no cloud storage. Pinned end-to-end encryption.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
