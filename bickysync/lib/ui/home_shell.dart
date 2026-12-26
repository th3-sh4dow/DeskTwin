import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../engine/file_transfer_manager.dart';
import '../platform/file_opener.dart';
import '../providers/app_providers.dart';
import 'navigation.dart';
import 'screens/dashboard_screen.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/files_screen.dart';
import 'screens/more_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/pair_screen.dart';
import 'screens/remote_screen.dart';
import 'screens/settings_screen.dart';
import 'theme.dart';
import 'widgets/app_ui.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _selectedIndex = 0;
  StreamSubscription<String>? _toastSub;
  StreamSubscription<ReceivedFileEvent>? _receivedSub;

  static const _mobileTitles = ['DeskTwin', 'Files', 'Remote', 'Notes', 'More'];

  @override
  void initState() {
    super.initState();
    final engine = ref.read(syncEngineProvider);
    _toastSub = engine.toastStream.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            duration: const Duration(seconds: 3),
          ),
        );
    });
    _receivedSub = engine.fileTransfers.receivedFilesStream.listen((evt) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Received ${evt.fileName} (${formatBytes(evt.totalBytes)}) from ${evt.peerName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'OPEN',
              textColor: const Color(0xFF3B520C),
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

  int _wideIndex(AppDestination destination) {
    switch (destination) {
      case AppDestination.files:
        return 1;
      case AppDestination.remote:
        return 2;
      case AppDestination.notes:
        return 3;
      case AppDestination.pair:
        return 4;
      case AppDestination.diagnostics:
        return 5;
      case AppDestination.settings:
        return 6;
    }
  }

  void _openDestination(AppDestination destination) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    if (isWide) {
      setState(() => _selectedIndex = _wideIndex(destination));
      return;
    }

    switch (destination) {
      case AppDestination.files:
        setState(() => _selectedIndex = 1);
        break;
      case AppDestination.remote:
        setState(() => _selectedIndex = 2);
        break;
      case AppDestination.notes:
        setState(() => _selectedIndex = 3);
        break;
      case AppDestination.pair:
        _pushSubpage('Pair a device', const PairScreen());
        break;
      case AppDestination.diagnostics:
        _pushSubpage('Connection health', const DiagnosticsScreen());
        break;
      case AppDestination.settings:
        _pushSubpage('Settings', const SettingsScreen());
        break;
    }
  }

  void _pushSubpage(String title, Widget child) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SubpageScaffold(title: title, child: child),
      ),
    );
  }

  void _handleAndroidBack({required bool isWide, required bool isViewingRemote}) {
    if (!Platform.isAndroid) return;
    if (!isWide && _selectedIndex == 2 && isViewingRemote) {
      ref.read(syncEngineProvider).remote.stopAll();
      return;
    }
    if (_selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
    } else {
      // Minimize cleanly instead of destroying MainActivity (keeps screen
      // share and sync alive).
      unawaited(
        const MethodChannel('com.bicky.bickysync/remote')
            .invokeMethod<void>('moveToBackground')
            .catchError((_) {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final remoteState = ref.watch(remoteStateProvider).valueOrNull;
    final hasLive = snap?.hasLivePeer ?? false;
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final isRemoteViewing = remoteState != null && remoteState.isViewing;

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

    final dashboard = DashboardScreen(onNavigate: _openDestination);

    if (isWide) {
      final pages = [
        dashboard,
        const FilesScreen(),
        const RemoteScreen(),
        const NotesScreen(),
        const PairScreen(),
        const DiagnosticsScreen(),
        const SettingsScreen(),
      ];
      final extended = MediaQuery.sizeOf(context).width >= 1140;

      return PopScope(
        canPop: !Platform.isAndroid,
        onPopInvokedWithResult: (didPop, _) => _handleAndroidBack(
          isWide: true,
          isViewingRemote: isRemoteViewing,
        ),
        child: Scaffold(
          body: Row(
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(right: BorderSide(color: AppTheme.border)),
                ),
                child: NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  extended: extended,
                  minWidth: 80,
                  labelType: extended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  leading: Padding(
                    padding: EdgeInsets.fromLTRB(
                      extended ? 18 : 12,
                      18,
                      extended ? 24 : 12,
                      12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppMark(size: 34),
                        if (extended) ...[
                          const SizedBox(width: 11),
                          Text(
                            'DeskTwin',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontSize: 19),
                          ),
                        ],
                      ],
                    ),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: Text('Home'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.folder_outlined),
                      selectedIcon: Icon(Icons.folder_rounded),
                      label: Text('Files'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.cast_connected_outlined),
                      selectedIcon: Icon(Icons.cast_connected_rounded),
                      label: Text('Remote'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.edit_note_outlined),
                      selectedIcon: Icon(Icons.edit_note_rounded),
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
                      label: Text('Health'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.tune_outlined),
                      selectedIcon: Icon(Icons.tune_rounded),
                      label: Text('Settings'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: IndexedStack(index: _selectedIndex, children: pages),
              ),
            ],
          ),
        ),
      );
    }

    final mobilePages = [
      dashboard,
      const FilesScreen(),
      const RemoteScreen(),
      const NotesScreen(),
      MoreScreen(onOpen: _openDestination),
    ];

    final immersiveViewer = Platform.isAndroid && _selectedIndex == 2 && isRemoteViewing;

    return PopScope(
      canPop: !Platform.isAndroid,
      onPopInvokedWithResult: (didPop, _) => _handleAndroidBack(
        isWide: false,
        isViewingRemote: isRemoteViewing,
      ),
      child: Scaffold(
        appBar: immersiveViewer
            ? null
            : AppBar(
                title: _selectedIndex == 0
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AppMark(size: 30),
                          const SizedBox(width: 10),
                          Text(
                            'DeskTwin',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontSize: 21),
                          ),
                        ],
                      )
                    : Text(_mobileTitles[_selectedIndex]),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Center(
                      child: StatusPill(
                        live: hasLive,
                        compact: true,
                        label: hasLive ? 'Live' : 'Searching',
                        onTap: () => _openDestination(
                          AppDestination.diagnostics,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        body: IndexedStack(index: _selectedIndex, children: mobilePages),
        bottomNavigationBar: immersiveViewer
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppTheme.border)),
                ),
                child: NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.folder_outlined),
                      selectedIcon: Icon(Icons.folder_rounded),
                      label: 'Files',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.cast_connected_outlined),
                      selectedIcon: Icon(Icons.cast_connected_rounded),
                      label: 'Remote',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.edit_note_outlined),
                      selectedIcon: Icon(Icons.edit_note_rounded),
                      label: 'Notes',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.grid_view_outlined),
                      selectedIcon: Icon(Icons.grid_view_rounded),
                      label: 'More',
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SubpageScaffold extends StatelessWidget {
  const _SubpageScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(title),
      ),
      body: child,
    );
  }
}
