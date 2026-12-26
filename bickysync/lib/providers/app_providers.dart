import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/platform_info.dart';
import '../crypto/identity.dart';
import '../data/database.dart';
import '../data/repositories.dart';
import '../discovery/udp_announcer.dart';
import '../engine/file_transfer_manager.dart';
import '../engine/remote_session_manager.dart';
import '../engine/sync_engine.dart';
import '../platform/android_service.dart';
import '../platform/usb_tunnel.dart';
import '../platform/windows_tray.dart';

/// Singleton app dependencies wired in main.dart via ProviderScope overrides.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden in main()');
});

final repositoryProvider = Provider<SyncRepository>((ref) {
  throw UnimplementedError('repositoryProvider must be overridden in main()');
});

final identityProvider = Provider<DeviceIdentity>((ref) {
  throw UnimplementedError('identityProvider must be overridden in main()');
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  throw UnimplementedError('syncEngineProvider must be overridden in main()');
});

final windowsTrayProvider = Provider<WindowsTrayController?>((ref) => null);
final androidServiceProvider = Provider<AndroidServiceController?>((ref) => null);

// ---------- Reactive engine & DB streams ----------

final engineSnapshotProvider = StreamProvider<SyncEngineSnapshot>((ref) async* {
  final engine = ref.watch(syncEngineProvider);
  yield engine.snapshot;
  yield* engine.stateStream;
});

final toastMessagesProvider = StreamProvider<String>((ref) {
  return ref.watch(syncEngineProvider).toastStream;
});

final discoveredDevicesProvider =
    StreamProvider<List<DiscoveredDevice>>((ref) async* {
  final engine = ref.watch(syncEngineProvider);
  yield engine.discovery.currentDevices;
  yield* engine.discovery.devicesStream;
});

final activeNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(repositoryProvider).watchActiveNotes();
});

final pairedPeersProvider = StreamProvider<List<Peer>>((ref) {
  return ref.watch(repositoryProvider).watchPeers();
});

final fileTransfersProvider = StreamProvider<List<FileTransfer>>((ref) {
  return ref.watch(repositoryProvider).watchTransfers();
});

final transferSpeedsProvider =
    StreamProvider<Map<String, ActiveTransferSpeed>>((ref) {
  return ref.watch(syncEngineProvider).fileTransfers.speedsStream;
});

final pendingFileOffersProvider =
    StreamProvider<List<IncomingOfferPrompt>>((ref) async* {
  final ft = ref.watch(syncEngineProvider).fileTransfers;
  yield ft.pendingOffers;
  yield* ft.pendingOffersStream;
});

final remoteStateProvider = StreamProvider<RemoteState>((ref) async* {
  final rm = ref.watch(syncEngineProvider).remote;
  yield rm.state;
  yield* rm.stateStream;
});

final usbTunnelStatusProvider = StreamProvider<UsbTunnelStatus>((ref) async* {
  final usb = ref.watch(syncEngineProvider).usbTunnel;
  yield usb.status;
  yield* usb.statusStream;
});

/// Selected target peer when 2+ devices are connected simultaneously.
final selectedPeerIdProvider = StateProvider<String?>((ref) => null);

final rejectedAttemptsProvider = StreamProvider<List<RejectedAttempt>>((ref) {
  return ref.watch(repositoryProvider).watchRejectedAttempts();
});

final diagnosticEventsProvider = StreamProvider<List<DiagnosticEvent>>((ref) {
  return ref.watch(repositoryProvider).watchDiagnosticEvents();
});

final localInterfacesProvider =
    FutureProvider<List<NetworkInterfaceInfo>>((ref) {
  return PlatformInfo.listIpv4Interfaces();
});

final windowsNetworkProfilesProvider =
    FutureProvider<List<WindowsNetworkProfile>>((ref) {
  return PlatformInfo.getWindowsNetworkProfiles();
});

final downloadDirectoryProvider = FutureProvider<String>((ref) async {
  final dir =
      await ref.watch(syncEngineProvider).fileTransfers.getDownloadDirectory();
  return dir.path;
});
