import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../engine/file_transfer_manager.dart';
import '../platform/file_opener.dart';
import '../providers/app_providers.dart';
import 'screens/dashboard_screen.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/files_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/pair_screen.dart';
import 'screens/remote_screen.dart';
import 'screens/settings_screen.dart';
import 'theme.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _selectedIndex = 0;
  StreamSubscription<String>? _toastSub;
  StreamSubscription<ReceivedFileEvent>? _receivedSub;

  @override
  void initState() {
    super.initState();
    final engine = ref.read(syncEngineProvider);
    _toastSub = engine.toastStream.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 3),
        ),
      );
    });
    _receivedSub = engine.fileTransfers.receivedFilesStream.listen((evt) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Received ${evt.fileName} (${formatBytes(evt.totalBytes)}) from ${evt.peerName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'OPEN',
            textColor: AppTheme.accent,
            onPressed: () {
              FileOpener.openFile(evt.localPath);
            },
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _toastSub?.cancel();
    _receivedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final hasLive = snap?.hasLivePeer ?? false;

    // Keep Android persistent notification status text updated cleanly.
    if (Platform.isAndroid && snap != null) {
      final svc = ref.read(androidServiceProvider);
      if (svc != null) {
        final txt = hasLive && snap.primarySession != null
            ? 'Connected to ${snap.primarySession!.name}'
            : 'Waiting for paired device';
        unawaited(svc.updateStatus(txt));
      }
    }

    final pages = [
      DashboardScreen(onNavigate: (i) => setState(() => _selectedIndex = i)),
      const FilesScreen(),
      const RemoteScreen(),
      const NotesScreen(),
      const PairScreen(),
      const DiagnosticsScreen(),
      const SettingsScreen(),
    ];

    final isWide = MediaQuery.of(context).size.width >= 760;

    if (isWide) {
      return PopScope(
      canPop: !Platform.isAndroid,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !Platform.isAndroid) return;
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        } else {
          // Minimize cleanly instead of destroying MainActivity (keeps screen share & sync alive!).
          unawaited(
            const MethodChannel('com.bicky.bickysync/remote')
                .invokeMethod<void>('moveToBackground')
                .catchError((_) {}),
          );
        }
      },
      child: Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              extended: MediaQuery.of(context).size.width >= 1040,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: hasLive ? AppTheme.accent : AppTheme.border,
                        ),
                      ),
                      child: const Icon(
                        Icons.sync_rounded,
                        color: AppTheme.accent,
                        size: 20,
                      ),
                    ),
                    if (MediaQuery.of(context).size.width >= 1040) ...[
                      const SizedBox(width: 10),
                      const Text(
                        'BickySync',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.folder_copy_outlined),
                  selectedIcon: Icon(Icons.folder_copy_rounded),
                  label: Text('Files'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.phonelink_outlined),
                  selectedIcon: Icon(Icons.phonelink_rounded),
                  label: Text('Remote'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.sticky_note_2_outlined),
                  selectedIcon: Icon(Icons.sticky_note_2_rounded),
                  label: Text('Notes'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.qr_code_2_outlined),
                  selectedIcon: Icon(Icons.qr_code_2_rounded),
                  label: Text('Pair'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.monitor_heart_outlined),
                  selectedIcon: Icon(Icons.monitor_heart_rounded),
                  label: Text('Diagnostics'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: Text('Settings'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages[_selectedIndex]),
          ],
        ),
      ),
      );
    }

    // Mobile layout (Android)
    final mobileTitles = [
      'BickySync',
      'Files',
      'Remote Control',
      'Notes',
      'Pair Device',
      'Diagnostics',
      'Settings',
    ];

    return PopScope(
      canPop: !Platform.isAndroid,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !Platform.isAndroid) return;
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        } else {
          // Minimize cleanly instead of destroying MainActivity (keeps screen share & sync alive!).
          unawaited(
            const MethodChannel('com.bicky.bickysync/remote')
                .invokeMethod<void>('moveToBackground')
                .catchError((_) {}),
          );
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(mobileTitles[_selectedIndex]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: hasLive
                      ? AppTheme.accent.withValues(alpha: 0.16)
                      : AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasLive ? AppTheme.accent : AppTheme.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasLive ? AppTheme.accent : AppTheme.warning,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      hasLive ? 'Live' : 'Searching',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color:
                            hasLive ? AppTheme.accent : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_copy_outlined),
            selectedIcon: Icon(Icons.folder_copy_rounded),
            label: 'Files',
          ),
          NavigationDestination(
            icon: Icon(Icons.phonelink_outlined),
            selectedIcon: Icon(Icons.phonelink_rounded),
            label: 'Remote',
          ),
          NavigationDestination(
            icon: Icon(Icons.sticky_note_2_outlined),
            selectedIcon: Icon(Icons.sticky_note_2_rounded),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_2_outlined),
            selectedIcon: Icon(Icons.qr_code_2_rounded),
            label: 'Pair',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart_rounded),
            label: 'Health',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    ),
    );
  }
}
