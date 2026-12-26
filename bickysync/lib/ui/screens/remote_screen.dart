import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../theme.dart';

class RemoteScreen extends ConsumerStatefulWidget {
  const RemoteScreen({super.key});

  @override
  ConsumerState<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends ConsumerState<RemoteScreen> {
  bool? _accessibilityEnabled;
  bool _trackpadMode = false;
  Offset? _dragStartNorm;
  Offset? _lastDragNorm;
  final TextEditingController _textCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkAccessibility();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkAccessibility() async {
    if (!Platform.isAndroid) return;
    final ok = await ref
        .read(syncEngineProvider)
        .remote
        .isAndroidAccessibilityEnabled();
    if (mounted) setState(() => _accessibilityEnabled = ok);
  }

  Future<void> _startScreenViewer(String target) async {
    final snap = ref.read(engineSnapshotProvider).valueOrNull;
    final peer = snap?.primarySession;
    if (peer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connect a paired device first')),
      );
      return;
    }
    setState(() => _trackpadMode = false);
    await ref.read(syncEngineProvider).remote.startViewing(
          peerDeviceId: peer.deviceId,
          target: target,
        );
  }

  void _sendKeyboardText() {
    final text = _textCtrl.text;
    if (text.isEmpty) return;
    ref.read(syncEngineProvider).remote.sendInput(<String, dynamic>{
      'action': 'text',
      'text': text,
    });
    _textCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final remoteState = ref.watch(remoteStateProvider).valueOrNull;
    final engine = ref.watch(syncEngineProvider);
    final hasLive = snap?.hasLivePeer ?? false;
    final primary = snap?.primarySession;

    // Active full-canvas live viewer (works for BOTH PC screen & Phone screen!)
    if (remoteState != null && remoteState.isViewing) {
      final isPc = remoteState.target == 'pc';
      return Column(
        children: [
          // Top compact status bar
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isPc ? 'PC Remote' : 'Phone Mirror',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(width: 8),
                Text(
                  '${remoteState.fps.toStringAsFixed(1)} FPS'
                  '${remoteState.latestFrame != null ? " · ${remoteState.latestFrame!.width}×${remoteState.latestFrame!.height}" : ""}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const Spacer(),
                PopupMenuButton<int>(
                  tooltip: 'Stream quality',
                  initialValue: engine.remote.qualityPreset,
                  icon: const Icon(Icons.tune_rounded, size: 20),
                  onSelected: (q) async {
                    engine.remote.qualityPreset = q;
                    await _startScreenViewer(remoteState.target);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0, child: Text('Fast (720p)')),
                    PopupMenuItem(value: 1, child: Text('Balanced (HD)')),
                    PopupMenuItem(value: 2, child: Text('Sharp (Full HD)')),
                  ],
                ),
                FilledButton.tonalIcon(
                  onPressed: () => engine.remote.stopAll(),
                  icon: const Icon(Icons.stop_rounded, size: 16),
                  label: const Text('Stop'),
                  style: FilledButton.styleFrom(
                    foregroundColor: AppTheme.danger,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ],
            ),
          ),

          // Live interactive screen canvas
          Expanded(
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: remoteState.latestFrame == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          Text(
                            remoteState.statusText,
                            style: const TextStyle(
                                color: AppTheme.textSecondary, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  : InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      panEnabled: false,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: remoteState.latestFrame!.width /
                              remoteState.latestFrame!.height
                                  .clamp(1, 10000),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              Offset toNorm(Offset local) => Offset(
                                    (local.dx / box.maxWidth).clamp(0.0, 1.0),
                                    (local.dy / box.maxHeight).clamp(0.0, 1.0),
                                  );
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapUp: (d) {
                                  final n = toNorm(d.localPosition);
                                  engine.remote.sendInput(<String, dynamic>{
                                    'action': 'tap',
                                    'x': n.dx,
                                    'y': n.dy,
                                  });
                                },
                                onDoubleTapDown: (d) {
                                  if (!isPc) return;
                                  final n = toNorm(d.localPosition);
                                  engine.remote.sendInput(<String, dynamic>{
                                    'action': 'double_tap',
                                    'x': n.dx,
                                    'y': n.dy,
                                  });
                                },
                                onLongPressStart: (d) {
                                  if (!isPc) return;
                                  final n = toNorm(d.localPosition);
                                  engine.remote.sendInput(<String, dynamic>{
                                    'action': 'right_click',
                                    'x': n.dx,
                                    'y': n.dy,
                                  });
                                },
                                onPanStart: (d) {
                                  final n = toNorm(d.localPosition);
                                  _dragStartNorm = n;
                                  _lastDragNorm = n;
                                },
                                onPanUpdate: (d) {
                                  final n = toNorm(d.localPosition);
                                  _lastDragNorm = n;
                                  if (isPc) {
                                    engine.remote.sendInput(<String, dynamic>{
                                      'action': 'move',
                                      'x': n.dx,
                                      'y': n.dy,
                                    });
                                  }
                                },
                                onPanEnd: (_) {
                                  if (!isPc &&
                                      _dragStartNorm != null &&
                                      _lastDragNorm != null) {
                                    engine.remote.sendInput(<String, dynamic>{
                                      'action': 'swipe',
                                      'x': _dragStartNorm!.dx,
                                      'y': _dragStartNorm!.dy,
                                      'x2': _lastDragNorm!.dx,
                                      'y2': _lastDragNorm!.dy,
                                    });
                                  }
                                  _dragStartNorm = null;
                                  _lastDragNorm = null;
                                },
                                child: Image.memory(
                                  remoteState.latestFrame!.bytes,
                                  gaplessPlayback: true,
                                  fit: BoxFit.fill,
                                  filterQuality: FilterQuality.medium,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
            ),
          ),

          // Bottom compact control bar
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: isPc
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _KeyChip('Right Click', () {
                          engine.remote.sendInput(
                              const {'action': 'right_click'});
                        }),
                        _KeyChip('Scroll ↑', () {
                          engine.remote.sendInput(
                              const {'action': 'scroll', 'dy': 240});
                        }),
                        _KeyChip('Scroll ↓', () {
                          engine.remote.sendInput(
                              const {'action': 'scroll', 'dy': -240});
                        }),
                        _KeyChip('Esc', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'esc'})),
                        _KeyChip('Enter', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'enter'})),
                        _KeyChip('Win', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'win'})),
                        _KeyChip('Alt+Tab', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'alt_tab'})),
                        _KeyChip('Ctrl+C', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'ctrl_c'})),
                        _KeyChip('Ctrl+V', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'ctrl_v'})),
                        _KeyChip('Backspace', () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'backspace'})),
                        IconButton(
                          icon: const Icon(Icons.keyboard_rounded),
                          tooltip: 'Type text to PC',
                          onPressed: _showTypeDialog,
                        ),
                      ],
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'back'}),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back'),
                      ),
                      TextButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'home'}),
                        icon: const Icon(Icons.home_rounded, size: 18),
                        label: const Text('Home'),
                      ),
                      TextButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'recents'}),
                        icon: const Icon(Icons.apps_rounded, size: 18),
                        label: const Text('Recents'),
                      ),
                    ],
                  ),
          ),
        ],
      );
    }

    // Trackpad mode (Phone -> PC zero-bandwidth touchpad!)
    if (_trackpadMode && primary != null && Platform.isAndroid) {
      return Column(
        children: [
          AppBar(
            title: const Text('PC Trackpad'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() => _trackpadMode = false),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: GestureDetector(
                onPanUpdate: (d) {
                  engine.remote.sendDirectInputToPeer(primary.deviceId, {
                    'action': 'move_rel',
                    'dx': d.delta.dx * 2.1,
                    'dy': d.delta.dy * 2.1,
                  });
                },
                onTap: () => engine.remote.sendDirectInputToPeer(
                  primary.deviceId,
                  const {'action': 'tap'},
                ),
                onDoubleTap: () => engine.remote.sendDirectInputToPeer(
                  primary.deviceId,
                  const {'action': 'double_tap'},
                ),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.accent.withValues(alpha: 0.5)),
                  ),
                  child: const Center(
                    child: Text(
                      'Drag to move cursor · Tap to click\nDouble-tap to open',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => engine.remote.sendDirectInputToPeer(
                      primary.deviceId,
                      const {'action': 'tap'},
                    ),
                    child: const Text('Left Click'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => engine.remote.sendDirectInputToPeer(
                      primary.deviceId,
                      const {'action': 'right_click'},
                    ),
                    child: const Text('Right Click'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Remote hub screen
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (remoteState != null && remoteState.isSharing)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              color: const Color(0xFF132620),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.accent),
              ),
              child: ListTile(
                leading:
                    const Icon(Icons.screen_share_rounded, color: AppTheme.accent),
                title: const Text('Currently Sharing Screen'),
                subtitle: Text(remoteState.statusText),
                trailing: FilledButton.tonal(
                  onPressed: () => engine.remote.stopAll(),
                  child: const Text('Stop'),
                ),
              ),
            ),
          ),

        if (Platform.isAndroid) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.desktop_windows_rounded,
                          color: AppTheme.accent, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Control Your Whole PC',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'View your Windows screen live and control mouse, scroll, keyboard & shortcuts — works over Wi-Fi AND remotely via Cloudflare E2E Relay.',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          hasLive ? () => _startScreenViewer('pc') : null,
                      icon: const Icon(Icons.cast_connected_rounded),
                      label: const Text('Open PC Screen'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: hasLive
                          ? () => setState(() => _trackpadMode = true)
                          : null,
                      icon: const Icon(Icons.touch_app_rounded),
                      label: const Text('Trackpad Only (Zero Data)'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _accessibilityEnabled == true
                            ? Icons.verified_user_rounded
                            : Icons.accessibility_new_rounded,
                        color: _accessibilityEnabled == true
                            ? AppTheme.accent
                            : AppTheme.warning,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Allow PC to Control Phone',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _accessibilityEnabled == true
                        ? 'Accessibility touch control enabled ✓ — your PC can tap, swipe & press Back/Home/Recents when you start sharing.'
                        : 'Enable "BickySync" in Android Accessibility Settings once so your PC can tap & swipe on your phone screen.',
                    style: const TextStyle(
                        fontSize: 12.5, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton.tonal(
                        onPressed: () async {
                          await engine.remote.openAndroidAccessibilitySettings();
                          await Future<void>.delayed(
                              const Duration(milliseconds: 500));
                          await _checkAccessibility();
                        },
                        child: Text(_accessibilityEnabled == true
                            ? 'Open Settings'
                            : 'Enable Touch Control'),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: _checkAccessibility,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          // Windows PC Remote Hub
          Consumer(
            builder: (context, ref, _) {
              final usb = ref.watch(usbTunnelStatusProvider).valueOrNull;
              final isUsbLive = snap?.primarySession?.isUsb == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  color: isUsbLive ? const Color(0xFF102820) : null,
                  shape: isUsbLive
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                              color: Color(0xFF34D399), width: 1.5),
                        )
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.usb_rounded,
                          color: isUsbLive
                              ? const Color(0xFF34D399)
                              : (usb?.deviceAttached == true
                                  ? AppTheme.accentCyan
                                  : AppTheme.textSecondary),
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isUsbLive
                                    ? 'USB Wired Turbo Active (<1 ms)'
                                    : (usb?.deviceAttached == true
                                        ? 'USB Cable Detected (${usb?.deviceModel ?? "Phone"})'
                                        : 'Wired USB Turbo Mode'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isUsbLive
                                    ? 'Streaming files & screen straight over USB cable — max speed, zero Wi-Fi!'
                                    : 'Plug in your phone with USB Debugging for <1 ms latency, 40–100+ MB/s files & silky 20 FPS remote.',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (!isUsbLive) ...[
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: () => engine.connectUsbNow(),
                            child: const Text('Connect USB'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.phone_android_rounded,
                          color: AppTheme.accentCyan, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'View & Control Phone Screen',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Streams your Android screen live over encrypted LAN or Cloudflare E2E Relay. Tap/drag to control your phone directly from Windows (requires Android screen-share prompt + Accessibility toggle).',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed:
                        hasLive ? () => _startScreenViewer('phone') : null,
                    icon: const Icon(Icons.phonelink_rounded),
                    label: const Text('View Phone Screen'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              title: const Text('Allow paired phone to control this PC'),
              subtitle: const Text(
                'Lets your trusted phone view this desktop and send mouse/keyboard input.',
                style: TextStyle(fontSize: 12),
              ),
              value: engine.allowRemoteControl,
              onChanged: (val) async {
                await engine.setAllowRemoteControl(val);
                if (mounted) setState(() {});
              },
            ),
          ),
        ],

        if (remoteState != null &&
            remoteState.statusText != 'Ready' &&
            !remoteState.isViewing) ...[
          const SizedBox(height: 12),
          Text(
            'Status: ${remoteState.statusText}',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
          ),
        ],
      ],
    );
  }

  void _showTypeDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Type text on PC'),
        content: TextField(
          controller: _textCtrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Type message or command…'),
          onSubmitted: (_) {
            _sendKeyboardText();
            Navigator.of(ctx).pop();
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              _sendKeyboardText();
              Navigator.of(ctx).pop();
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }
}

class _KeyChip extends StatelessWidget {
  const _KeyChip(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        onPressed: onTap,
        backgroundColor: AppTheme.surfaceElevated,
        side: const BorderSide(color: AppTheme.border),
      ),
    );
  }
}
