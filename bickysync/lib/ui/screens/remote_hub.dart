import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/remote_session_manager.dart';
import '../../engine/sync_engine.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

/// Remote-control hub shown before a live screen session starts.
class RemoteHub extends ConsumerWidget {
  const RemoteHub({
    super.key,
    required this.isAndroid,
    required this.isWide,
    required this.hasLive,
    required this.sessions,
    required this.primary,
    required this.remoteState,
    required this.accessibilityEnabled,
    required this.scrcpyPopoutMode,
    required this.scrcpyAlwaysOnTop,
    required this.allowRemoteControl,
    required this.onStartPc,
    required this.onStartPhone,
    required this.onTrackpad,
    required this.onOpenAccessibility,
    required this.onRefreshAccessibility,
    required this.onStopAll,
    required this.onSelectPeer,
    required this.onConnectUsb,
    required this.onPopoutChanged,
    required this.onAlwaysOnTopChanged,
    required this.onAllowRemoteControlChanged,
  });

  final bool isAndroid;
  final bool isWide;
  final bool hasLive;
  final List<PeerSessionState> sessions;
  final PeerSessionState? primary;
  final RemoteState? remoteState;
  final bool? accessibilityEnabled;
  final bool scrcpyPopoutMode;
  final bool scrcpyAlwaysOnTop;
  final bool allowRemoteControl;
  final VoidCallback onStartPc;
  final VoidCallback onStartPhone;
  final VoidCallback onTrackpad;
  final VoidCallback onOpenAccessibility;
  final VoidCallback onRefreshAccessibility;
  final VoidCallback onStopAll;
  final ValueChanged<String> onSelectPeer;
  final VoidCallback onConnectUsb;
  final ValueChanged<bool> onPopoutChanged;
  final ValueChanged<bool> onAlwaysOnTopChanged;
  final ValueChanged<bool> onAllowRemoteControlChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sharing = remoteState?.isSharing == true;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (isWide)
              const PageHeader(
                title: 'Remote',
                subtitle:
                    'See and control your other screen over USB, direct Wi-Fi, or relay.',
              ),
            if (sharing) ...[
              AppCard(
                color: AppTheme.accent.withValues(alpha: 0.07),
                borderColor: AppTheme.accent.withValues(alpha: 0.45),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const GlyphTile(
                      icon: Icons.screen_share_rounded,
                      color: AppTheme.accent,
                      size: 42,
                      iconSize: 21,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sharing this screen',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            remoteState?.statusText ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: onStopAll,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text('Stop'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (sessions.length > 1) ...[
              PeerChoiceStrip(
                label: 'Target',
                sessions: sessions,
                selectedId: primary?.deviceId,
                onSelected: onSelectPeer,
              ),
              const SizedBox(height: 12),
            ],
            if (isAndroid)
              _PcRemoteHero(
                hasLive: hasLive,
                hasPaired: primary != null,
                onStartPc: onStartPc,
                onTrackpad: onTrackpad,
              )
            else ...[
              _UsbCard(
                isUsbLive: primary?.isUsb == true,
                onConnectUsb: onConnectUsb,
              ),
              const SizedBox(height: 14),
              _PhoneRemoteHero(
                hasLive: hasLive,
                scrcpyPopoutMode: scrcpyPopoutMode,
                scrcpyAlwaysOnTop: scrcpyAlwaysOnTop,
                onStartPhone: onStartPhone,
                onPopoutChanged: onPopoutChanged,
                onAlwaysOnTopChanged: onAlwaysOnTopChanged,
              ),
            ],
            if (isAndroid) ...[
              const SizedBox(height: 14),
              _AccessibilityCard(
                enabled: accessibilityEnabled,
                onOpen: onOpenAccessibility,
                onRefresh: onRefreshAccessibility,
              ),
            ] else ...[
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  secondary: const GlyphTile(
                    icon: Icons.security_rounded,
                    color: AppTheme.accent,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: const Text('Allow paired phone to control this PC'),
                  subtitle: const Text(
                    'Lets your trusted phone view this desktop and send mouse or keyboard input.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  value: allowRemoteControl,
                  onChanged: onAllowRemoteControlChanged,
                ),
              ),
            ],
            if (remoteState != null &&
                remoteState!.statusText != 'Ready' &&
                remoteState!.statusText.isNotEmpty &&
                remoteState!.isViewing == false) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 15, color: AppTheme.textMuted),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Status · ${remoteState!.statusText}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PcRemoteHero extends StatelessWidget {
  const _PcRemoteHero({
    required this.hasLive,
    required this.hasPaired,
    required this.onStartPc,
    required this.onTrackpad,
  });

  final bool hasLive;
  final bool hasPaired;
  final VoidCallback onStartPc;
  final VoidCallback onTrackpad;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: null,
      child: Stack(
        children: [
          const Positioned(
            right: -18,
            top: -24,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(200, 200),
                painter: SignalArcsPainter(color: AppTheme.accent),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const GlyphTile(
                      icon: Icons.desktop_windows_rounded,
                      color: AppTheme.accent,
                      size: 46,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PHONE → PC',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: 9.5,
                                  color: AppTheme.accent,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Your PC, on your phone.',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontSize: 25, height: 1.08),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'See your Windows screen live and control the mouse, scroll, keyboard, and shortcuts. Works on the same Wi-Fi and remotely through the encrypted relay.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textSecondary,
                        height: 1.45,
                      ),
                ),
                const SizedBox(height: 14),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Feature(icon: Icons.touch_app_rounded, label: 'Touch & gestures'),
                    _Feature(icon: Icons.keyboard_rounded, label: 'Keyboard & shortcuts'),
                    _Feature(icon: Icons.cloud_queue_rounded, label: 'Works over relay'),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: hasLive ? onStartPc : null,
                    icon: const Icon(Icons.cast_connected_rounded, size: 20),
                    label: const Text('Open PC screen'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: hasLive ? onTrackpad : null,
                    icon: const Icon(Icons.touch_app_rounded, size: 19),
                    label: const Text('Trackpad only · no video'),
                  ),
                ),
                if (!hasLive) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.link_off_rounded,
                          size: 16, color: AppTheme.warning),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          hasPaired
                              ? 'Waiting for your PC to reconnect. Keep DeskTwin open there.'
                              : 'Pair a PC first from Home or More.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppTheme.textSecondary,
                              ),
                        ),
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

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _AccessibilityCard extends StatelessWidget {
  const _AccessibilityCard({
    required this.enabled,
    required this.onOpen,
    required this.onRefresh,
  });

  final bool? enabled;
  final VoidCallback onOpen;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final isOn = enabled == true;
    final color = isOn ? AppTheme.accent : AppTheme.warning;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlyphTile(
            icon: isOn
                ? Icons.verified_user_rounded
                : Icons.accessibility_new_rounded,
            color: color,
            size: 42,
            iconSize: 21,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Let your PC control this phone',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  isOn
                      ? 'Touch control is ready. Start sharing this phone from your PC when you want it controlled.'
                      : (enabled == null
                          ? 'Checking Android accessibility settings…'
                          : 'Turn on DeskTwin in Android Accessibility settings once so your PC can tap, swipe, and press Back, Home, or Recents on this screen.'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        height: 1.45,
                      ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.tonal(
                      onPressed: onOpen,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: Text(
                        isOn ? 'Accessibility settings' : 'Enable touch control',
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Recheck accessibility',
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh_rounded, size: 21),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UsbCard extends ConsumerWidget {
  const _UsbCard({required this.isUsbLive, required this.onConnectUsb});

  final bool isUsbLive;
  final VoidCallback onConnectUsb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usb = ref.watch(usbTunnelStatusProvider).valueOrNull;
    final attached = usb?.deviceAttached == true;
    final color = isUsbLive
        ? AppTheme.accent
        : (attached ? AppTheme.accentCyan : AppTheme.textSecondary);

    return AppCard(
      color: isUsbLive
          ? AppTheme.accent.withValues(alpha: 0.07)
          : AppTheme.surface,
      borderColor: isUsbLive
          ? AppTheme.accent.withValues(alpha: 0.45)
          : AppTheme.border,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = Row(
            children: [
              GlyphTile(
                icon: Icons.usb_rounded,
                color: color,
                size: 42,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isUsbLive
                          ? 'USB turbo is active'
                          : (attached
                              ? 'USB cable detected · ${usb?.deviceModel ?? 'Phone'}'
                              : 'Wired USB turbo'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isUsbLive
                          ? 'Files and screen traffic are running straight over the cable. Zero Wi-Fi used.'
                          : 'Plug in your phone with USB debugging for sub-millisecond input, faster files, and smoother remote control.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            height: 1.4,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          );
          if (isUsbLive) return info;
          final button = FilledButton.tonal(
            onPressed: onConnectUsb,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: const Text('Connect USB'),
          );
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 12),
                button,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              button,
            ],
          );
        },
      ),
    );
  }
}

class _PhoneRemoteHero extends StatelessWidget {
  const _PhoneRemoteHero({
    required this.hasLive,
    required this.scrcpyPopoutMode,
    required this.scrcpyAlwaysOnTop,
    required this.onStartPhone,
    required this.onPopoutChanged,
    required this.onAlwaysOnTopChanged,
  });

  final bool hasLive;
  final bool scrcpyPopoutMode;
  final bool scrcpyAlwaysOnTop;
  final VoidCallback onStartPhone;
  final ValueChanged<bool> onPopoutChanged;
  final ValueChanged<bool> onAlwaysOnTopChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: null,
      child: Stack(
        children: [
          const Positioned(
            right: -18,
            top: -24,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(200, 200),
                painter: SignalArcsPainter(color: AppTheme.accentCyan),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const GlyphTile(
                      icon: Icons.phone_android_rounded,
                      color: AppTheme.accentCyan,
                      size: 46,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PC → PHONE',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: 9.5,
                                  color: AppTheme.accentCyan,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Mirror & control your phone.',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontSize: 25, height: 1.08),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Stream your Android screen live over encrypted LAN or relay. Tap and drag on the phone screen from Windows; Android asks for screen sharing and accessibility permission first.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textSecondary,
                        height: 1.45,
                      ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: hasLive ? onStartPhone : null,
                    icon: const Icon(Icons.phonelink_rounded, size: 20),
                    label: const Text('View phone screen'),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.picture_in_picture_alt_rounded,
                      color: AppTheme.textSecondary, size: 21),
                  title: const Text(
                    'Floating phone window',
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Opens a separate phone-shaped window locked to the exact screen ratio.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  value: scrcpyPopoutMode,
                  onChanged: onPopoutChanged,
                ),
                if (scrcpyPopoutMode)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.push_pin_outlined,
                        color: AppTheme.textSecondary, size: 21),
                    title: const Text(
                      'Keep window always on top',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: const Text(
                      'Stays above other Windows apps while mirrored.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    value: scrcpyAlwaysOnTop,
                    onChanged: onAlwaysOnTopChanged,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
