# BickySync

Local-first, zero-cloud Windows ↔ Android sync app built with Flutter, raw TLS-TCP framing (`TCP_NODELAY`), pinned self-signed X.509 certificates, and Drift (SQLite).

## What It Syncs
- **Files (zero-tap for paired peers):** Dedicated **bulk TLS channel** (128 KiB chunks, SHA-256 verified, progress + speed + ETA, Windows drag-and-drop, auto-accept enabled for paired peers by default).
- **Notes (instant local-first):** Immutable op-log + Hybrid Logical Clock (HLC) + `{epochId, maxOpSeq}` delta catch-up + 20 ms typing coalescing + preserved conflict copies + edit-beats-delete.
- **Clipboard (ephemeral, never stored in DB):** Automatic PC → Phone push + one-tap Phone → PC button (with sensitive OTP/token/private-key filter).

## Zero-Setup Flow
1. Launch `bickysync.exe` on Windows and install the APK on Android.
2. Open the **Pair** tab on both devices.
3. Scan the PC's **QR code** from your phone (or tap a discovered device and match the 6-digit code).
4. **Done.** After pairing once, both devices remember each other's pinned TLS certificate and last IP (LAN + Tailscale) and reconnect automatically every time — no IP typing, no re-pairing.

## Built Artifacts
- **Windows release executable:** `build\windows\x64\runner\Release\bickysync.exe`
- **Android release APK:** `build\app\outputs\flutter-apk\app-release.apk`

## Network & Campus Wi-Fi Tips
- **Windows Network Profile:** If your Wi-Fi is set to **Public** (shown in the app's **Home** warning banner and **Diagnostics** tab), switch it to **Private** in Windows Settings and allow `bickysync.exe` on Private networks so auto-discovery and inbound connections work smoothly.
- **Hostel / Campus Client Isolation:** If Wi-Fi blocks peer-to-peer traffic, install **Tailscale** on both PC and phone — BickySync automatically tries LAN first and falls back to Tailscale (`100.x.x.x`).

## Android Background Setup
- BickySync uses the `specialUse` foreground service type (no Android 15 6-hour `dataSync` timeout, boot-start supported).
- Open **Diagnostics** (or **Settings**) on Android and tap **Fix** / **Configure** to allow unrestricted battery usage so background sync keeps working with the screen off.

## Security & Architecture Highlights
- Mutual TLS with pure-Dart ECDSA `secp256r1` self-signed certificates (SHA-256 fingerprint pinned on both peers; private key encrypted via Windows DPAPI on PC and app-private sandbox on Android).
- Identity re-verified **inside** TLS (JSON claims must match presented cert fingerprint), downgrade guard, rate-limited incoming connections, and visible rejected-attempt log.
- Dual-channel transport: `control` (`TCP_NODELAY`, single-write length-prefixed JSON frames) and `bulk` (dedicated TLS connection for files so transfers never stall notes/clipboard).
- Telemetry reports **p50 / p95 / p99 / max** percentiles in **Diagnostics**.

## Development Commands
```powershell
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```
