<p align="center">
  <img src="docs/desktwin_banner.jpg" alt="DeskTwin — One Desk. Every Device." width="760" />
</p>

# DeskTwin (PcSync)

Local-first, zero-cloud **Windows ↔ Android** sync, file beaming, and remote-control app + optional **zero-knowledge Cloudflare Blind Relay** fallback for restricted hostel/campus Wi-Fi and 4G/5G remote access.

## Repository Structure
- [`bickysync/`](bickysync/) — Flutter app (Windows desktop + Android)
  - Raw **TLS-TCP** dual-channel transport (`control` with `TCP_NODELAY` + dedicated `bulk` channel)
  - Pure-Dart ECDSA `secp256r1` self-signed certs + SHA-256 pinning + Windows DPAPI key store (`crypt32.dll` via `dart:ffi`)
  - **Discovery & transport ladder:** **USB Wired Turbo** (`adb forward`/`reverse`, `<1 ms` RTT) → remembered LAN/Tailscale IP → multi-interface UDP multicast/broadcast → QR code / 6-char Relay pair code → manual IP
  - **Mutual identity inside TLS 1.3:** ECDSA `SHA-256` challenge-response bound to server certificate fingerprint
  - **Zero-knowledge Cloudflare Relay fallback:** `AES-256-CTR + HMAC-SHA256` (Encrypt-then-MAC) over `wss://` port 443 (`256 KiB` chunks on Relay, `512 KiB` on LAN Direct/USB) with automatic upgrade back to Direct LAN/USB
  - **Remote Control & Screen Monitoring (v3.0.0):**
    - **Phone → PC:** Native Win32 GDI+ JPEG capture + `SendInput` (mouse, trackpad mode, drag, right-click, scroll, Unicode text, hotkeys)
    - **PC → Phone:** Android `MediaProjection` (`ScreenCaptureService`) + optional `AccessibilityService` (`BickySyncRemoteService`) with live resolution/quality switching
    - **Adaptive Quality:** USB Wired Turbo automatically unlocks HD / Full-HD (`1600–1920px` Q82–90 for PC, native `720–1080px` Q82–90 for phone, up to 24 FPS)
  - **Files:** drag-and-drop (Windows), file picker, SHA-256 verification, 1-tap **Open** + **Open folder**, native heads-up notifications (Android `FileProvider`) & Windows Toast notifications
  - **Notes:** Drift SQLite local-first, HLC + `{epochId, maxOpSeq}` delta catch-up, 20 ms typing coalescing, conflict copy preservation, edit-beats-delete
  - **Clipboard:** ephemeral (not op-logged), Windows auto-push + one-tap send, sensitive content filter
  - **Background & Tray:** Android `specialUse` foreground service + battery exemption check; Windows single-instance mutex, close-to-tray, autostart
- [`relay_cloudflare/`](relay_cloudflare/) — Stateless Cloudflare Worker + Durable Object (`RelayRoom`) zero-knowledge WebSocket blind relay (zero storage, zero logs)
- [`local-sync-final-report.md`](local-sync-final-report.md) — Architecture & latency research report

## Quick Build
```powershell
# Flutter app
cd bickysync
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release

# Cloudflare Blind Relay
cd ..\relay_cloudflare
wrangler login
wrangler deploy
```
