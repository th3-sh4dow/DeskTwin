import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'crypto/identity.dart';
import 'data/database.dart';
import 'data/repositories.dart';
import 'engine/sync_engine.dart';
import 'platform/android_service.dart';
import 'platform/windows_tray.dart';
import 'providers/app_providers.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final startMinimized =
      args.contains('--background') || args.contains('--tray');

  // Initialize local SQLite (Drift) database — source of truth.
  final db = AppDatabase();
  final repo = SyncRepository(db);

  // Load or generate long-lived self-signed X.509 identity keypair.
  final identityManager = IdentityManager();
  final identity = await identityManager.loadOrCreate();

  // Boot the local-first TLS-TCP sync engine.
  final engine = SyncEngine(repository: repo, identity: identity);
  await engine.start();

  // Platform lifecycle hooks (Windows close-to-tray + autostart / Android specialUse FGS).
  WindowsTrayController? tray;
  AndroidServiceController? androidSvc;

  if (Platform.isWindows) {
    tray = WindowsTrayController(
      onSendClipboard: () async => engine.sendCurrentClipboardNow(),
      onQuitRequested: () async {
        await engine.stop();
        await db.close();
      },
    );
    await tray.init(startMinimized: startMinimized);
  }

  if (Platform.isAndroid) {
    androidSvc = AndroidServiceController(
      onSendClipboardAction: () async => engine.sendCurrentClipboardNow(),
      onDisconnectAction: () async => androidSvc?.stopService(),
    );
    await androidSvc.init();
    unawaited(androidSvc.startService());
  }

  // Draw behind transparent system bars so the Android layout feels native
  // and edge-to-edge instead of sitting inside a letterboxed window.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoryProvider.overrideWithValue(repo),
        identityProvider.overrideWithValue(identity),
        syncEngineProvider.overrideWithValue(engine),
        windowsTrayProvider.overrideWithValue(tray),
        androidServiceProvider.overrideWithValue(androidSvc),
      ],
      child: const BickySyncApp(),
    ),
  );
}

class BickySyncApp extends StatelessWidget {
  const BickySyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeskTwin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const HomeShell(),
    );
  }
}
