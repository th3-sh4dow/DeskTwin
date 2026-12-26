import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/formatters.dart';

/// Zero-dependency native OS notifications for received files.
/// - Android: high-importance heads-up notification with tap-to-open `FileProvider` PendingIntent.
/// - Windows: native Windows 10/11 Toast notification via WinRT PowerShell (non-blocking).
class AppNotifier {
  AppNotifier._();

  static const MethodChannel _androidChannel =
      MethodChannel('com.bicky.bickysync/files');

  static Future<void> showFileReceived({
    required String fileName,
    required String localPath,
    required String peerName,
    required int totalBytes,
  }) async {
    final sizeText = formatBytes(totalBytes);

    if (Platform.isAndroid) {
      try {
        await _androidChannel.invokeMethod<void>(
          'notifyFileReceived',
          <String, String>{
            'fileName': fileName,
            'path': localPath,
            'peerName': peerName,
            'sizeText': sizeText,
          },
        );
      } catch (_) {}
      return;
    }

    if (Platform.isWindows) {
      unawaited(_showWindowsToast(
        title: 'Received $fileName',
        body: '$sizeText from $peerName · Saved in Downloads\\BickySync',
      ));
    }
  }

  static Future<void> _showWindowsToast({
    required String title,
    required String body,
  }) async {
    try {
      String escapeXml(String s) => s
          .replaceAll('&', '&amp;')
          .replaceAll('<', '&lt;')
          .replaceAll('>', '&gt;')
          .replaceAll('"', '&quot;')
          .replaceAll("'", '&#39;');
      final t = escapeXml(title);
      final b = escapeXml(body);
      final ps = '''
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > \$null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] > \$null
\$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
\$xml.LoadXml('<toast><visual><binding template="ToastGeneric"><text>$t</text><text>$b</text></binding></visual></toast>')
\$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('BickySync').Show(\$toast)
''';
      await Process.run(
        'powershell',
        <String>['-NoProfile', '-NonInteractive', '-Command', ps],
      ).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }
}
