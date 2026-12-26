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

enum _MouseControlMode { normal, panCursor }

class _RemoteScreenState extends ConsumerState<RemoteScreen> {
  bool? _accessibilityEnabled;
  bool _trackpadMode = false;
  _MouseControlMode _mouseMode = _MouseControlMode.normal;
  bool _panViewInCursorMode = false;
  int _quarterTurns = 0; // 0, 1 (90°), 2 (180°), 3 (270°)
  double _currentScale = 1.0;
  Offset? _cursorPadPos; // visual glowing circle position during drag
  final TransformationController _viewCtrl = TransformationController();
  Offset? _dragStartNorm;
  Offset? _lastDragNorm;
  final TextEditingController _textCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkAccessibility();
    _viewCtrl.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _viewCtrl.removeListener(_onTransformChanged);
    _viewCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final s = _viewCtrl.value.getMaxScaleOnAxis();
    if ((s - _currentScale).abs() > 0.04 && mounted) {
      setState(() => _currentScale = s);
    }
  }

  void _resetZoom() {
    _viewCtrl.value = Matrix4.identity();
    if (mounted) setState(() => _currentScale = 1.0);
  }

  void _zoomBy(double factor) {
    final next = (_currentScale * factor).clamp(1.0, 5.0);
    if (next <= 1.02) {
      _resetZoom();
      return;
    }
    final ratio = next / _currentScale;
    final m = _viewCtrl.value.clone();
    m.scaleByDouble(ratio, ratio, 1.0, 1.0);
    _viewCtrl.value = m;
  }

  Future<void> _checkAccessibility() async {
    if (!Platform.isAndroid) return;
    final ok = await ref
        .read(syncEngineProvider)
        .remote
        .isAndroidAccessibilityEnabled();
    if (mounted) setState(() => _accessibilityEnabled = ok);
  }

  Future<void> _startScreenViewer(String target, {String? peerId}) async {
    final snap = ref.read(engineSnapshotProvider).valueOrNull;
    final sessions = snap?.sessions ?? const [];
    final selectedId = peerId ?? ref.read(selectedPeerIdProvider);
    final peer = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );
    if (peer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connect a paired device first')),
      );
      return;
    }
    _resetZoom();
    setState(() {
      _trackpadMode = false;
      _cursorPadPos = null;
    });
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
    final sessions = snap?.sessions ?? const [];
    final selectedId = ref.watch(selectedPeerIdProvider);
    final remoteState = ref.watch(remoteStateProvider).valueOrNull;
    final engine = ref.watch(syncEngineProvider);
    final hasLive = snap?.hasLivePeer ?? false;
    final primary = sessions.isEmpty
        ? null
        : sessions.firstWhere(
            (s) => s.deviceId == selectedId,
            orElse: () => sessions.first,
          );

    // Active full-canvas live viewer (works for BOTH PC screen & Phone screen!)
    // On Windows with scrcpy mode ON, show a sleek lightweight status card so
    // the main window stays free while the phone floats in its own exact-size window!
    if (remoteState != null &&
        remoteState.isViewing &&
        Platform.isWindows &&
        remoteState.target == 'phone' &&
        engine.remote.scrcpyPopoutMode) {
      final f = remoteState.latestFrame;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.phonelink_rounded,
                      size: 42, color: AppTheme.accentCyan),
                  const SizedBox(height: 12),
                  const Text(
                    'Phone Window Floating (scrcpy mode)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    f == null
                        ? remoteState.statusText
                        : '${remoteState.fps.toStringAsFixed(0)} FPS · ${f.width}×${f.height} · exact aspect ratio locked',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Left-click = Tap · Drag = Swipe · Right-click = Back\nMiddle-click = Home · Scroll = Swipe up/down · Resize edge keeps ratio',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'back'}),
                        icon: const Icon(Icons.arrow_back_rounded, size: 17),
                        label: const Text('Back'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'home'}),
                        icon: const Icon(Icons.home_rounded, size: 17),
                        label: const Text('Home'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => engine.remote.sendInput(
                            const {'action': 'key', 'key': 'recents'}),
                        icon: const Icon(Icons.apps_rounded, size: 17),
                        label: const Text('Recents'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => engine.remote.focusScrcpyWindow(
                          width: f?.width ?? 720,
                          height: f?.height ?? 1600,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: const Text('Bring to Front'),
                      ),
                      PopupMenuButton<int>(
                        tooltip: 'Stream quality',
                        initialValue: engine.remote.qualityPreset,
                        onSelected: (q) async {
                          engine.remote.qualityPreset = q;
                          await _startScreenViewer(
                            'phone',
                            peerId: remoteState.peerDeviceId,
                          );
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 0, child: Text('Fast (720p)')),
                          PopupMenuItem(
                              value: 1, child: Text('Balanced (HD)')),
                          PopupMenuItem(
                              value: 2, child: Text('Sharp (Full HD)')),
                        ],
                        child: const Chip(
                          avatar: Icon(Icons.tune_rounded, size: 16),
                          label: Text('Quality'),
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.danger,
                        ),
                        onPressed: () => engine.remote.stopAll(),
                        icon: const Icon(Icons.stop_rounded, size: 17),
                        label: const Text('Stop'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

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
                Expanded(
                  child: Text(
                    '${remoteState.fps.toStringAsFixed(0)} FPS'
                    '${remoteState.latestFrame != null ? " · ${remoteState.latestFrame!.width}×${remoteState.latestFrame!.height}" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (_currentScale > 1.05)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: _resetZoom,
                    child: Text(
                      '${_currentScale.toStringAsFixed(1)}×',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: AppTheme.accentCyan,
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Rotate screen (90°)',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.screen_rotation_rounded, size: 19),
                  onPressed: () {
                    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
                    _resetZoom();
                  },
                ),
                PopupMenuButton<int>(
                  tooltip: 'Stream quality',
                  initialValue: engine.remote.qualityPreset,
                  icon: const Icon(Icons.tune_rounded, size: 20),
                  onSelected: (q) async {
                    engine.remote.qualityPreset = q;
                    await _startScreenViewer(
                      remoteState.target,
                      peerId: remoteState.peerDeviceId,
                    );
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
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ],
            ),
          ),

          // Live interactive screen canvas (Zoomable 1x–5x + Rotatable + Dual Mouse Modes!)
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
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: InteractiveViewer(
                            transformationController: _viewCtrl,
                            minScale: 1.0,
                            maxScale: 5.0,
                            panEnabled: !isPc ||
                                _mouseMode == _MouseControlMode.normal ||
                                _panViewInCursorMode,
                            scaleEnabled: true,
                            boundaryMargin: const EdgeInsets.all(40),
                            child: Center(
                              child: RotatedBox(
                                quarterTurns: _quarterTurns,
                                child: AspectRatio(
                                  aspectRatio: remoteState.latestFrame!.width /
                                      remoteState.latestFrame!.height
                                          .clamp(1, 10000),
                                  child: LayoutBuilder(
                                    builder: (context, box) {
                                      Offset toNorm(Offset local) => Offset(
                                            (local.dx / box.maxWidth)
                                                .clamp(0.0, 1.0),
                                            (local.dy / box.maxHeight)
                                                .clamp(0.0, 1.0),
                                          );
                                      return GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTapUp: (d) {
                                          if (isPc &&
                                              _mouseMode ==
                                                  _MouseControlMode.panCursor) {
                                            if (!_panViewInCursorMode) {
                                              engine.remote.sendInput(
                                                const {'action': 'tap'},
                                              );
                                            }
                                            return;
                                          }
                                          final n = toNorm(d.localPosition);
                                          engine.remote
                                              .sendInput(<String, dynamic>{
                                            'action': 'tap',
                                            'x': n.dx,
                                            'y': n.dy,
                                          });
                                        },
                                        onDoubleTap: isPc &&
                                                _mouseMode ==
                                                    _MouseControlMode.panCursor
                                            ? () => engine.remote.sendInput(
                                                  const {'action': 'double_tap'},
                                                )
                                            : null,
                                        onDoubleTapDown: (d) {
                                          if (!isPc ||
                                              _mouseMode ==
                                                  _MouseControlMode.panCursor) {
                                            return;
                                          }
                                          final n = toNorm(d.localPosition);
                                          engine.remote
                                              .sendInput(<String, dynamic>{
                                            'action': 'double_tap',
                                            'x': n.dx,
                                            'y': n.dy,
                                          });
                                        },
                                        onLongPressStart: (d) {
                                          if (!isPc) return;
                                          if (_mouseMode ==
                                              _MouseControlMode.panCursor) {
                                            engine.remote.sendInput(
                                              const {'action': 'right_click'},
                                            );
                                            return;
                                          }
                                          final n = toNorm(d.localPosition);
                                          engine.remote
                                              .sendInput(<String, dynamic>{
                                            'action': 'right_click',
                                            'x': n.dx,
                                            'y': n.dy,
                                          });
                                        },
                                        onPanStart: !isPc
                                            ? (d) {
                                                final n =
                                                    toNorm(d.localPosition);
                                                _dragStartNorm = n;
                                                _lastDragNorm = n;
                                              }
                                            : null,
                                        onPanUpdate: !isPc
                                            ? (d) {
                                                _lastDragNorm =
                                                    toNorm(d.localPosition);
                                              }
                                            : null,
                                        onPanEnd: !isPc
                                            ? (_) {
                                                if (_dragStartNorm != null &&
                                                    _lastDragNorm != null) {
                                                  engine.remote.sendInput(
                                                      <String, dynamic>{
                                                    'action': 'swipe',
                                                    'x': _dragStartNorm!.dx,
                                                    'y': _dragStartNorm!.dy,
                                                    'x2': _lastDragNorm!.dx,
                                                    'y2': _lastDragNorm!.dy,
                                                  });
                                                }
                                                _dragStartNorm = null;
                                                _lastDragNorm = null;
                                              }
                                            : null,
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
                        // Pan Cursor overlay: hold & glide anywhere to move the PC cursor smoothly!
                        if (isPc &&
                            _mouseMode == _MouseControlMode.panCursor &&
                            !_panViewInCursorMode)
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onPanStart: (d) =>
                                  setState(() => _cursorPadPos = d.localPosition),
                              onPanUpdate: (d) {
                                setState(() => _cursorPadPos = d.localPosition);
                                final speed = 1.9 / _currentScale.clamp(1.0, 4.0);
                                engine.remote.sendInput(<String, dynamic>{
                                  'action': 'move_rel',
                                  'dx': d.delta.dx * speed,
                                  'dy': d.delta.dy * speed,
                                });
                              },
                              onPanEnd: (_) =>
                                  setState(() => _cursorPadPos = null),
                              onPanCancel: () =>
                                  setState(() => _cursorPadPos = null),
                              onTap: () => engine.remote
                                  .sendInput(const {'action': 'tap'}),
                              onDoubleTap: () => engine.remote
                                  .sendInput(const {'action': 'double_tap'}),
                              onLongPress: () => engine.remote
                                  .sendInput(const {'action': 'right_click'}),
                              child: _cursorPadPos != null
                                  ? CustomPaint(
                                      painter:
                                          _CursorReticlePainter(_cursorPadPos!),
                                    )
                                  : const SizedBox.expand(),
                            ),
                          ),
                        // Floating compact zoom + rotation pill (bottom-right)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Zoom out',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.remove_rounded,
                                      size: 18, color: Colors.white),
                                  onPressed: () => _zoomBy(0.75),
                                ),
                                if (_currentScale > 1.05)
                                  GestureDetector(
                                    onTap: _resetZoom,
                                    child: Text(
                                      '${_currentScale.toStringAsFixed(1)}×',
                                      style: const TextStyle(
                                        color: AppTheme.accentCyan,
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Zoom in',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.add_rounded,
                                      size: 18, color: Colors.white),
                                  onPressed: () => _zoomBy(1.35),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Floating subtle hint badge when Pan Cursor mode is active
                        if (isPc && _mouseMode == _MouseControlMode.panCursor)
                          Positioned(
                            left: 10,
                            top: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.68),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: _panViewInCursorMode
                                        ? AppTheme.accentCyan
                                        : AppTheme.accent),
                              ),
                              child: Text(
                                _panViewInCursorMode
                                    ? 'VIEW PAN: drag to move camera'
                                    : 'CURSOR PAN: hold & move to glide mouse',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _panViewInCursorMode
                                      ? AppTheme.accentCyan
                                      : AppTheme.accent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),

          // Bottom compact control bar
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: isPc
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Mouse mode switcher: Normal (Direct Touch) vs Cursor Pan (Smooth Hold & Move)
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<_MouseControlMode>(
                              style: SegmentedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                textStyle: const TextStyle(fontSize: 11.5),
                              ),
                              segments: const [
                                ButtonSegment(
                                  value: _MouseControlMode.normal,
                                  icon: Icon(Icons.touch_app_rounded, size: 15),
                                  label: Text('Normal'),
                                ),
                                ButtonSegment(
                                  value: _MouseControlMode.panCursor,
                                  icon: Icon(Icons.control_camera_rounded,
                                      size: 15),
                                  label: Text('Pan Cursor'),
                                ),
                              ],
                              selected: {_mouseMode},
                              onSelectionChanged: (s) => setState(() {
                                _mouseMode = s.first;
                                _panViewInCursorMode = false;
                              }),
                            ),
                          ),
                          if (_mouseMode == _MouseControlMode.panCursor) ...[
                            const SizedBox(width: 8),
                            FilterChip(
                              selected: _panViewInCursorMode,
                              visualDensity: VisualDensity.compact,
                              label: const Text('Pan View',
                                  style: TextStyle(fontSize: 11)),
                              onSelected: (v) =>
                                  setState(() => _panViewInCursorMode = v),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _KeyChip('L-Click', () {
                              engine.remote
                                  .sendInput(const {'action': 'tap'});
                            }),
                            _KeyChip('R-Click', () {
                              engine.remote
                                  .sendInput(const {'action': 'right_click'});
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
                      ),
                    ],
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

        if (sessions.length > 1) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'Target: ',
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
                        selected: primary?.deviceId == s.deviceId,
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
          ),
        ],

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
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Floating Phone Window (scrcpy style)',
                        style: TextStyle(fontSize: 13.5)),
                    subtitle: const Text(
                      'Opens a separate phone-shaped window locked to exact screen ratio.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: engine.remote.scrcpyPopoutMode,
                    onChanged: (v) =>
                        setState(() => engine.remote.scrcpyPopoutMode = v),
                  ),
                  if (engine.remote.scrcpyPopoutMode)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Keep floating window always on top',
                          style: TextStyle(fontSize: 13.5)),
                      value: engine.remote.scrcpyAlwaysOnTop,
                      onChanged: (v) =>
                          setState(() => engine.remote.scrcpyAlwaysOnTop = v),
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

class _CursorReticlePainter extends CustomPainter {
  _CursorReticlePainter(this.center);

  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..color = AppTheme.accent.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    final ring = Paint()
      ..color = AppTheme.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final dot = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 28, outer);
    canvas.drawCircle(center, 28, ring);
    canvas.drawCircle(center, 3.5, dot);
  }

  @override
  bool shouldRepaint(covariant _CursorReticlePainter oldDelegate) =>
      oldDelegate.center != center;
}
