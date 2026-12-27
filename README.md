<div align="center">

<img src="docs/desktwin_banner.jpg" alt="DeskTwin: One desk, every device" width="100%">

# DeskTwin

### One desk. Every device.

**Open-source, local-first Windows ↔ Android sync, file transfer and remote control.**
No account. No cloud drive. Devices connect over USB or your own network.
DeskTwin automatically falls back to an end-to-end encrypted relay when a direct
connection fails. You can disable it.

[![Latest release](https://img.shields.io/github/v/release/th3-sh4dow/DeskTwin?label=Release)](https://github.com/th3-sh4dow/DeskTwin/releases/latest)
[![CI](https://github.com/th3-sh4dow/DeskTwin/actions/workflows/ci.yml/badge.svg)](https://github.com/th3-sh4dow/DeskTwin/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Windows 10/11 64-bit](https://img.shields.io/badge/Windows-10%2F11%2064--bit-0078D4)](#windows)
[![Android 7.0+](https://img.shields.io/badge/Android-7.0%2B-3DDC84)](#android)
[![Built with Flutter](https://img.shields.io/badge/Built%20with-Flutter-02569B?logo=flutter)](https://flutter.dev)

**[Download](https://github.com/th3-sh4dow/DeskTwin/releases/latest)** ·
**[Build it yourself](#build-it-yourself)** ·
**[How it works](#how-it-works)** ·
**[Security](#security)**

</div>

---

## Why DeskTwin?

Your phone and PC share a desk, yet moving a file between them often means a cloud upload,
an email to yourself or a cable and a file manager. DeskTwin treats them as one workspace:

- **Send files** both ways, with SHA-256 verification. Drag-and-drop is available on Windows; Android uses the file picker.
- **Sync notes and clipboard**, local-first.
- **Control either screen from the other.**
- **Use it on restrictive networks** through USB or the relay fallback.
- **No account, MIT-licensed.** Pair with a QR code or a 6-character code.

## Features

| Feature | Details |
|---|---|
| USB Wired Turbo | Low-latency cable connection through `adb forward`/`reverse` |
| Direct LAN | TLS 1.3 over your own network, with separate control and bulk channels |
| Relay fallback | Automatic by default; can be disabled |
| File transfer | File picker, drag-and-drop on Windows, SHA-256 verification |
| Notes sync | Local-first Drift/SQLite; conflicting edits are kept as copies |
| Clipboard sync | Not written to the sync log. A sensitive-content filter reduces, but does not remove, the risk of syncing passwords |
| Phone → PC control | Live screen, mouse/trackpad, scrolling, text and hotkeys |
| PC → Phone control | Live screen via `MediaProjection` after consent, with optional touch control through an Accessibility service |
| Background use | Windows tray app with autostart; Android foreground service |

## Requirements

- **Windows:** Windows 10 or 11, 64-bit
- **Android:** Android 7.0 (API 24) or later
- **Connection:** the same network for Direct LAN, a USB cable and USB debugging for Wired Turbo,
  or internet access on both devices for the relay
- No account or sign-up

## Install

Download from [GitHub Releases](https://github.com/th3-sh4dow/DeskTwin/releases/latest).
Download only from this repository's Releases page. If a release publishes a SHA-256 checksum, compare it before installing.

### Windows

1. Download the Windows installer (`.exe`) from the latest release and run it.
2. The installer is unsigned. If SmartScreen appears, check that the file came from this
   repository, then choose **More info → Run anyway**.
3. Follow the installer. You can keep the desktop shortcut and tray autostart enabled.
4. If Windows Firewall asks, allow DeskTwin on **private networks** only.

### Android

1. Download the Android APK from the latest release and open it.
2. Allow installs from your browser or file manager if asked
   (on Android 7, this is the **Unknown sources** setting).
   Play Protect may also show a warning.

> **Signing status:** the current release APK is debug-signed. A proper release keystore is
> planned; switching signing keys later will require uninstalling the debug-signed build first.

To install from a PC instead, enable USB debugging on the phone, save the APK on the PC and run:

```bash
adb install -r <apk-file>
```

ADB is not bundled with DeskTwin; install Android SDK Platform Tools separately if needed.
This does not grant runtime permissions in advance; DeskTwin asks for them in context.

### Permissions

| Prompt or setting | Why | Required? |
|---|---|---|
| Camera | Scan the pairing QR code | Only for QR pairing |
| Notifications (Android 13+) | Connection status and file alerts | Recommended |
| Screen capture consent | Show the phone screen on the PC | Only for PC → Phone control |
| Accessibility service | Perform touches sent from the PC | Optional |
| Battery optimisation exemption | Reduce background disconnections | Recommended |
| USB debugging | ADB install and Wired Turbo | Only for those features |

For touch control, enable **Settings → Accessibility → Installed apps → DeskTwin**
(menu names vary by phone). On Android 13+, a sideloaded app may be blocked.
After trying to enable it, open **App info → ⋮ → Allow restricted settings**, then try again.

## Pairing

Open DeskTwin on both devices, then open **Pair** on Windows.

| Method | Direct connection (USB or LAN) | Relay | Use when |
|---|---|---|---|
| **QR code** (recommended) | Yes | Yes | The phone can scan the screen |
| **6-character code** | Yes | Yes | You cannot scan. The code is randomly generated and expires quickly if unused |

1. Scan the QR code on Android, or enter the 6-character code.
2. Compare the verification string shown on both devices.
3. Confirm only if they match. Otherwise cancel.

Do not share or screenshot your QR code, pairing code or verification string.
If you paired with an earlier build, remove the pairing on both devices and pair again.

## Build it yourself

DeskTwin is one Flutter codebase (`bickysync/`) targeting Windows and Android,
plus a Cloudflare Worker relay (`relay_cloudflare/`).

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) with Dart `^3.9.2`
  (run `flutter doctor` and resolve anything it flags)
- **For the Windows build:** Visual Studio 2022 with the
  **"Desktop development with C++"** workload, on a Windows machine
- **For the Android build:** Android Studio / Android SDK with command-line
  tools, a compatible JDK, and accepted SDK licences (`flutter doctor
  --android-licenses`)
- **For self-hosting the relay:** Node.js and a Cloudflare account with
  [Wrangler](https://developers.cloudflare.com/workers/wrangler/install-and-update/)

### Clone and set up

```bash
git clone https://github.com/th3-sh4dow/DeskTwin.git
cd DeskTwin/bickysync
flutter pub get
dart run build_runner build
```

### Run in development

```bash
flutter run -d windows   # Windows desktop
flutter run              # connected Android device/emulator
```

### Verify before you ship

```bash
flutter analyze
flutter test
```

### Release builds

```powershell
# Windows (run on Windows)
flutter build windows --release
# Output folder: build\windows\x64\runner\Release\
```

The Windows release output is a folder containing the `.exe` plus its DLLs and
data files — distribute the whole folder (or an installer built from it), not
the `.exe` alone. A self-built Windows binary is unsigned unless you sign it
with your own code-signing certificate, so SmartScreen may warn on other PCs.

```bash
# Android APK
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

For a distributable Android build, configure your own release signing
(keystore + `key.properties`, kept out of version control) before building.
Without a release signing configuration, Flutter falls back to debug signing,
which is not suitable for distribution or updates. Keep your keystore backed
up: Android requires the same signing key for app updates.

### Relay (automatic fallback)

The default relay is a Cloudflare Worker operated by the project maintainer. Paired devices
use it automatically when a direct connection fails.

**To disable it:** clear the Relay Worker URL in **Settings → Cloud relay fallback** and save.

To run your own:

```bash
cd relay_cloudflare
wrangler login
wrangler deploy
```

Then enter your Worker URL in the same setting. Whoever operates a relay can observe
connection metadata (see [Security](#security)), so self-hosting also moves that metadata
visibility to your own account.

## How it works

DeskTwin tries direct connections first.

```mermaid
flowchart TD
    S[Connect] --> U{USB available?}
    U -->|Yes| W[USB Wired Turbo]
    U -->|No| L{Direct network path?}
    L -->|Yes| T[Direct LAN or Tailscale, TLS 1.3]
    L -->|No| Q{Relay URL set?}
    Q -->|Yes| R[Relay, end-to-end encrypted]
    Q -->|No| X[No connection]
```

**Order:** USB → remembered LAN/Tailscale IP → UDP discovery → manual IP → relay.
The relay is used automatically when a relay URL is set.

**Transport:** raw TLS-TCP with two channels — a `control` channel with
`TCP_NODELAY` for input/clipboard/notes, and a dedicated `bulk` channel for
files and screen frames, so a large transfer is less likely to delay control
traffic.

**Remote control:** Phone → PC uses native Win32 GDI+ JPEG capture + `SendInput`
(mouse, trackpad mode, drag, right-click, scroll, Unicode text, hotkeys).
PC → Phone uses Android `MediaProjection` screen capture, with your consent,
plus an optional `AccessibilityService` for touch. Available quality settings
depend on the transport; USB generally supports the higher settings
(1600–1920 px, up to 24 FPS).

**Notes:** local-first Drift/SQLite with hybrid logical clocks and delta
catch-up. Conflicts keep a preserved copy rather than silently overwriting.

**Clipboard:** designed to be ephemeral and kept out of the sync op-log, with a
best-effort sensitive-content filter. Treat the filter as a safety net, not a
guarantee — review clipboard contents before sending.

## Security

- **Device identity:** each device has its own ECDSA `secp256r1` key pair and a self-signed
  certificate; the device ID is the SHA-256 fingerprint of that certificate.
- **Private key storage:** on Windows, protected with DPAPI (bound to the current Windows user).
  On Android, the key is **stored unencrypted** in the app's private storage — this is not the
  Android Keystore. Root access, a compromised device or a full app-data backup could expose it.
- **First pairing:** compare the short authentication string (SAS, derived from both devices'
  certificate fingerprints) on both devices before confirming. This check protects against
  interception only if you actually compare it; cancel if they do not match.
- **Direct connections:** TLS 1.3, certificate pinning by SHA-256 fingerprint, and
  ECDSA challenge-response authentication bound to the server certificate fingerprint.
- **Relay:** QR pairing passes a fresh 32-byte random key inside the QR payload. The
  6-character pairing code is randomly generated, expires quickly if unused and changes
  frequently, so it only needs to stay secret for that short window; do not share it.
  Payloads are end-to-end encrypted with AES-256-CTR and HMAC-SHA256
  (Encrypt-then-MAC, fresh random IV per frame) over `wss://`, using separate encryption/MAC
  subkeys; the relay room ID is a SHA-256 hash of the secret. Relay sessions rely on that
  shared secret plus the pinned identities from pairing.
- **Relay visibility:** the operator cannot decrypt payloads but can see connection metadata,
  such as IP addresses, timing and data volume. The Worker is designed to forward ciphertext
  without storing payloads.
- **Default relay and disabling:** unless you change it, the app uses the maintainer's
  Cloudflare Worker (`bickysync-relay.pennywish0101.workers.dev`) automatically a few seconds
  after direct paths fail. Disable it by clearing the Relay Worker URL in
  **Settings → Cloud relay fallback**, or self-host your own (see
  [Relay](#relay-automatic-fallback)).
- **File integrity:** received files are checked with SHA-256.
- **Install integrity:** the Windows installer is unsigned and the Android APK is distributed
  outside Google Play. Download only from this repository's Releases page, and verify any
  published checksum.

This project has not had an independent security audit.
Report vulnerabilities privately: see [SECURITY.md](SECURITY.md).
Do not open a public issue for security bugs.

## Repository structure

```text
DeskTwin/
├── bickysync/            # Flutter app — Windows desktop + Android (single codebase)
│   ├── lib/              #   Dart source: transport, sync, remote control, UI
│   ├── android/          #   Android platform code (services, capture, accessibility)
│   └── windows/          #   Windows platform code (tray, autostart, capture, input)
├── relay_cloudflare/     # Cloudflare Worker + Durable Object relay
├── docs/                 # Banner and icon
├── local-sync-final-report.md   # Architecture & latency research report
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE               # MIT
```

## Troubleshooting

| Problem | Fix |
|---|---|
| Devices don't find each other on Wi-Fi | The network may block device-to-device traffic. Use USB or the relay fallback. |
| Pairing code expired | Codes expire quickly if unused. Generate a fresh code and enter it promptly. |
| Relay does not connect | Check that both devices are paired, online and use the same relay URL. |
| Windows SmartScreen blocks the installer | The installer is not code-signed yet. Verify you downloaded it from this repo's Releases (and any published checksum), then **More info → Run anyway** — or build from source. |
| Android won't install the APK | Allow installs from the app that opened it. A copy signed with a different key cannot update an existing install; uninstall first (this may erase app data). |
| Connection drops when the phone screen is off | Grant DeskTwin the battery-optimization exemption and keep its foreground-service notification enabled. |
| PC → Phone touch control does nothing | Enable **Settings → Accessibility → Installed apps → DeskTwin** on the phone, and confirm screen-capture consent was granted for the session. |
| Remote control quality is low | Quality settings depend on the transport. Plug in USB for Wired Turbo to use the higher settings. |

## Roadmap

- [ ] Signed Windows installer (remove SmartScreen friction)
- [ ] F-Droid / Obtainium distribution for Android
- [ ] Linux desktop build
- [ ] Notification mirroring (phone → PC)
- [ ] Two-way drag-and-drop file transfer

*(Roadmap items are intentions, not promises or dates. Vote with 👍 on issues, or open one.)*

## Contributing

Contributions are welcome — bug reports, device/network test results, docs, and code.
Please read [CONTRIBUTING.md](CONTRIBUTING.md) first, and [SECURITY.md](SECURITY.md)
for anything security-sensitive.

If DeskTwin saves you a trip to a cloud drive, a ⭐ helps other people find it.

## License

Licensed under the [MIT License](LICENSE) — free to use, modify, and distribute,
including commercially, with attribution.

---

<div align="center">

**DeskTwin** — built by [th3-sh4dow](https://github.com/th3-sh4dow) · One desk. Every device.

</div>
