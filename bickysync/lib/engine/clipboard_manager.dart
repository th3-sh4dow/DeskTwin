import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Ephemeral clipboard sync manager (report §7 & §8.4).
///
/// Security rules:
///   - NEVER written to the persistent op-log.
///   - Skips likely sensitive values (OTPs, long API keys, passwords) when filter is enabled.
///   - PC -> Phone: automatic background write works reliably on Android.
///   - Phone -> PC: foreground read / manual button / notification action (respects Android 10+ restrictions).
class ClipboardSyncManager {
  ClipboardSyncManager({
    required this.sendClipboardText,
    required this.onClipboardReceived,
    required this.isAutoSendEnabled,
    required this.isSensitiveFilterEnabled,
  });

  final void Function(String text) sendClipboardText;
  final void Function(String text, String fromPeerName) onClipboardReceived;
  final bool Function() isAutoSendEnabled;
  final bool Function() isSensitiveFilterEnabled;

  Timer? _pollTimer;
  String _lastSentOrReceived = '';
  bool _running = false;
  DateTime? lastSyncedAt;
  String? lastDirection; // 'sent' | 'received'

  void startDesktopWatcher() {
    // Desktop (Windows) supports silent background clipboard polling cleanly.
    // On Android, we read on demand / app resume to respect Android 10+ privacy rules.
    if (!Platform.isWindows || _running) return;
    _running = true;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!isAutoSendEnabled()) return;
      unawaited(checkAndSendIfChanged(force: false));
    });
  }

  /// Checks current clipboard and sends it if changed (or if force == true).
  Future<bool> checkAndSendIfChanged({bool force = false}) async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null || text.isEmpty) return false;
      if (!force && text == _lastSentOrReceived) return false;
      if (isSensitiveFilterEnabled() && looksSensitive(text)) {
        return false;
      }
      _lastSentOrReceived = text;
      lastSyncedAt = DateTime.now();
      lastDirection = 'sent';
      sendClipboardText(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Applies clipboard text pushed from a trusted paired peer.
  Future<void> applyRemoteClipboard(String text, String fromPeerName) async {
    if (text.isEmpty) return;
    if (text == _lastSentOrReceived) return;
    _lastSentOrReceived = text;
    lastSyncedAt = DateTime.now();
    lastDirection = 'received';
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // Ignore if platform denies background clipboard write momentarily.
    }
    onClipboardReceived(text, fromPeerName);
  }

  /// Heuristic sensitive content filter (OTP codes, bearer tokens, private keys).
  static bool looksSensitive(String text) {
    final trimmed = text.trim();
    if (trimmed.contains('BEGIN PRIVATE KEY') ||
        trimmed.contains('BEGIN RSA PRIVATE KEY') ||
        trimmed.contains('BEGIN EC PRIVATE KEY')) {
      return true;
    }
    if (trimmed.startsWith('sk-') && trimmed.length >= 20) return true;
    if (trimmed.startsWith('AIza') && trimmed.length >= 30) return true;
    if (trimmed.startsWith('ghp_') && trimmed.length >= 30) return true;
    // Standalone 4-8 digit OTP code (when copied alone)
    if (RegExp(r'^\d{4,8}$').hasMatch(trimmed)) return true;
    return false;
  }

  void dispose() {
    _running = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}
