# Contributing to DeskTwin

Thank you for helping make **DeskTwin** faster, safer, and easier to use!

## Repository Layout
- `bickysync/` — Flutter application (Windows desktop + Android)
  - `lib/core/` — constants, HLC, latency stats, formatters
  - `lib/crypto/` — ECDSA `secp256r1` identity, `AES-256-CTR + HMAC-SHA256` relay crypto, Windows DPAPI / Android key store
  - `lib/engine/` — `SyncEngine`, `FileTransferManager`, `NoteSyncManager`, `ClipboardSyncManager`, `RemoteSessionManager`
  - `lib/platform/` — Windows tray/autostart, multi-device `UsbTunnelManager`, notifications, file opener
  - `windows/runner/` — native Win32 GDI+ screen capture, `SendInput`, and `scrcpy`-style floating phone window
  - `android/app/src/main/kotlin/` — `MediaProjection` capture service & `AccessibilityService` touch injection
- `relay_cloudflare/` — stateless Cloudflare Worker + Durable Object (`RelayRoom`) blind WebSocket relay

## Prerequisites
- Flutter `3.35+` / Dart `3.9+`
- **Windows:** Visual Studio Build Tools 2022 (Desktop C++), Windows 10/11 SDK, and [Inno Setup 6](https://jrsoftware.org/isinfo.php) (for the `.exe` installer)
- **Android:** Android SDK + `adb`
- **Cloudflare Relay (optional):** Node.js + `wrangler`

## Local Checks (Required Before Opening a PR)
```powershell
cd bickysync
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

## Building
```powershell
# Windows release + Installer
flutter build windows --release
ISCC.exe windows\installer\desktwin.iss

# Android release APK
flutter build apk --release
```

## Pull Request Guidelines
- Keep changes focused and modular.
- Never commit `.sqlite`, `.bin`, `.apk`, `.exe`, `build/`, `.wrangler/`, or `node_modules/`.
- Add unit tests in `bickysync/test/` for any protocol, crypto, or sync-engine changes.
