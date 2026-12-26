import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../platform/file_opener.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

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
    final transfersAsync = ref.watch(fileTransfersProvider);
    final speeds = ref.watch(transferSpeedsProvider).valueOrNull ?? const {};
    final pendingOffers =
        ref.watch(pendingFileOffersProvider).valueOrNull ?? const [];
    final downloadDir = ref.watch(downloadDirectoryProvider).valueOrNull;
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final sessions = snap?.sessions ?? const [];
    final selectedId = ref.watch(selectedPeerIdProvider);
    final selectedPeer = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );
    final hasLive = snap?.hasLivePeer ?? false;

    final transfers = transfersAsync.valueOrNull ?? const [];

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sessions.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'Send to: ',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary),
                  ),
                  ...sessions.map((s) {
                    final badge =
                        s.isUsb ? 'USB' : (s.isRelayed ? 'Relay' : 'LAN');
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: selectedPeer?.deviceId == s.deviceId,
                        onSelected: (_) => ref
                            .read(selectedPeerIdProvider.notifier)
                            .state = s.deviceId,
                        label: Text('${s.name} ($badge)',
                            style: const TextStyle(fontSize: 12)),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          // Drag & drop zone (works natively on Windows!)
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
            child: InkWell(
              onTap: () => _pickAndSend(selectedPeer?.deviceId),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding:
                    const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                decoration: BoxDecoration(
                  color: _dragging
                      ? AppTheme.accent.withValues(alpha: 0.14)
                      : AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _dragging ? AppTheme.accent : AppTheme.border,
                    width: _dragging ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      _dragging
                          ? Icons.file_download_done_rounded
                          : Icons.cloud_upload_outlined,
                      size: 38,
                      color: hasLive ? AppTheme.accent : AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      Platform.isWindows
                          ? 'Drop files here or click to send'
                          : 'Tap to pick files to send',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasLive
                          ? 'Streams over dedicated bulk TLS channel · 256–512 KB chunks · SHA-256 verified'
                          : 'Connect a paired device first — transfers start automatically with zero setup',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (downloadDir != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.folder_outlined,
                    size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Receiving to: $downloadDir',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openFolder(downloadDir),
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: const Text('Open folder'),
                ),
              ],
            ),
          ],

          // Pending incoming offers (shown only when auto-accept is OFF)
          if (pendingOffers.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...pendingOffers.map(
              (offer) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  color: const Color(0xFF13222E),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppTheme.accentCyan),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.downloading_rounded,
                        color: AppTheme.accentCyan),
                    title: Text(offer.fileName),
                    subtitle: Text(
                      '${offer.peerName} · ${formatBytes(offer.totalBytes)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => ref
                              .read(syncEngineProvider)
                              .fileTransfers
                              .rejectOffer(offer.transferId),
                          child: const Text('Decline'),
                        ),
                        FilledButton(
                          onPressed: () => ref
                              .read(syncEngineProvider)
                              .fileTransfers
                              .acceptOffer(offer.transferId),
                          child: const Text('Accept'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Transfer History',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              if (transfers.isNotEmpty)
                TextButton(
                  onPressed: () =>
                      ref.read(repositoryProvider).clearFinishedTransfers(),
                  child: const Text('Clear finished'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: transfers.isEmpty
                ? const Center(
                    child: Text(
                      'No transfers yet',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  )
                : ListView.separated(
                    itemCount: transfers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final t = transfers[index];
                      final speed = speeds[t.transferId];
                      final progress = t.totalBytes > 0
                          ? (t.transferredBytes / t.totalBytes).clamp(0.0, 1.0)
                          : (t.status == 'completed' ? 1.0 : 0.0);
                      final isActive = t.status == 'active' ||
                          t.status == 'offered' ||
                          t.status == 'verifying';

                      Color statusColor = AppTheme.textSecondary;
                      if (t.status == 'completed') {
                        statusColor = AppTheme.accent;
                      } else if (t.status == 'active') {
                        statusColor = AppTheme.accentCyan;
                      } else if (t.status == 'failed' ||
                          t.status == 'rejected') {
                        statusColor = AppTheme.danger;
                      }

                      final canOpen =
                          t.status == 'completed' && t.localPath.isNotEmpty;

                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: canOpen ? () => _openFile(t.localPath) : null,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      t.direction == 'send'
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      color: statusColor,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        t.fileName,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isActive)
                                      IconButton(
                                        icon: const Icon(Icons.close, size: 18),
                                        tooltip: 'Cancel',
                                        onPressed: () => ref
                                            .read(syncEngineProvider)
                                            .fileTransfers
                                            .cancelTransfer(t.transferId),
                                      )
                                    else if (canOpen) ...[
                                      TextButton.icon(
                                        onPressed: () => _openFile(t.localPath),
                                        icon: const Icon(
                                            Icons.open_in_new_rounded,
                                            size: 16),
                                        label: const Text('Open'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.accent,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                      if (Platform.isWindows)
                                        IconButton(
                                          icon: const Icon(Icons.folder_open,
                                              size: 18),
                                          tooltip: 'Show in Explorer',
                                          onPressed: () => _openFolder(
                                              t.localPath,
                                              reveal: true),
                                        ),
                                    ],
                                  ],
                                ),
                              if (isActive) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: t.status == 'offered'
                                        ? null
                                        : progress,
                                    backgroundColor: AppTheme.surfaceElevated,
                                    color: AppTheme.accentCyan,
                                    minHeight: 5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(
                                    '${formatBytes(t.transferredBytes)} / ${formatBytes(t.totalBytes)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  if (speed != null) ...[
                                    const SizedBox(width: 10),
                                    Text(
                                      '${formatSpeed(speed.bytesPerSec)}'
                                      '${speed.etaSeconds != null ? ' · ETA ${speed.etaSeconds}s' : ''}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.accentCyan,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 8),
                                  if (t.status == 'completed' &&
                                      t.sha256Hex != null)
                                    const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified_rounded,
                                            size: 13, color: AppTheme.accent),
                                        SizedBox(width: 4),
                                        Text(
                                          'SHA-256 verified',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.accent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Flexible(
                                      child: Text(
                                        t.errorMessage ?? t.status,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: statusColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
