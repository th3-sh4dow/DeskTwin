import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Android foreground service wrapper using `specialUse` FGS type (report §8.1).
///
/// Key Android 14/15/16 rules honored:
///   - Declared `specialUse` with honest subtype in AndroidManifest.xml (NOT dataSync).
///   - Low-importance silent persistent notification with Send Clipboard / Disconnect actions.
///   - Checks & requests battery optimization exemption (load-bearing for Doze survival).
///   - Graceful fallback if OS blocks start (`ForegroundServiceStartNotAllowedException`).
@pragma('vm:entry-point')
void startBickySyncTaskCallback() {
  FlutterForegroundTask.setTaskHandler(_BickySyncTaskHandler());
}

class _BickySyncTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Keepalive heartbeat nudge to the main engine isolate if connected.
    FlutterForegroundTask.sendDataToMain('keepalive');
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    if (isTimeout) {
      FlutterForegroundTask.sendDataToMain('fgs_timeout');
    }
  }

  @override
  void onNotificationButtonPressed(String id) {
    FlutterForegroundTask.sendDataToMain('action:$id');
  }
}

class AndroidServiceController {
  AndroidServiceController({
    required this.onSendClipboardAction,
    required this.onDisconnectAction,
  });

  final Future<void> Function() onSendClipboardAction;
  final Future<void> Function() onDisconnectAction;

  bool _initialized = false;

  Future<void> init() async {
    if (!Platform.isAndroid || _initialized) return;
    _initialized = true;

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'bickysync_link',
        channelName: 'BickySync Local Link',
        channelDescription:
            'Keeps your encrypted local Wi-Fi link active for instant sync.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(30000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: false, // No permanent wake lock (report §8.4)
        allowWifiLock: false,
      ),
    );

    FlutterForegroundTask.addTaskDataCallback(_handleTaskData);
  }

  void _handleTaskData(Object data) {
    if (data == 'action:send_clipboard') {
      onSendClipboardAction();
    } else if (data == 'action:disconnect') {
      onDisconnectAction();
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      return await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestBatteryExemption() async {
    if (!Platform.isAndroid) return;
    try {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    } catch (_) {}
  }

  Future<void> requestNotificationPermission() async {
    if (!Platform.isAndroid) return;
    try {
      final status = await FlutterForegroundTask.checkNotificationPermission();
      if (status != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
    } catch (_) {}
  }

  Future<bool> isRunning() async {
    if (!Platform.isAndroid) return false;
    try {
      return await FlutterForegroundTask.isRunningService;
    } catch (_) {
      return false;
    }
  }

  Future<void> startService({String statusText = 'Waiting for paired device'}) async {
    if (!Platform.isAndroid) return;
    try {
      await requestNotificationPermission();
      final running = await isRunning();
      if (running) {
        await updateStatus(statusText);
        return;
      }
      await FlutterForegroundTask.startService(
        serviceId: 53318,
        notificationTitle: 'BickySync',
        notificationText: statusText,
        notificationButtons: const [
          NotificationButton(id: 'send_clipboard', text: 'Send clipboard'),
          NotificationButton(id: 'disconnect', text: 'Pause'),
        ],
        callback: startBickySyncTaskCallback,
      );
    } catch (_) {
      // Never crash-loop if Android restricts background FGS start.
    }
  }

  Future<void> updateStatus(String statusText) async {
    if (!Platform.isAndroid) return;
    try {
      if (await isRunning()) {
        await FlutterForegroundTask.updateService(
          notificationTitle: 'BickySync',
          notificationText: statusText,
        );
      }
    } catch (_) {}
  }

  Future<void> stopService() async {
    if (!Platform.isAndroid) return;
    try {
      await FlutterForegroundTask.stopService();
    } catch (_) {}
  }

  void dispose() {
    if (!_initialized) return;
    FlutterForegroundTask.removeTaskDataCallback(_handleTaskData);
  }
}
