import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../platform/file_opener.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _relayCtrl = TextEditingController();
  bool _autoClipboard = true;
  bool _sensitiveFilter = true;
  bool _launchAtStartup = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadSettings();
    }
  }

  Future<void> _loadSettings() async {
    final engine = ref.read(syncEngineProvider);
    final repo = ref.read(repositoryProvider);
    final autoClip = await repo.getBoolSetting(
      'auto_send_clipboard',
      defaultValue: true,
    );
    final sensitive = await repo.getBoolSetting(
      'sensitive_clipboard_filter',
      defaultValue: true,
    );
    var autostart = false;
    if (Platform.isWindows) {
      autostart = await ref
              .read(windowsTrayProvider)
              ?.isLaunchAtStartupEnabled() ??
          false;
    }
    if (mounted) {
      setState(() {
        _nameCtrl.text = engine.deviceName;
        _relayCtrl.text = engine.relayUrl;
        _autoClipboard = autoClip;
        _sensitiveFilter = sensitive;
        _launchAtStartup = autostart;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _relayCtrl.dispose();
    super.dispose();
  }

  void _saveDeviceName() {
    ref.read(syncEngineProvider).setDeviceName(_nameCtrl.text);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Device name updated')));
  }

  void _saveRelay() {
    ref.read(syncEngineProvider).setRelayUrl(_relayCtrl.text);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Cloud relay URL saved')),
      );
  }

  Future<void> _changeDownloadFolder() async {
    final dir = await FilePicker.getDirectoryPath();
    if (dir != null) {
      await ref.read(syncEngineProvider).setDownloadDir(dir);
      ref.invalidate(downloadDirectoryProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(identityProvider);
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final peers = ref.watch(pairedPeersProvider).valueOrNull ?? const <Peer>[];
    final downloadDir = ref.watch(downloadDirectoryProvider).valueOrNull;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (isWide)
              const PageHeader(
                title: 'Settings',
                subtitle:
                    'This device, clipboard, storage, relay, and trusted peers.',
              ),
            _SettingsCard(
              icon: Icons.smartphone_rounded,
              color: AppTheme.accent,
              title: 'This device',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppMark(size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              snap?.deviceName ?? 'DeskTwin',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Listening on port ${snap?.boundPort ?? '—'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final field = TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Device name',
                          prefixIcon: Icon(Icons.badge_outlined, size: 20),
                        ),
                        onSubmitted: (_) => _saveDeviceName(),
                      );
                      final save = FilledButton(
                        onPressed: _saveDeviceName,
                        child: const Text('Save name'),
                      );
                      if (constraints.maxWidth < 520) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            field,
                            const SizedBox(height: 10),
                            save,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: field),
                          const SizedBox(width: 10),
                          save,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.bg.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.fingerprint_rounded,
                            size: 17, color: AppTheme.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'CERT ${formatShortFingerprint(identity.certFingerprintHex)}  ·  EPOCH ${identity.epochId}',
                            style: const TextStyle(
                              fontFamily: AppTheme.monoFamily,
                              fontSize: 10.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SettingsCard(
              icon: Icons.content_paste_rounded,
              color: AppTheme.accentCyan,
              title: 'Clipboard & privacy',
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.sync_alt_rounded,
                    title: 'Auto-sync clipboard',
                    subtitle:
                        'Pushes copied text from this computer to paired devices. Ephemeral — never stored in the database.',
                    value: _autoClipboard,
                    onChanged: (val) async {
                      setState(() => _autoClipboard = val);
                      await ref
                          .read(syncEngineProvider)
                          .setAutoSendClipboard(val);
                    },
                  ),
                  const Divider(height: 1),
                  _SwitchRow(
                    icon: Icons.shield_outlined,
                    title: 'Filter sensitive clipboard items',
                    subtitle:
                        'Skips OTP codes, private keys, and API tokens before anything leaves this device.',
                    value: _sensitiveFilter,
                    onChanged: (val) async {
                      setState(() => _sensitiveFilter = val);
                      await ref
                          .read(syncEngineProvider)
                          .setSensitiveClipboardFilter(val);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SettingsCard(
              icon: Icons.folder_open_rounded,
              color: AppTheme.warning,
              title: 'Storage & background',
              child: Column(
                children: [
                  _ActionRow(
                    icon: Icons.download_rounded,
                    color: AppTheme.warning,
                    title: 'Download folder',
                    subtitle: downloadDir ?? 'Default Downloads/BickySync',
                    mono: true,
                    actionLabel: 'Change',
                    onAction: _changeDownloadFolder,
                  ),
                  if (Platform.isWindows) ...[
                    const Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.power_settings_new_rounded,
                      title: 'Start automatically with Windows',
                      subtitle:
                          'Runs quietly in the system tray so your phone always connects instantly.',
                      value: _launchAtStartup,
                      onChanged: (val) async {
                        setState(() => _launchAtStartup = val);
                        await ref
                            .read(windowsTrayProvider)
                            ?.setLaunchAtStartup(val);
                      },
                    ),
                  ],
                  if (Platform.isAndroid) ...[
                    const Divider(height: 1),
                    _ActionRow(
                      icon: Icons.battery_saver_rounded,
                      color: AppTheme.accent,
                      title: 'Unrestricted background sync',
                      subtitle:
                          'Exempts DeskTwin from Android battery optimization so instant sync keeps working with the screen off.',
                      actionLabel: 'Configure',
                      onAction: () => ref
                          .read(androidServiceProvider)
                          ?.requestBatteryExemption(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SettingsCard(
              icon: Icons.cloud_done_rounded,
              color: AppTheme.accentCyan,
              title: 'Cloud relay fallback',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Used automatically over HTTPS/WSS port 443 when campus or hostel Wi-Fi blocks direct connections, or when you are away on mobile data. Traffic is AES-256-GCM end-to-end encrypted — the relay cannot read it.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          height: 1.45,
                        ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final field = TextField(
                        controller: _relayCtrl,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Relay Worker URL',
                          hintText: 'https://bickysync-relay.you.workers.dev',
                          prefixIcon: Icon(Icons.link_rounded, size: 20),
                        ),
                      );
                      final save = FilledButton.tonal(
                        onPressed: _saveRelay,
                        child: const Text('Save relay'),
                      );
                      if (constraints.maxWidth < 560) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            field,
                            const SizedBox(height: 10),
                            save,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: field),
                          const SizedBox(width: 10),
                          save,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SettingsCard(
              icon: Icons.devices_rounded,
              color: AppTheme.accent,
              title: 'Paired devices',
              trailing: peers.isEmpty
                  ? null
                  : Pill(
                      label: '${peers.length} TRUSTED',
                      color: AppTheme.accent,
                    ),
              child: peers.isEmpty
                  ? Row(
                      children: [
                        const Icon(Icons.link_off_rounded,
                            size: 18, color: AppTheme.textMuted),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'No paired devices yet. Pair from the Home or More tab.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < peers.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _PeerSettingsBlock(
                            peer: peers[i],
                            onUnpair: () => ref
                                .read(syncEngineProvider)
                                .unpairPeer(peers[i].deviceId),
                            onAutoAccept: (val) => ref
                                .read(repositoryProvider)
                                .updatePeerAutoAccept(peers[i].deviceId, val),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            _SettingsCard(
              icon: Icons.code_rounded,
              color: AppTheme.accent,
              title: 'Open Source & Author',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Built by ${SyncConstants.authorName} (${SyncConstants.authorHandle}) · MIT License',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enjoying DeskTwin? Star the repository on GitHub so more people can discover it!',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            FileOpener.openUrl(SyncConstants.githubRepoUrl),
                        icon: const Icon(Icons.star_rounded, size: 18),
                        label: const Text('Star on GitHub'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            FileOpener.openUrl(SyncConstants.githubRepoUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('th3-sh4dow/DeskTwin'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded,
                    size: 14, color: AppTheme.textMuted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Keys stay on your devices. DeskTwin has no account and no cloud storage.',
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
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlyphTile(icon: icon, color: color, size: 38, iconSize: 19),
              const SizedBox(width: 11),
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Icon(icon, color: AppTheme.textSecondary, size: 21),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    this.mono = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 12),
            child: Icon(icon, color: color, size: 21),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: mono ? 2 : 4,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: mono ? AppTheme.monoFamily : null,
                        fontSize: mono ? 11 : 12.5,
                      ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onAction,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PeerSettingsBlock extends StatelessWidget {
  const _PeerSettingsBlock({
    required this.peer,
    required this.onUnpair,
    required this.onAutoAccept,
  });

  final Peer peer;
  final VoidCallback onUnpair;
  final ValueChanged<bool> onAutoAccept;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlyphTile(
                icon: peer.deviceType == 'desktop'
                    ? Icons.computer_rounded
                    : Icons.smartphone_rounded,
                color: AppTheme.accentCyan,
                size: 42,
                iconSize: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(peer.name, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      'LAN: ${peer.lastKnownIp ?? '—'}\nTailscale: ${peer.tailscaleIp ?? '—'}',
                      style: const TextStyle(
                        fontFamily: AppTheme.monoFamily,
                        fontSize: 10.5,
                        height: 1.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: onUnpair,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.danger,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Unpair'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'Auto-accept files',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5),
            ),
            subtitle: Text(
              'Receive files from this device without asking.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            value: peer.autoAcceptFiles,
            onChanged: onAutoAccept,
          ),
        ],
      ),
    );
  }
}
