# PcSync (BickySync)

Local-first, zero-cloud **Windows ↔ Android** sync app + optional **zero-knowledge Cloudflare Blind Relay** fallback for restricted hostel/campus Wi-Fi and 4G/5G remote access.

## Repository Structure
- [`bickysync/`](bickysync/) — Flutter app (Windows desktop + Android)
  - Raw **TLS-TCP** dual-channel transport (`control` with `TCP_NODELAY` + dedicated `bulk` channel)
  - Pure-Dart ECDSA `secp256r1` self-signed certs + SHA-256 pinning + Windows DPAPI key store (`crypt32.dll` via `dart:ffi`)
  - **Discovery ladder:** remembered LAN/Tailscale IP → multi-interface UDP multicast/broadcast → QR code / 6-char Relay pair code → manual IP
  - **Zero-knowledge Cloudflare Relay fallback:** `AES-256-CTR + HMAC-SHA256` (Encrypt-then-MAC) over `wss://` port 443 (`256 KiB` chunks on Relay, `512 KiB` on LAN Direct) with automatic upgrade back to Direct LAN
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
