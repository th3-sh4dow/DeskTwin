import 'dart:io';

import 'package:flutter/material.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Windows desktop lifecycle integration:
///   - Close-to-tray so the sync engine stays alive silently
///   - Start-on-login toggle via launch_at_startup
///   - Clean tray context menu (Show BickySync, Send Clipboard, Quit)
class WindowsTrayController with WindowListener, TrayListener {
  WindowsTrayController({
    required this.onSendClipboard,
    required this.onQuitRequested,
  });

  final Future<void> Function() onSendClipboard;
  final Future<void> Function() onQuitRequested;

  bool _initialized = false;
  bool _allowClose = false;

  Future<void> init({bool startMinimized = false}) async {
    if (!Platform.isWindows || _initialized) return;
    _initialized = true;

    await windowManager.ensureInitialized();
    const windowOptions = WindowOptions(
      size: Size(1180, 760),
      minimumSize: Size(860, 580),
      center: true,
      title: 'DeskTwin',
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      if (startMinimized) {
        await windowManager.hide();
      } else {
        await windowManager.show();
        await windowManager.focus();
      }
    });
    await windowManager.setPreventClose(true);
    windowManager.addListener(this);

    // Setup launch at startup (starts silently in system tray with --background)
    try {
      final info = await PackageInfo.fromPlatform();
      launchAtStartup.setup(
        appName: info.appName.isEmpty ? 'DeskTwin' : info.appName,
        appPath: Platform.resolvedExecutable,
        args: const <String>['--background'],
      );
    } catch (_) {}

    // Setup system tray icon & menu
    try {
      trayManager.addListener(this);
      await trayManager.setIcon('assets/desktwin.ico');
      await trayManager.setToolTip('DeskTwin — Always-on Local & Remote Sync');
      final menu = Menu(
        items: [
          MenuItem(key: 'show', label: 'Open DeskTwin'),
          MenuItem(key: 'clipboard', label: 'Send Clipboard'),
          MenuItem.separator(),
          MenuItem(key: 'quit', label: 'Quit DeskTwin'),
        ],
      );
      await trayManager.setContextMenu(menu);
    } catch (_) {}
  }

  Future<bool> isLaunchAtStartupEnabled() async {
    if (!Platform.isWindows) return false;
    try {
      return await launchAtStartup.isEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<void> setLaunchAtStartup(bool enabled) async {
    if (!Platform.isWindows) return;
    try {
      if (enabled) {
        await launchAtStartup.enable();
      } else {
        await launchAtStartup.disable();
      }
    } catch (_) {}
  }

  @override
  void onWindowClose() async {
    if (_allowClose) return;
    // Close to tray instead of killing background sync.
    await windowManager.hide();
  }

  @override
  void onTrayIconMouseDown() async {
    await _showMainWindow();
  }

  @override
  void onTrayIconRightMouseDown() async {
    await trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'show':
        await _showMainWindow();
        break;
      case 'clipboard':
        await onSendClipboard();
        break;
      case 'quit':
        _allowClose = true;
        await onQuitRequested();
        await windowManager.destroy();
        break;
    }
  }

  Future<void> _showMainWindow() async {
    await windowManager.show();
    await windowManager.focus();
  }

  void dispose() {
    if (!_initialized) return;
    windowManager.removeListener(this);
    trayManager.removeListener(this);
  }
}
