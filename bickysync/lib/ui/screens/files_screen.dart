import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../engine/file_transfer_manager.dart';
import '../../engine/sync_engine.dart';
import '../../platform/file_opener.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';
import 'pair_screen.dart';

class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({super.key});

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends ConsumerState<FilesScreen> {
  bool _dragging = false;

  Future<void> _pickAndSend(String? targetPeerId) async {
    final result = await FilePicker.pickFiles(allowMultiple: true);
    if (result == null) return;
    final paths = result.paths.whereType<String>().toList();
    if (paths.isNotEmpty) {
      await ref.read(syncEngineProvider).sendFilesToPrimaryPeer(
            paths,
            peerDeviceId: targetPeerId,
          );
    }
  }

  void _openPair() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Pair a device'),
          ),
          body: const PairScreen(),
        ),
      ),
    );
  }

  Future<void> _openFile(String path) async {
    final err = await FileOpener.openFile(path);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _openFolder(String path, {bool reveal = false}) async {
    final err = await FileOpener.openFolder(path, revealFile: reveal);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final transfers = ref.watch(fileTransfersProvider).valueOrNull ?? const <FileTransfer>[];
    final speeds = ref.watch(transferSpeedsProvider).valueOrNull ?? const {};
    final pendingOffers =
        ref.watch(pendingFileOffersProvider).valueOrNull ?? const <IncomingOfferPrompt>[];
    final downloadDir = ref.watch(downloadDirectoryProvider).valueOrNull;
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final sessions = snap?.sessions ?? const <PeerSessionState>[];
    final selectedId = ref.watch(selectedPeerIdProvider);
    final selectedPeer = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );
    final hasLive = snap?.hasLivePeer ?? false;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (isWide)
              PageHeader(
                title: 'Files',
                subtitle: 'Send, receive, and verify every transfer.',
                trailing: StatusPill(
                  live: hasLive,
                  label: hasLive ? 'Ready to send' : 'No device connected',
                ),
              ),
            if (sessions.length > 1) ...[
              PeerChoiceStrip(
                sessions: sessions,
                selectedId: selectedPeer?.deviceId,
                onSelected: (id) =>
                    ref.read(selectedPeerIdProvider.notifier).state = id,
              ),
              const SizedBox(height: 12),
            ],
            DropTarget(
              onDragEntered: (_) => setState(() => _dragging = true),
              onDragExited: (_) => setState(() => _dragging = false),
              onDragDone: (detail) async {
                setState(() => _dragging = false);
                final paths = detail.files.map((f) => f.path).toList();
                if (paths.isNotEmpty) {
                  await ref.read(syncEngineProvider).sendFilesToPrimaryPeer(
                        paths,
                        peerDeviceId: selectedPeer?.deviceId,
                      );
                }
              },
              child: _SendPanel(
                dragging: _dragging,
                hasLive: hasLive,
                peerName: selectedPeer?.name,
                onPick: hasLive
                    ? () => _pickAndSend(selectedPeer?.deviceId)
                    : null,
                onPair: _openPair,
              ),
            ),
            if (downloadDir != null) ...[
              const SizedBox(height: 12),
              _DestinationRow(
                path: downloadDir,
                onOpen: () => _openFolder(downloadDir),
              ),
            ],
            if (pendingOffers.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Incoming offers',
                subtitle: 'Auto-accept is off for this device',
              ),
              ...pendingOffers.map(
                (offer) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OfferCard(
                    offer: offer,
                    onAccept: () => ref
                        .read(syncEngineProvider)
                        .fileTransfers
                        .acceptOffer(offer.transferId),
                    onDecline: () => ref
                        .read(syncEngineProvider)
                        .fileTransfers
                        .rejectOffer(offer.transferId),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SectionHeader(
              title: 'History',
              subtitle: transfers.isEmpty
                  ? null
                  : '${transfers.length} ${transfers.length == 1 ? 'transfer' : 'transfers'} · newest first',
              actionLabel: transfers.isNotEmpty ? 'Clear finished' : null,
              onAction: transfers.isNotEmpty
                  ? () => ref.read(repositoryProvider).clearFinishedTransfers()
                  : null,
            ),
            if (transfers.isEmpty)
              EmptyState(
                icon: Icons.folder_copy_outlined,
                title: 'No transfers yet',
                message: hasLive
                    ? 'Choose a file above and it will move over the dedicated bulk channel, then verify end to end.'
                    : 'Pair a device first. Files you send or receive will appear here with their SHA-256 result.',
                actionLabel: hasLive ? null : 'Pair a device',
                onAction: hasLive ? null : _openPair,
              )
            else
              ...transfers.map((t) {
                final speed = speeds[t.transferId];
                final progress = t.totalBytes > 0
                    ? (t.transferredBytes / t.totalBytes).clamp(0.0, 1.0)
                    : (t.status == 'completed' ? 1.0 : 0.0);
                final isActive = t.status == 'active' ||
                    t.status == 'offered' ||
                    t.status == 'verifying';
                final canOpen =
                    t.status == 'completed' && t.localPath.isNotEmpty;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _TransferCard(
                    transfer: t,
                    speed: speed,
                    progress: progress,
                    isActive: isActive,
                    canOpen: canOpen,
                    onOpen: () => _openFile(t.localPath),
                    onReveal: () =>
                        _openFolder(t.localPath, reveal: true),
                    onCancel: () => ref
                        .read(syncEngineProvider)
                        .fileTransfers
                        .cancelTransfer(t.transferId),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SendPanel extends StatelessWidget {
  const _SendPanel({
    required this.dragging,
    required this.hasLive,
    required this.peerName,
    required this.onPick,
    required this.onPair,
  });

  final bool dragging;
  final bool hasLive;
  final String? peerName;
  final VoidCallback? onPick;
  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) {
    final isWindows = Platform.isWindows;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: dragging
            ? AppTheme.accent.withValues(alpha: 0.12)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: dragging ? AppTheme.accent : AppTheme.border,
          width: dragging ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -26,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(170, 170),
                painter: SignalArcsPainter(
                  color: hasLive ? AppTheme.accent : AppTheme.textMuted,
                ),
              ),
            ),
          ),
          InkWell(
            onTap: hasLive ? onPick : onPair,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SEND TO',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 9.5,
                                    color: AppTheme.textMuted,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hasLive
                                  ? (peerName ?? 'Connected device')
                                  : 'No device connected',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Pill(
                        label: hasLive ? 'BULK TLS' : 'OFFLINE',
                        color: hasLive
                            ? AppTheme.accentCyan
                            : AppTheme.warning,
                        icon: hasLive
                            ? Icons.lock_outline_rounded
                            : Icons.link_off_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: Column(
                      children: [
                        GlyphTile(
                          icon: dragging
                              ? Icons.file_download_done_rounded
                              : Icons.upload_file_rounded,
                          color: hasLive
                              ? AppTheme.accent
                              : AppTheme.textSecondary,
                          size: 56,
                          iconSize: 28,
                          solid: dragging,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          dragging
                              ? 'Release to send'
                              : (isWindows
                                  ? 'Drop files here'
                                  : 'Choose files to send'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: Text(
                            hasLive
                                ? 'Original quality, sent over a dedicated bulk channel. Every file is checked with SHA-256 when it arrives.'
                                : 'Pair your PC once to start moving files. No cables, accounts, or cloud storage.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(height: 1.45),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (hasLive && onPick != null)
                          FilledButton.icon(
                            onPressed: onPick,
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: Text(
                              isWindows ? 'Browse files' : 'Choose files',
                            ),
                          )
                        else if (!hasLive)
                          FilledButton.icon(
                            onPressed: onPair,
                            icon: const Icon(Icons.qr_code_scanner_rounded,
                                size: 19),
                            label: const Text('Pair a device'),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          'Encrypted in transit · SHA-256 verified · progress and speed shown live',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppTheme.textMuted,
                                    fontSize: 11.5,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DestinationRow extends StatelessWidget {
  const _DestinationRow({required this.path, required this.onOpen});

  final String path;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.folder_open_rounded,
              size: 20, color: AppTheme.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SAVING RECEIVED FILES TO',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        color: AppTheme.textMuted,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.monoFamily,
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onOpen,
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.onAccept,
    required this.onDecline,
  });

  final IncomingOfferPrompt offer;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: const Color(0xFF12201F),
      borderColor: AppTheme.accentCyan.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.downloading_rounded,
                color: AppTheme.accentCyan,
                size: 42,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${offer.peerName} · ${formatBytes(offer.totalBytes)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDecline,
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.tonalIcon(
                  onPressed: onAccept,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Accept file'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  const _TransferCard({
    required this.transfer,
    required this.speed,
    required this.progress,
    required this.isActive,
    required this.canOpen,
    required this.onOpen,
    required this.onReveal,
    required this.onCancel,
  });

  final FileTransfer transfer;
  final ActiveTransferSpeed? speed;
  final double progress;
  final bool isActive;
  final bool canOpen;
  final VoidCallback onOpen;
  final VoidCallback onReveal;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    final failed = t.status == 'failed' ||
        t.status == 'rejected' ||
        t.status == 'cancelled';
    final completed = t.status == 'completed';
    final statusColor = completed
        ? AppTheme.accent
        : (failed
            ? AppTheme.danger
            : (t.status == 'active'
                ? AppTheme.accentCyan
                : AppTheme.textSecondary));
    final direction = t.direction == 'send' ? 'Sent' : 'Received';

    return AppCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      onTap: canOpen ? onOpen : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlyphTile(
                icon: _fileIcon(t.fileName),
                color: statusColor,
                size: 42,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$direction · ${t.peerName} · ${formatBytes(t.totalBytes)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (isActive)
                IconButton(
                  tooltip: 'Cancel transfer',
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded, size: 20),
                )
              else if (canOpen)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: onOpen,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('Open'),
                    ),
                    if (Platform.isWindows)
                      IconButton(
                        tooltip: 'Show in File Explorer',
                        onPressed: onReveal,
                        icon: const Icon(Icons.folder_open_rounded, size: 20),
                      ),
                  ],
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Pill(
                    label: t.status.toUpperCase(),
                    color: statusColor,
                  ),
                ),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: t.status == 'offered' ? null : progress,
                backgroundColor: AppTheme.surfaceHighest,
                color: AppTheme.accentCyan,
                minHeight: 5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatBytes(t.transferredBytes)} / ${formatBytes(t.totalBytes)} · ${(progress * 100).round()}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.monoFamily,
                      fontSize: 10.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (speed != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${formatSpeed(speed!.bytesPerSec)}${speed!.etaSeconds != null ? ' · ${speed!.etaSeconds}s left' : ''}',
                    style: const TextStyle(
                      fontFamily: AppTheme.monoFamily,
                      fontSize: 10.5,
                      color: AppTheme.accentCyan,
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  Text(
                    t.status == 'offered'
                        ? 'Waiting for acceptance'
                        : (t.status == 'verifying'
                            ? 'Verifying SHA-256…'
                            : t.status),
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFamily,
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ] else if (completed) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (t.sha256Hex != null) ...[
                  const Icon(Icons.verified_rounded,
                      size: 14, color: AppTheme.accent),
                  const SizedBox(width: 5),
                  Text(
                    'SHA-256 verified',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                  ),
                ] else
                  Text(
                    'Completed',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                const Spacer(),
                Text(
                  formatRelativeTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      t.completedAtMs ?? t.createdAtMs,
                    ),
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                      ),
                ),
              ],
            ),
          ] else if (failed) ...[
            const SizedBox(height: 8),
            Text(
              t.errorMessage?.isNotEmpty == true
                  ? t.errorMessage!
                  : 'Transfer ${t.status}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.danger,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

IconData _fileIcon(String name) {
  final lower = name.toLowerCase();
  final dot = lower.lastIndexOf('.');
  final ext = dot == -1 ? '' : lower.substring(dot + 1);
  switch (ext) {
    case 'jpg':
    case 'jpeg':
    case 'png':
    case 'gif':
    case 'webp':
    case 'heic':
    case 'svg':
      return Icons.image_outlined;
    case 'mp4':
    case 'mkv':
    case 'mov':
    case 'webm':
    case 'avi':
      return Icons.movie_outlined;
    case 'mp3':
    case 'wav':
    case 'flac':
    case 'm4a':
    case 'ogg':
      return Icons.audio_file_outlined;
    case 'zip':
    case 'rar':
    case '7z':
    case 'tar':
    case 'gz':
      return Icons.folder_zip_outlined;
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'apk':
      return Icons.android_rounded;
    case 'doc':
    case 'docx':
    case 'txt':
    case 'md':
      return Icons.description_outlined;
    case 'xls':
    case 'xlsx':
    case 'csv':
      return Icons.table_chart_outlined;
    default:
      return Icons.insert_drive_file_outlined;
  }
}
