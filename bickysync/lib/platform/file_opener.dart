import 'dart:io';

import 'package:flutter/services.dart';

/// Cross-platform 1-tap file & folder opener (zero third-party plugin dependencies).
/// Returns `null` on success, or a user-friendly error message on failure.
class FileOpener {
  FileOpener._();

  static const MethodChannel _androidChannel =
      MethodChannel('com.bicky.bickysync/files');

  static Future<String?> openFile(String path) async {
    if (path.trim().isEmpty) return 'File path unavailable';
    final file = File(path);
    if (!await file.exists()) {
      return 'File not found (it may have been moved or deleted)';
    }

    if (Platform.isWindows) {
      try {
        await Process.run('cmd', <String>['/c', 'start', '', path]);
        return null;
      } catch (e) {
        return 'Could not open file: $e';
      }
    }

    if (Platform.isAndroid) {
      try {
        final err = await _androidChannel.invokeMethod<String>(
          'openFile',
          <String, String>{'path': path},
        );
        return err;
      } catch (e) {
        return 'Could not open file: $e';
      }
    }

    return 'Opening files is not supported on this platform';
  }

  static Future<String?> openFolder(String path, {bool revealFile = false}) async {
    if (path.trim().isEmpty) return 'Path unavailable';

    if (Platform.isWindows) {
      try {
        if (revealFile && await File(path).exists()) {
          await Process.run('explorer.exe', <String>['/select,', path]);
        } else {
          await Process.run('explorer.exe', <String>[path]);
        }
        return null;
      } catch (e) {
        return 'Could not open folder: $e';
      }
    }

    if (Platform.isAndroid) {
      try {
        final err = await _androidChannel.invokeMethod<String>(
          'openFolder',
          <String, String>{'path': path},
        );
        return err;
      } catch (_) {
        return 'Open Files app → Downloads → BickySync';
      }
    }

    return null;
  }

  static Future<String?> openUrl(String url) async {
    if (url.trim().isEmpty) return 'URL unavailable';
    if (Platform.isWindows) {
      try {
        await Process.run('cmd', <String>['/c', 'start', '', url]);
        return null;
      } catch (e) {
        return 'Could not open link: $e';
      }
    }
    if (Platform.isAndroid) {
      try {
        return await _androidChannel.invokeMethod<String>(
          'openUrl',
          <String, String>{'url': url},
        );
      } catch (e) {
        return 'Could not open link: $e';
      }
    }
    return null;
  }
}
