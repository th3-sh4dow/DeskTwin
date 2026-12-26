import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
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
    unawaited(_maybeShowWelcomeStarDialog());
  }

  Future<void> _maybeShowWelcomeStarDialog() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    final repo = ref.read(repositoryProvider);
    final seen = await repo.getSetting('star_prompt_shown');
    if (seen == '1' || !mounted) return;
    await repo.setSetting('star_prompt_shown', '1');
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const AppMark(size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Welcome to DeskTwin',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(
                    'Built by ${SyncConstants.authorName} (${SyncConstants.authorHandle}) · MIT Open Source',
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: const Text(
          'Pair once to beam files, clipboard, notes, and remote screen control over USB Wired Turbo, LAN, or E2E Relay.\n\nIf DeskTwin saves you time, please give it a ⭐ on GitHub so more people can find it!',
          style: TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Maybe later'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              FileOpener.openUrl(SyncConstants.githubRepoUrl);
            },
            icon: const Icon(Icons.star_rounded, size: 18),
            label: const Text('Star on GitHub'),
          ),
        ],
      ),
    );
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
