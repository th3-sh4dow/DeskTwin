# Security Policy

## Cryptographic & Privacy Model
DeskTwin is designed around **local-first, zero-cloud** trust:
- **Device Identity:** Each device generates a long-lived ECDSA `secp256r1` self-signed certificate; its SHA-256 DER fingerprint is the `deviceId`.
- **Mutual TLS 1.3 Proof:** Direct LAN & USB connections run over TLS 1.3 with SHA-256 certificate pinning and an ECDSA-SHA256 challenge signature bound to the server certificate fingerprint.
- **Zero-Knowledge Blind Relay:** When direct P2P/LAN is blocked (campus/hostel Wi-Fi, CGNAT, or 4G/5G), traffic is encrypted end-to-end with `AES-256-CTR + HMAC-SHA256` (Encrypt-then-MAC) before leaving the device. The Cloudflare Durable Object relay has zero keys, zero logs, and zero storage.
- **Key Storage:** Private keys and relay secrets are protected using Windows DPAPI (`crypt32.dll`) on Windows and app-private sandboxed storage on Android.
- **Remote Control Opt-In:** PC remote control can be disabled in Settings; Phone touch injection requires explicit user opt-in in Android **Accessibility Settings** and Android **MediaProjection** consent.

## Reporting a Vulnerability
If you discover a security issue, **please do not open a public GitHub issue with exploit details**.
Instead, use GitHub's **Private Vulnerability Reporting** ("Security → Advisories → Report a vulnerability") or contact the maintainer directly.
