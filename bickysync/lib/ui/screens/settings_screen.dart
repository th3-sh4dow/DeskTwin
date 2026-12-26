import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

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

  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(identityProvider);
    final peersAsync = ref.watch(pairedPeersProvider);
    final downloadDir = ref.watch(downloadDirectoryProvider).valueOrNull;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This Device',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Device Name'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        ref
                            .read(syncEngineProvider)
                            .setDeviceName(_nameCtrl.text);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Device name updated')),
                        );
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'TLS Cert ID: ${formatShortFingerprint(identity.certFingerprintHex)} · Epoch: ${identity.epochId}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Cloudflare Zero-Knowledge Blind Relay (for restricted hostel/campus Wi-Fi & 4G/5G)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.cloud_done_outlined, color: AppTheme.accentCyan),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cloudflare Blind Relay (Hostel / Remote Fallback)',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Used automatically over HTTPS/WSS port 443 when campus/hostel Wi-Fi blocks P2P or when outside on 4G/5G. All data is AES-256-GCM end-to-end encrypted — Cloudflare cannot read anything.',
                  style:
                      TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _relayCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Relay Worker URL',
                          hintText: 'https://bickysync-relay.<you>.workers.dev',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        ref
                            .read(syncEngineProvider)
                            .setRelayUrl(_relayCtrl.text);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Cloudflare relay URL saved')),
                        );
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Clipboard & Transfer Defaults
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Auto-sync clipboard (Windows)'),
                subtitle: const Text(
                  'Pushes copied text automatically to paired devices. Ephemeral — never stored in DB.',
                  style: TextStyle(fontSize: 12),
                ),
                value: _autoClipboard,
                onChanged: (val) async {
                  setState(() => _autoClipboard = val);
                  await ref
                      .read(syncEngineProvider)
                      .setAutoSendClipboard(val);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Filter sensitive clipboard items'),
                subtitle: const Text(
                  'Skips OTP codes, private keys, and API tokens.',
                  style: TextStyle(fontSize: 12),
                ),
                value: _sensitiveFilter,
                onChanged: (val) async {
                  setState(() => _sensitiveFilter = val);
                  await ref
                      .read(syncEngineProvider)
                      .setSensitiveClipboardFilter(val);
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Download folder'),
                subtitle: Text(
                  downloadDir ?? 'Default Downloads/BickySync',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final dir = await FilePicker.getDirectoryPath();
                    if (dir != null) {
                      await ref.read(syncEngineProvider).setDownloadDir(dir);
                      ref.invalidate(downloadDirectoryProvider);
                    }
                  },
                  child: const Text('Change'),
                ),
              ),
              if (Platform.isWindows) ...[
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Start automatically with Windows'),
                  subtitle: const Text(
                    'Runs silently in the system tray so your phone always connects instantly.',
                    style: TextStyle(fontSize: 12),
                  ),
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
                ListTile(
                  title: const Text('Allow unrestricted background sync'),
                  subtitle: const Text(
                    'Exempts BickySync from Doze so instant sync keeps working with screen off.',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => ref
                        .read(androidServiceProvider)
                        ?.requestBatteryExemption(),
                    child: const Text('Configure'),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Paired Peers Management
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paired Devices',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                peersAsync.when(
                  data: (peers) {
                    if (peers.isEmpty) {
                      return const Text(
                        'No paired devices yet.',
                        style: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12.5),
                      );
                    }
                    return Column(
                      children: peers
                          .map(
                            (p) => Column(
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    p.deviceType == 'desktop'
                                        ? Icons.computer_rounded
                                        : Icons.smartphone_rounded,
                                    color: AppTheme.accent,
                                  ),
                                  title: Text(p.name),
                                  subtitle: Text(
                                    'LAN: ${p.lastKnownIp ?? "—"} · Tailscale: ${p.tailscaleIp ?? "—"}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => ref
                                        .read(syncEngineProvider)
                                        .unpairPeer(p.deviceId),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.danger,
                                    ),
                                    child: const Text('Unpair'),
                                  ),
                                ),
                                SwitchListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Auto-accept files from this device',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                  value: p.autoAcceptFiles,
                                  onChanged: (val) => ref
                                      .read(repositoryProvider)
                                      .updatePeerAutoAccept(p.deviceId, val),
                                ),
                                const Divider(),
                              ],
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
      ],
    );
  }
}
