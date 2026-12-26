# Local-First Synchronised Flutter App — Final Consolidated Report

**For:** Bicky · **Date:** 21 December 2026 · **Scope:** PC (Windows) ↔ Android phone, no cloud server, millisecond sync on local Wi-Fi, auto-discovery with no IP typing, offline-capable, private, highly optimised.

**Sources consolidated:** base report `local-sync-flutter-2026-12-21.md` + deep-research notes angles 1–4 (`local-sync-deep/notes.md`): (1) latency-budget physics, (2) discovery deep dive, (3) reference source architecture (LocalSend / KDE Connect / Syncthing), (4) Android background + battery. Where the deep research corrected the base report, the correction wins and is flagged **[CORRECTION]**.

**Honest gaps:** deep angles 5–10 were scheduled but not yet run when this report was compiled — Windows platform detail, Flutter performance/isolates/FFI, data-layer schema detail, pairing/security protocol design, battery/radio maths, and the final decision log. Those sections below use only base-report + angles 1–4 material and are marked **[GAP]** where a decision still needs its deep pass or a prototype measurement. Nothing in this report is invented beyond the notes.

---

## 1. Verdict

Yes — Flutter is the right choice, and yes, fully local is possible. One codebase for Android + Windows, native-compiled, identical UI. But the architecture is **not** "PC is the server": both devices are equal peers, each running a small server and a client, exactly as LocalSend proves in production (Flutter, six platforms).

Steal from three reference apps, each for a different layer — they are not interchangeable:

| Layer | Copy from | Why |
|---|---|---|
| Discovery + file transfer flow | **LocalSend** (protocol v2.2) | UDP multicast announce/register, prepare→token→parallel upload, SHA-256 verify |
| Pairing, trust, always-on link | **KDE Connect** (protocol v8) | Pair once, pin self-signed cert, identity re-verified inside TLS, persistent link, capability negotiation |
| Data merge / catch-up | **Syncthing** (BEP v1), scaled down | `{epoch, sequence}` checkpoint delta exchange, version-based conflict detection, preserved conflict loser |

**[CORRECTION]** Do **not** copy LocalSend's trust model. It has no pairing by default — optional PIN + per-session tokens; its fingerprint only *identifies*, it does not *authenticate*. In register/prepare payloads the fingerprint field is explicitly "ignored in HTTPS mode" — identity must come from the actual TLS certificate presented, never from a JSON claim. Any implementation trusting the JSON fingerprint is spoofable by any device on the LAN. This is the single most important security lesson in the research.

**Honest product claim** (from the latency research): **"Instant when both devices are awake; under a second from pocket; never waits for a server."** Flat "millisecond sync" without the state qualifier would be surface-level — Wi-Fi power-save, not our code, sets the screen-off floor.

---

## 2. Architecture

```
┌─────────────────────────────┐         ┌─────────────────────────────┐
│  Windows app (Flutter)      │         │  Android app (Flutter)      │
│                             │         │                             │
│  UI (Riverpod)              │         │  UI (Riverpod)              │
│  Local DB (Drift/SQLite)    │         │  Local DB (Drift/SQLite)    │
│  Sync engine (op-log)       │◄───────►│  Sync engine (op-log)       │
│  TLS-TCP server + client    │  LAN /  │  TLS-TCP server + client    │
│  UDP announce + mDNS        │ Tailscale│  UDP announce + mDNS       │
│  Tray + autostart           │         │  Foreground service         │
└─────────────────────────────┘         └─────────────────────────────┘
        No cloud. No account. Data never leaves the Wi-Fi.
        Optional: Tailscale makes the same code work outside home.
```

### Five design rules (this is what makes it feel smooth)

1. **Local DB is the truth; UI never waits for network.** Every edit writes to Drift first; UI updates instantly from a Drift stream. Sync is a background side-effect.
2. **Every device is both server and client.** Whoever sees the peer first connects; no "PC must be on first" ordering problem. Exactly one sync session per peer — a second connection attempt gets a defined rejection (LocalSend's `409 Blocked by another session` rule), not a race.
3. **One persistent connection, not polling.** Connection stays open; messages are tiny ops. This is how you get milliseconds instead of seconds.
4. **Sync operations, not whole state.** Each change is an immutable, idempotent op. On reconnect, peers exchange checkpoints and stream only missing ops, in sequence order (Syncthing delta-index pattern, §6).
5. **Pair once, trust forever.** First connection needs explicit approval with a verification code shown on both screens. After that, pinned-key recognition reconnects automatically with zero taps.

### Service ownership

The sync engine is a long-lived service, never owned by the UI: Android foreground service isolate / Windows tray process. UI subscribes to DB streams and is a client of the engine. KDE Connect's daemon-owns-connectivity model is the reference. On Android this is forced anyway: `flutter_background_service` runs its entry point in a **separate Dart isolate** with no shared memory or Riverpod state, message-passing only — architect for that from day one.

---

## 3. Stack (exact packages)

Versions from Dec 2026 pub.dev listings in the notes; run `flutter pub add <pkg>` at build time to pin then-latest compatible, commit `pubspec.lock`.

| Job | Package | Version | Notes |
|---|---|---|---|
| State / DI | `flutter_riverpod` | ^3.5.0 | Reactive UI from DB streams |
| Discovery (mDNS, secondary) | `bonsoir` | ^5.1.11 | Least-bad Flutter mDNS; Windows path must be measured on Bicky's PC before trusting |
| Discovery (primary) | raw `dart:io` `RawDatagramSocket` | — | Custom UDP announcement, no plugin risk (§5) |
| Transport | `dart:io` `ServerSocket`/`SecureServerSocket` + length-prefixed frames | — | **[CORRECTION]** see §4 — WebSocket cannot set `TCP_NODELAY` |
| Transport (prototype alternative) | `shelf` + `shelf_web_socket` / `web_socket_channel` | ^1.4.3 / ^3.0.0 | Only as the A/B measurement arm |
| Local DB | `drift` + `sqlite3_flutter_libs` + `path_provider` | ^2.21.0+ | Type-safe SQLite, reactive streams, migrations. Dev: `drift_dev`, `build_runner` |
| Identity / crypto | `cryptography` | latest | Ed25519/X25519 keypair per device |
| Secure storage | `flutter_secure_storage` | latest | Private key / pinned peers (Android Keystore, Windows DPAPI) |
| QR pairing | `qr_flutter` + `mobile_scanner` | latest | PC shows QR, phone scans |
| Android background | `flutter_background_service` ^5.0.7 **or** `flutter_foreground_task` **or** thin native Kotlin service | — | Must support `specialUse` FGS type (§8); verify before committing |
| Windows tray/window/autostart | `tray_manager` ^0.9.2, `window_manager` ^0.7.2, `launch_at_startup` ^0.6.0 | | Close-to-tray, single-instance |
| Connectivity | `connectivity_plus` | ^6.1.2 | Trigger reconnect on Wi-Fi change |
| IDs | `uuid` | latest | opId / entityId |
| Files (later) | `file_picker`, `watcher` | latest | Pick + watch folder changes |

**Deliberately NOT in v1:** Firebase, Supabase, PowerSync (all need a backend — violates the no-server rule), Isar (maintenance risk), Hive (weak for relational sync data), WebRTC (needs a signalling server; unsolved on pure LAN), Bluetooth/Wi-Fi Direct (pairing friction, slow/flaky on Windows), QUIC (genuinely better physics, but `dart:io` has no QUIC — not even HTTP/2; Flutter QUIC means native FFI client-only stacks with no server story. Revisit only if a Rust core is adopted for other reasons).

**CRDT decision:** v1 = op-log + Hybrid Logical Clock (HLC) + last-write-wins per field. Simple, deterministic, handles notes/tasks/clipboard. Later, only if collaborative rich-text editing is needed: `crdt_lf` (Fugue text algorithm, Drift/Hive adapters, `crdt_socket_sync`) or `flutter_crdt_sync_kit` (op-log + HLC + LWW/OR-Set). Do not pay CRDT complexity before transport works.

**Rust core:** LocalSend moved its network core to Rust (via `flutter_rust_bridge`, in isolates) *after* proving the product in Dart. For v1 (tiny ops, 2 devices) pure Dart is enough. The Rust door stays open if file throughput ever demands it. **[GAP]** Full FFI/isolate performance analysis was angle 6, not yet run.

---

## 4. Latency budget — the honest physics

### 4.1 [CORRECTION] `TCP_NODELAY` is not reachable through WebSocket

The base report said "set `TCP_NODELAY`… difference between 5 ms and 45 ms." True for a raw `dart:io` `Socket` — but `dart:io` `WebSocket`, `web_socket_channel`, and `shelf_web_socket` **do not expose the underlying TCP socket**, so there is no `setOption` call to make. A client-side workaround exists (`HttpClient.connectionFactory` creating the socket yourself), but whether it works for `wss://` is **unverified — must be tested in the prototype, not assumed**. Server side has no equivalent hook through `HttpServer`.

**Decision:** prototype both transports behind one interface and measure:
- **(a)** WebSocket as in the base report.
- **(b)** Raw TLS-TCP with 4-byte length-prefixed frames (~30 lines). Removes the HTTP-upgrade round trip on reconnect, gives full socket-option control. WebSocket's gifts (browser compatibility, proxy traversal, framing) are worth little between two native apps on a private LAN; its framing overhead is only 2–14 bytes/message, so the choice is about control, not bytes. KDE Connect made exactly this choice (raw TLS-TCP); LocalSend chose HTTP because it is request/response file transfer, not a persistent link.

### 4.2 Nagle × delayed ACK: when the 40–200 ms stall happens

Nagle holds a small write while earlier data is unacknowledged; the receiver's delayed ACK holds the ACK hoping to piggyback. Pathological pattern is **write–write–read**. Linux/Android delayed-ACK floor is 40 ms (max 200 ms); **Windows delays ACKs up to 200 ms**. Measured loopback: ~41–44 ms median with Nagle vs 0.02–0.04 ms with `TCP_NODELAY`.

For our traffic: a **single** small op on an idle connection is *not* delayed — nothing is unacknowledged yet. Triggers are rapid typing (ops <1 RTT apart), an `ack` immediately followed by a reply op, header/payload split into two writes, ping/pong interleaved with ops. Worst direction is **phone → PC** (Android Nagle + Windows 200 ms delayed ACK).

Mitigations that work even without socket access: one logical message = one `add()` call; coalesce typing ops over a 16–33 ms window (imperceptible, cuts radio wakeups); never send a bare `ack` per op — ack by checkpoint, piggybacked or every N ops / 250 ms. Registry tweaks (`TcpAckFrequency=1`) are **not** a product strategy (admin rights, machine-wide, Microsoft cautions against). Socket-level `TCP_NODELAY` in our own code is the supported route — another point for raw TLS-TCP.

### 4.3 Wi-Fi is the real floor, and it is state-dependent

- **Awake, good signal, 5 GHz:** unicast RTT via one AP is single-digit to low-tens of ms. This is the base report's "5–30 ms" — real, but the *best* case, not the day's median.
- **Multicast/broadcast waits for DTIM.** APs deliver group traffic only after a DTIM beacon; beacon interval ~102.4 ms, DTIM period commonly 1–3, so discovery announcements can wait ~100–300 ms (500 ms at DTIM 5). Discovery *cannot* be millisecond-fast via multicast and does not need to be — remembered-IP unicast is the fast path. Android may skip DTIM beacons screen-off, dropping group frames entirely — announcements must be repeated, never sent once.
- **Unicast to a sleeping phone is buffered too.** 802.11 power save: AP holds frames, signals via TIM; station wakes on its listen interval. Screen-off PC→phone push can quantise to ~100 ms steps even with a "live" connection. This, not Nagle, is likely the dominant p99 term for background sync.
- **Android low-latency Wi-Fi lock does not fix background.** `WIFI_MODE_FULL_LOW_LATENCY` disables power save only while foreground + screen on + OEM support. Use opportunistically while the app is open; never design around it for screen-off; never hold permanently.
- Calibration: a 2026 field report on Pixel 8 measured steady 6–10 ms RTT screen-off idle without a lock — an active flow keeps the radio responsive; the bad case is *idle-then-one-packet*, exactly our clipboard/note push. Heartbeat cadence partly trades battery to keep the radio warm.

### 4.4 Bufferbloat and head-of-line blocking

Idle ping is marketing; working latency is what the user feels. Oversized AP queues add hundreds of ms under load (100-packet buffer at 10 Mbps = 120 ms pure queueing; Wi-Fi testbeds show several hundred ms with FIFO, cut by an order of magnitude with FQ-CoDel AQM). We cannot control the campus AP. We can control our own contribution:

- **Two connections per peer:** `control` (ops, clipboard, ping — small, `tcpNoDelay`) and `bulk` (files, catch-up batches — Nagle on, chunked, rate-limited). One TCP connection carrying both guarantees head-of-line blocking: one queued bulk segment stalls every op behind it. KDE Connect does the same split (payload over auxiliary TCP connections). This emulates QUIC's per-stream isolation with 1990s technology.
- Chunk bulk at 64–256 KiB with application-level pacing so our own app never fills the AP queue and destroys its own control latency.
- DSCP/WMM priority marking: possible later experiment; many APs ignore/remap it. Not a v1 dependency.

### 4.5 Connection setup and heartbeat

Reconnect on LAN: TCP 1 RTT + TLS 1.3 1 RTT + WebSocket upgrade 1 RTT (if kept) + `hello`/checkpoint 1 RTT ≈ 20–120 ms to "live" at 5–30 ms RTT. Prefer TLS 1.3, accept 1.2 (matters little on LAN, a lot via Tailscale DERP). 0-RTT resumption: skip (replay risk for one LAN RTT).

Heartbeat is a battery decision disguised as reliability: every ping wakes the phone radio. `IOWebSocketChannel`'s strict pong deadline will false-positive on a dozing phone. Use app-level ping ~25 s, declare dead after ~75 s silence, treat *any* inbound frame as proof of life. On LAN there is no NAT timeout; enemies are AP idle-client eviction, DHCP/IP change, PC sleep. ~1-minute detection is fine if reconnect triggers (announcement, connectivity change, app resume) are instant — those give the "it just reconnects" feel.

### 4.6 Budget table (validate by measurement, §10)

One-way op delivery, small op, persistent connection:

| Scenario | Expected one-way | Dominant term |
|---|---|---|
| Both awake, 5 GHz, idle network | 3–15 ms | Wi-Fi MAC contention, 2 air hops via AP |
| Both awake, 2.4 GHz / weak signal / retries | 10–60 ms, spiky | Retransmissions, rate fallback |
| Phone screen off, idle 10+ min, PC→phone | 50–300 ms | 802.11 power-save buffering, beacon/DTIM quantisation |
| Rapid typing, Nagle stall triggered | +40 ms (→phone) / up to +200 ms (→PC) | Nagle × delayed ACK |
| Bulk transfer saturating AP, single connection | +100s of ms on ops | Bufferbloat + TCP head-of-line |
| Same, control/bulk split + pacing | back to awake row | — |
| Reconnect after Wi-Fi toggle (remembered IP) | 0.2–2 s to live | DHCP/association, then 3–4 RTT handshake |
| Discovery of unknown peer via multicast | 0.1–1 s typical, seconds worst | DTIM buffering, dropped group frames |


---

## 5. Discovery — a ladder, not a protocol choice

**[CORRECTION]** The base report proposed "UDP multicast primary, mDNS secondary, remembered IP fallback." Evidence supports the ladder but reverses the practical order for a *paired* two-device app:

1. **Remembered unicast address first** (last LAN IP, then Tailscale IP/name). Unicast avoids DTIM buffering, multicast filtering, and IGMP-snooping pruning entirely. Only path that can feel instant.
2. **Custom UDP announcement** (multicast *and* directed broadcast) — for a paired peer whose IP changed, and first-time pairing.
3. **mDNS/DNS-SD** as an additional standards channel — some enterprise WLANs allow-list mDNS while blocking unknown multicast, and vice versa. Neither dominates.
4. **Subnet scan / manual IP / QR-with-IP** as user-triggered last resorts.
5. **Tailscale address** when the LAN forbids peer traffic (§5.4).

No single mechanism survives home router + hostel/campus WLAN + phone hotspot + college lab. Requirement: run several cheap mechanisms concurrently, race them, diagnose which rung failed.

### 5.1 Custom UDP announcement design

LocalSend: JSON to multicast `224.0.0.167:53317` (group inside `224.0.0.0/24` because some Android devices reject other groups), replies via `POST /register`; replies only to `announce:true` (prevents announcement storms — adopt). KDE Connect: UDP broadcast identity on 1716, TCP connect-back, actual TCP port announced in the packet (survives port collisions — our announcement must carry the real port too). Newer KDE work adds mDNS as a second channel precisely because broadcast is dropped on corporate/university Wi-Fi — independent confirmation of the ladder.

Our design:
- **Three destinations:** our multicast group (224.0.0.x link-local), subnet directed broadcast, limited broadcast `255.255.255.255`. Different APs filter differently; cost is two extra tiny packets. Dart `RawDatagramSocket` supports `joinMulticast`, `broadcastEnabled`, `multicastHops` (set 1), `multicastLoopback`.
- **Join on every relevant interface** (Wi-Fi + Ethernet + virtual adapters: VMware/VirtualBox/Tailscale/WireGuard). Enumerate `NetworkInterface.list()`, join/send per interface, record which interface a peer was heard on. Single default-route socket = classic "works at home, fails with VPN on" bug.
- **Cadence:** burst on start/resume/network-change (t = 0, 0.3, 1, 2, 4 s — repeated because DTIM/power-save drops individual frames), slow to 15–30 s while searching, stop/stretch to minutes once connected (listener stays up; announcing is the radio-waking part). KDE Connect's daemon does exactly this.
- **Payload minimal:** `{v, deviceIdHash, name, type, tcpPort, protoVersion, nonce, announce}`, well under ~512 bytes. KDE Connect's >1,280-byte identity packet fragments on Tailscale's MTU and can vanish — small announcements survive tunnels and odd MTUs.
- **Reply unicast, connect unicast.** Discovery's job ends when we have a candidate IP+port.
- **Simultaneous-connect tiebreak:** both sides may dial at once. Deterministic rule (lower deviceId dials, higher listens; or first completed handshake wins, loser closes) must be in the protocol spec from day one.

### 5.2 mDNS/DNS-SD and platform reality

mDNS (RFC 6762): DNS-format over UDP multicast `224.0.0.251` / `FF02::FB`, port 5353, link-local only. DNS-SD (RFC 6763) adds service browsing (`_bickysync._tcp.local`), SRV host+port, TXT metadata. Free benefits *only* with a real mDNS stack: continuous queries, conflict renaming, goodbye packets. Costs: TXT is plaintext to the whole link; service names must obey RFC 6335 (≤15 chars) or some stacks reject them; enterprise WLANs rate-limit/suppress mDNS. **mDNS is discovery only** — it does not authenticate. Every discovery result is an untrusted hint; the pinned-key handshake makes it true.

**Android traps the base report missed:**
- **MulticastLock is version-dependent.** Pre-Android-13-T-extensions-7, apps must hold `WifiManager.MulticastLock` to receive mDNS even in foreground; newer versions manage it for foreground apps. Rule: acquire during active discovery/pairing on all versions, release when connected/idle, never hold permanently in background (defeats power-save filtering, costs battery).
- **Legacy `resolveService` serialisation** (Android 11–13): effectively one resolve in flight per process; concurrent resolves fail `FAILURE_ALREADY_ACTIVE`, must queue with backoff. Prefer `registerServiceInfoCallback` where available.
- **Android 17 local-network permission (new, important).** Apps *targeting* API 37+ need runtime permission `ACCESS_LOCAL_NETWORK` for *all* local-network traffic (TCP, UDP uni/multi/broadcast, raw mDNS, `NsdManager`); without it connections fail silently (timeouts/EPERM). Apps targeting ≤36 keep implicit access via `INTERNET`. Consequences: request it in onboarding with plain explanation; detect denial and show a specific fix screen, not generic "not found"; do not declare/request it while targeting ≤36; the system-picker alternative suits one-off choice, not an always-on paired link. Pin this in the test matrix — it is exactly the silent breakage that looks like "discovery is buggy" after a targetSdk bump.

**Windows:** native mDNS is incremental (10 1703 limited DNS-SD, 1903+ resolves `.local`); multi-level names/service browsing may still need Bonjour or a library; group policy can disable it. Practical routes: Win32 DNS-SD API (`DnsServiceBrowse`/`Register`, what `bonsoir`/`nsd` use), bundled user-space mDNS over raw sockets, or skip mDNS on Windows and rely on our UDP announcement. The custom channel must exist regardless; mDNS on Windows is a bonus, never the only channel.

**Flutter packages:** `bonsoir` (NSD + Win32 DNS-SD) is least-bad but its Windows path must be measured on Bicky's actual PC; `nsd` 4.0.4 docs admit "doesn't function 100% on Windows"; `flutter_nsd` is discovery-only (cannot advertise the PC); `multicast_dns` is pure Dart with no OS integration. The custom UDP channel carries the product; mDNS is redundancy.

### 5.3 Campus/hostel WLANs: "same Wi-Fi" proves nothing

Enterprise networks are engineered against exactly our traffic:
- **Client isolation** blocks peer frames entirely, multicast *and* unicast. No discovery trick fixes it; only an overlay (Tailscale) or a different network (phone hotspot, own router) does. The app must detect and say so plainly.
- **Broadcast/multicast filtering:** controllers block all broadcast/multicast except DHCP/ARP/ND, with optional allow-list checkboxes for mDNS/SSDP specifically. mDNS may pass while custom multicast is dropped — or the reverse where UDP/5353 is blocked. Run both channels.
- **Multicast rate limiting/suppression + low basic rates:** group frames sent at lowest basic rate, no ACK/retransmission; discovery becomes intermittent ("appears, disappears, reappears after 30 s").
- **IGMP snooping without a querier:** membership ages out (~260 s default timers); multicast that worked at join silently stops minutes later. Mitigation: re-join/re-announce periodically, never depend on one announcement.
- **VLAN/SSID segmentation:** same SSID ≠ same VLAN/subnet/policy/mDNS scope. Link-local discovery never crosses; remembered-IP unicast might, if routing/ACLs allow — one more reason it is rung 1.
- **Captive portals / 802.1X / NAC** can leave a device with an IP but no peer reachability.

**Product consequence: a discovery diagnostics screen is a feature.** Plain language: my IP/subnet, peer last seen (address, when, via which rung), rungs tried, likely cause class ("this Wi-Fi blocks devices from seeing each other — use Tailscale or your phone hotspot"). Bicky lives on campus/hostel networks; this screen will be used.

### 5.4 Subnet scan, address book, privacy, state machine

- **Subnet scan:** user-triggered only ("Scan network" button), TCP probe to our fixed port, 300–500 ms timeout, bounded concurrency 32–64, only private ranges we are actually on, stop on first paired-peer hit. On a /16 campus network a full scan is 65k probes — restrict to local /24 slice and say so. Aggressive scanning can trip campus IDS/port-scan alarms and get the device quarantined — manual, rate-limited, never a background loop. QR-code-with-IP covers the same failure class with zero scanning and also carries the pairing token — better default escape hatch.
- **Candidate address book per paired peer:** last LAN IPv4, IPv6 (global + link-local with zone id), Tailscale IPv4/MagicDNS name, `.local` hostname — each with last-success timestamp and interface/SSID context. On reconnect, race candidates Happy-Eyeballs style (LAN first, stagger others ~250 ms, first authenticated handshake wins). DHCP churn means remembered IP may later belong to another device — pinned-key handshake makes dialling a wrong device safe; never skip verification because "it's the remembered IP."
- **Discovery privacy:** announcements are plaintext to the whole link; on a hostel network that is a persistent identifier tied to Bicky. Hardening in cost order: (1) generic name ("Sync device") on untrusted networks until pairing; (2) rotating pseudonym `HMAC(pairingSecret, epoch)` so only the paired device recognises it — "invisible to strangers, instantly recognised by my phone"; (3) announce only when searching/pairing; (4) never put content, capability lists, or long-term public keys in announcements/TXT. Announcement format needs a version field + room for an opaque token from v1. **[GAP]** Full design is angle 8 (security), not yet run.
- **State machine:** `idle-connected` (listener up, no announcing) → disconnect/resume/network-change → `searching` (race remembered candidates + announcement burst + mDNS browse) → candidate → `dialling` (authenticated handshake) → success → `idle-connected`; failure → `searching` with backoff (announce 5 s → 15 s → 30 s → 60 s cap; retry on every announcement heard and every network change). Pairing mode is separate, user-entered, time-boxed (~2 min), faster announcing, visible by name. Every transition logged with rung + reason for diagnostics.

### 5.5 Tailscale for outside the house

**Verdict: adopt as the outside-network layer — zero code change.** Install on PC + phone, same account; stable `100.x.x.x` IP + MagicDNS name works on any network. WireGuard-encrypted, direct P2P when NAT allows (few ms overhead), DERP relay fallback (higher latency, still end-to-end encrypted; relay cannot read data; coordination server only exchanges keys). Our app just adds one known address per peer: try LAN IP first (fastest), then Tailscale. Bonus: fixes campus client isolation, since devices meet over the tailnet. Honest limits: Tailscale app must run on both (Android: one VPN slot, conflicts with other VPNs), free personal plan covers 2 devices, third-party coordination (metadata only). Optional for pure-home use; install the day Bicky wants sync from college.

---

## 6. Sync protocol, catch-up, conflicts

### 6.1 Handshake and message types

Transport: TLS (prefer 1.3, accept 1.2), self-signed certs, fingerprint pinned at pairing. Prototype may start plain on LAN for development speed, but pairing identity must be in from day one; add TLS before any real data (clipboard) flows.

**Identity inside TLS (KDE Connect v8 lesson):** plaintext pre-TLS identity is an untrusted hint only; identity is re-exchanged and verified *inside* the encrypted channel, bound to the cert. v8 exists precisely because v7 trusted plaintext identity too much. Do the v8 thing from day one.

`hello` (inside TLS) carries: deviceId, name, protocol version, **capability flags** (`notes.v1`, `clipboard.v1`, `files.v1` — KDE Connect's capability negotiation, so independently-updated phone/PC builds degrade gracefully), checkpoint `{epochId, maxOpSeq}` per data type, and a **downgrade guard**: remember each paired peer's highest seen protocol version; a paired device suddenly speaking older protocol is suspicious — refuse silent downgrade. Also rate-limit connections per peer (KDE Connect refuses a second connection from same IP within ~1 s).

Message types: `hello`, `pair_request` / `pair_accept` / `pair_reject` / `unpair` (**distinct types, never a toggle** — KDE Connect's pair packet doubles as unpair, a documented trap; pair packets timestamped for replay/freshness), `ops` (catch-up batch), `op` (single live op — the millisecond path), `ack` (checkpoint, piggybacked/batched per §4.2), `ping`/`pong`, and later `file_offer`/`file_chunk`/`file_done` on the bulk channel.

Error vocabulary (small, explicit, mapped to specific in-app guidance — never generic "connection failed"): unauthorised / rejected / busy / rate-limited / checksum-mismatch / version-too-old. LocalSend's codes are the model: `401` PIN, `403` rejected/invalid, `409` blocked by another session, `429` too many requests, `422` checksum mismatch.

Unknown-device attempts: Syncthing exchanges Hello before auth completes so the user can see who tried to connect, then drops on auth failure. Steal it — log/show rejected attempts with claimed name. Good UX and intrusion visibility on a shared hostel LAN.

### 6.2 Catch-up: Syncthing delta-index pattern

The most directly reusable idea in the research. Each index item carries a per-device monotonic `sequence`; each index has a random 64-bit `index_id` regenerated on reset. `{index_id, max_sequence}` uniquely identifies a point in the peer's history; on reconnect each side announces what it already has and only higher-sequence items are sent, in increasing order.

**Adopt verbatim:** checkpoint = `{peerEpochId, maxOpSeq}`; stream missing ops in sequence order; advance checkpoint only on contiguous applied ops; **epoch mismatch (DB wiped/reinstalled) → full state exchange** instead of silently missing ops. This epoch piece is what the base report's checkpoint lacked. Explicit max frame size and batch caps (Syncthing: hard message cap, "favour more and smaller messages"; our ops are small JSON, likely no compression — metadata-only decision).

Reconnect state machine: `disconnected → discovering → connecting → handshaking → syncing (catch-up) → live`. Backoff 1 s → 2 s → 5 s → 15 s cap, reset on success. Immediate retry triggers: app resume, Wi-Fi change, announcement from paired peer, user tap. While disconnected, ops queue in Drift — nothing lost, UI keeps working.

### 6.3 Conflicts: no silent data loss, ever

- Per-field HLC (wall clock + counter + deviceId tiebreak) — never raw wall clock (clock skew picks wrong winner). Deterministic tiebreak means both sides converge to the same winner without negotiation.
- Syncthing detects conflicts by version-vector comparison + hash lineage, not timestamps alone; winner by newer mtime, deterministic device-ID tiebreak; **loser preserved** as a conflict copy and propagated; modify-vs-delete → modification wins, file resurrected.
- Our scaled-down version: same-field concurrent edit → HLC winner stays, loser kept as visible conflict copy/history entry on both devices, identical result; **edit beats delete** (note resurrects), matching user expectation. Deletes are tombstone ops, never hard deletes. Every op idempotent (applying twice = applying once) so retries are safe.
- **[GAP]** Tombstone GC, op-log compaction, and schema migration across two independently-updated peers were angle 7 (data layer), not yet run. Capability flags (§6.1) are the known mitigation for version skew.

### 6.4 Files (later phase)

LocalSend's two-phase commit: `prepare-upload` (metadata only: name/size/MIME/optional SHA-256; receiver accepts all/some/none) → `{sessionId, files:{fileId:token}}` → per-file upload, parallel allowed, raw binary → receiver verifies SHA-256, `422` on mismatch. On our bulk channel, chunked 64–256 KiB with pacing (§4.4), so a 500 MB file cannot delay a clipboard op. For folder sync, Syncthing's model (128 KiB–16 MiB blocks, SHA-256 per block, only missing blocks requested, local block copy) is the reference — or literally run Syncthing for folders and our app for notes/clipboard/tasks. Never make LocalSend's browser-receiver trade (plain HTTP because browsers reject self-signed certs) — we have no browser receiver.

---

## 7. Pairing & security

1. Each device generates an identity keypair on first run (Ed25519; self-signed cert with CN == deviceId is KDE Connect's form; Syncthing device ID = SHA-256 of cert). Private key in secure storage (Android Keystore / Windows DPAPI); deviceId = hash of public key/cert.
2. PC shows **QR code**: `{deviceId, publicKey, IPs, port, oneTimeToken}`. Phone scans → connects → both display a **verification code** derived from both certs/keys → user confirms match on both → each pins the other's cert/key as trusted. QR also serves as the discovery escape hatch (§5.4).
3. After pairing: only pinned keys accepted; unknown devices get a pairing prompt and a visible log entry, never silent access. Unpair = delete pinned key, via distinct `unpair` message (§6.1).
4. All traffic TLS-encrypted even on home Wi-Fi (other people/devices share networks; clipboard data is sensitive).
5. No accounts, no telemetry, no cloud — privacy is a feature; say it in the UI.
6. Clipboard-specific: adopt KDE Connect's "skip sensitive clipboard" filter (content Android marks sensitive — password managers). Clipboard sync that leaks OTPs/passwords to the PC is a real harm. Clipboard is an **ephemeral message type, not stored in the op-log by default** (§8.4).

**[GAP]** Noise protocol vs TLS pinning, SAS code length/entropy, replay/idempotency formal analysis, and the full shared-LAN threat model were angle 8, not yet run. Decisions above are the locked-in floor from angles 2–4; angle 8 may refine, not reverse, them.

---

## 8. Android background + battery (where Android fights you)

### 8.1 [CORRECTION] `dataSync` is the wrong foreground-service type

Base report said FGS type `dataSync`. That is now **wrong for an always-on link**, two independent reasons from Android 15 (targetSdk 35):
1. **6-hour ceiling:** `dataSync` (and `mediaProcessing`) FGS may run a total of 6 hours per 24 h in background; at the limit `onTimeout()` fires, service must `stopSelf()` within seconds or crash (`ForegroundServiceDidNotStopInTimeException`); after budget spent, starting another throws `ForegroundServiceStartNotAllowedException` until user opens the app.
2. **No boot start:** `BOOT_COMPLETED` receivers may not launch `dataSync` (also camera/mediaPlayback/phoneCall/mediaProjection/microphone) FGS on Android 15+.

`dataSync` means user-started finite transfer (upload/backup/export); Play review rejects it for fully automatic background work. Our service is indefinite and user-aware (persistent notification) — a textbook FGS, just not `dataSync`.

**Decision: `specialUse`** with honest subtype declaration ("maintains a user-paired, end-to-end encrypted connection to the user's own computer for local synchronisation; user starts/stops it, persistent notification"). No documented timeout, boot start allowed. Comparable always-on apps converged here (BasicSync Syncthing wrapper uses `FOREGROUND_SERVICE_SPECIAL_USE` to run indefinitely). For Bicky's sideloaded build Play review is moot, but platform enforcement applies regardless of channel. `connectedDevice` is the fallback if Play distribution is ever wanted (arguable fit, runtime prerequisites, Play examples are watches/headphones) — do not declare unused permissions to satisfy it without checking current Play policy. `remoteMessaging` mislabels us; `shortService` (~3 min) is useless.

Defensive implementation regardless: implement `onTimeout()` (compileSdk 35+) to checkpoint + `stopSelf()` cleanly; guard every start against `ForegroundServiceStartNotAllowedException` — blocked start degrades to "tap to reconnect," never a crash loop. Android 14+ requires declared type + matching permission + type passed to `startForeground()`; missing any leg throws at runtime.

Test the timeout without waiting: `adb shell am compat enable FGS_INTRODUCE_TIME_LIMITS <pkg>` and `adb shell device_config put activity_manager data_sync_fgs_timeout_duration <ms>`.

### 8.2 Starting from background; the exemption we live on

Since Android 12, background FGS start is restricted to listed exemptions. Ours: user-visible transition, notification/widget action, boot receivers (with type limits), and **battery optimisation turned off for the app**. No FCM (no cloud, by design). Do not use `SYSTEM_ALERT_WINDOW`.

- **First start is always user-initiated** from foreground UI (pairing flow) — also the honest Play story.
- **Battery-optimisation exemption is load-bearing:** both a background-start exemption and Doze relief. Request in onboarding (`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, check `PowerManager.isIgnoringBatteryOptimizations()`), plain-language explanation, **re-check on every app open** (OEM updates silently reset exemptions) with a health warning.
- **Boot restart:** `RECEIVE_BOOT_COMPLETED` + `specialUse`. Before first unlock, credential-encrypted storage (keys, DB) is unavailable — design state "started, waiting for unlock," not failure.
- **Restart after kill:** `START_STICKY` + watchdog. User force-stop is final until manual reopen — correct behaviour, do not fight it.

### 8.3 Doze, standby buckets, WorkManager limits

- **Doze:** unplugged + stationary + screen off → network suspended, wake locks ignored, jobs deferred to maintenance windows eventually hours apart; Light Doze on screen-off even moving. FGS keeps process priority, but exemption is what removes Doze/App Standby network deferral. Without exemption: socket silent in deep Doze, ops flush in maintenance windows — "eventually synced," not millisecond. With exemption + FGS the link survives; remaining enemies are OEM killers and Wi-Fi power save (§4.3).
- **Standby buckets:** Active/Working Set/Frequent/Rare/Restricted (unused ~8 days can land in Restricted: jobs ~once/day). Running FGS + daily use should stay Active; unrestricted battery use exempts from Restricted. If Bicky stops opening the app for a week, demotion is a real failure mode — catch-up sync (§6.2) must be bulletproof: **background delivery is best-effort; convergence on reconnect is the guarantee.**
- **Android 16 JobScheduler quotas** (bucket-based; FGS-concurrent jobs no longer exempt): **do not build the sync engine on WorkManager/expedited jobs** — quota'd, deferrable, 15-minute periodic floor. Legitimate WorkManager roles: periodic watchdog restarting a dead FGS (safety net, not mechanism), deferrable housekeeping (tombstone GC, log rotation). User-initiated data transfer jobs (Android 14+) may fit large file sends later, not the control link.
- **Exact alarms:** gated, revocable, Play-restricted, and unnecessary — heartbeat/reconnect timers inside a live FGS are ordinary timers. Do not request the permission.

### 8.4 OEM killers, Flutter shape, notification, wake locks, clipboard

- **OEM killers** (Xiaomi/HyperOS, Oppo/OnePlus/Realme ColorOS, Vivo/iQOO Funtouch, Samsung sleeping apps) kill background services minutes after screen-off without brand-specific exemptions (autostart, "No restrictions" battery, never-sleeping list, recents lock); OTA updates reset them. No code fully defeats this. Mitigations: per-brand onboarding checklist with deep links (detect manufacturer; battery exemption is checkable, autostart mostly is not); in-app health surface ("Background: unrestricted ✓ / autostart: check manually / last background kill detected: <time>" — detect kills via persisted service heartbeat gaps); graceful degradation (ops queue, PC shows "phone last seen HH:MM" honestly). **Test on Bicky's actual phone first** — his OEM's behaviour is the only one that matters for v1. dontkillmyapp.com is the canonical per-brand reference; verify on device.
- **Flutter shape:** service entry point in separate isolate (§2); `@pragma('vm:entry-point')` or release tree-shaking removes it; `DartPluginRegistrant.ensureInitialized()` for plugins. Verify chosen plugin supports `specialUse` + subtype; alternatives `flutter_foreground_task` (documented `specialUse`) or a thin hand-written Kotlin service (~200 lines, full control of `onTimeout`/boot/notification actions) — honestly attractive since all lifecycle rules are native. **[GAP]** Final choice deferred to angle 6 isolate/FFI picture.
- **Notification:** persistent, low-importance channel, ongoing, status text ("Connected to Bicky-PC · synced 12:41"), actions **Send clipboard** + **Disconnect**. Android 13+ `POST_NOTIFICATIONS` runtime permission; if denied FGS still runs but notification hidden from shade — request it anyway, the notification is our clipboard-send surface. Android 14+ dismissal does not stop the service. No sound/peek — a noisy persistent notification gets the app restricted, killing sync more surely than Doze.
- **Wake locks:** no permanent `PARTIAL_WAKE_LOCK`. FGS + exemption keeps process eligible; CPU may suspend between packets, incoming TCP wakes it. Hold wake lock only during active catch-up/file transfer, with timeout. Permanent wake lock = battery drain = user revokes everything.
- **Clipboard, precisely:** Android 10+ background read blocked (only default IME or focused app); Android 12+ toast on reading another app's clip; Android 13+ sensitive handling + auto-clear (~1 h AOSP default). **PC→phone automatic** (background write works). **Phone→PC:** (a) notification action + Quick Settings tile — tap brings a focused (possibly transparent) activity up briefly, legally reads and sends; one tap, reliable; (b) read-on-foreground if changed, per user setting; (c) KDE Connect's ADB `READ_LOGS` / accessibility approaches — document, do not ship by default (fragile, permission-scary, Play-hostile). Ephemeral message, not op-logged (§7); sensitive-content filter on.

### 8.5 Battery honesty

Idle persistent socket with 20–30 s heartbeat on Wi-Fi should cost low single-digit percent per day. Real drains: wake-lock abuse, too-short heartbeats (radio wakeups), permanent MulticastLock (hold only while discovering), reconnect storms when PC is off (backoff cap; announcement-driven wake-up instead of polling; stop aggressive retry when peer absent for hours). Measure with `dumpsys batterystats`/Battery Historian on the real phone; publish the number in-app ("used 1.2% in 24 h") — trust is a feature. **[GAP]** Heartbeat-cadence maths and batching policy per data type were angle 9, not yet run; §4.5/§4.2 give the working values.

---

## 9. Windows specifics

From base report + angles 1–3 (deep Windows pass was angle 5, not yet run — **[GAP]** firewall profile/prompts detail, DPAPI, MSIX vs portable installer, sleep/wake handling):

- **Firewall:** first run triggers Windows Firewall prompt — user must allow on Private networks. If network profile is "Public," discovery fails; detect and show a clear in-app hint. Document our port range like KDE Connect documents 1714–1764. Announce the *actual* TCP port (try default, step up if busy) so port collisions survive.
- **Delayed ACK up to 200 ms** makes phone→PC the worst Nagle direction (§4.2) — raw TLS-TCP + `tcpNoDelay` is the fix; registry tweaks are not.
- **Tray + autostart + single-instance:** close-to-tray (`tray_manager`, `window_manager`), start on login (`launch_at_startup`). PC sleep = disconnected; on wake, announcement + reconnect within seconds. "PC is on ⇒ connected" is achievable; "PC asleep ⇒ connected" is not (Wake-on-LAN a possible later trick).
- **Secure storage:** `flutter_secure_storage` → DPAPI for private key/pinned peers.
- **mDNS on Windows is a bonus channel only** (§5.2); custom UDP announcement carries the product. Measure `bonsoir` on Bicky's PC before trusting it.
- **Multi-interface:** join/send announcement on every interface (§5.1) — PCs commonly have Wi-Fi + Ethernet + virtual adapters.

---

## 10. Optimisation summary

- **Transport:** raw TLS-TCP + 4-byte length-prefixed frames, `tcpNoDelay` on control connection (A/B vs WebSocket, §4.1); one message = one write; typing-op coalescing 16–33 ms; checkpoint acks piggybacked/batched, never per-op.
- **Channels:** control vs bulk split; bulk chunked 64–256 KiB, paced, rate-limited (§4.4).
- **Discovery:** remembered-IP unicast first; announcement burst then silence; MulticastLock only while discovering; small packets (<512 B).
- **Heartbeat:** app-level ~25 s ping, ~75 s death declaration, any inbound frame = proof of life (§4.5).
- **UI/DB:** local DB is truth, Drift streams drive UI, network never blocks UI; sync engine in service isolate, UI is its client. **[GAP]** Impeller/frame-budget/startup/memory profiling and Drift background-isolate detail were angle 6.
- **Battery:** no permanent wake lock, no permanent MulticastLock, reconnect backoff caps, announcement-driven wake-up (§8.5).
- **Measurement protocol (do not skip):** log monotonic timestamps edit-committed → frame-written → frame-received → applied-to-DB → UI-stream-emitted; report **p50/p95/p99/max, never averages alone** (averages hide 40/200 ms stalls and DTIM steps). One-way needs synchronised clocks — use RTT/2 for network term, local deltas for app terms, label which is which in UI. Test matrix: screen on/off × 2.4/5 GHz × idle/loaded (iperf or big download) × typing burst (10 ops/s) × WebSocket vs raw TLS-TCP. Typing-burst cell exposes Nagle; screen-off exposes power-save quantisation; loaded exposes bufferbloat. Verify `connectionFactory` + `tcpNoDelay` + `wss://` with packet capture or write–write–read probe before committing to WebSocket.

---

## 11. Prototype build plan (step-by-step)

**Goal:** PC and phone auto-discover, pair with code match, shared notes list syncs both ways <100 ms, surviving app restart and Wi-Fi toggle. **One data type only: notes (title + body).** Clipboard/files after transport is proven. Scope creep (files+clipboard+notes at once) is a named risk — nothing gets finished.

### Setup (30–45 min)
1. `flutter create bickysync --platforms=android,windows`
2. `flutter pub add flutter_riverpod bonsoir web_socket_channel drift sqlite3_flutter_libs path_provider cryptography flutter_secure_storage qr_flutter mobile_scanner flutter_background_service tray_manager window_manager launch_at_startup connectivity_plus uuid` (adjust background plugin per §8.4 `specialUse` check; `shelf`/`shelf_web_socket` only for the WebSocket A/B arm)
3. `flutter pub add --dev drift_dev build_runner`
4. AndroidManifest: `INTERNET`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE` + subtype property, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`. (`ACCESS_LOCAL_NETWORK` only when targeting API 37+, §5.2.)
5. Confirm phone + PC on same Wi-Fi, Windows network profile Private, test on real phone (emulator does not support NSD/multicast properly).

### Build order (each step testable before the next)
1. **Identity + storage:** generate/store keypair, device name, Drift DB with `notes`, `ops`, `peers` tables. UI: notes list from Drift stream, add/edit/delete offline. *(App already useful with zero network.)*
2. **Transport A/B:** fixed port (e.g. 53318, step up if busy, announce actual), `hello` handshake, ping/pong, connection status pill (Disconnected / Connecting / Live + peer name + last sync). Implement WebSocket and raw TLS-TCP framing behind one interface; measure both (§10 matrix) before choosing.
3. **Discovery ladder:** remembered-IP race + UDP announcement (3 destinations, per-interface, burst cadence, tiebreak rule) + bonsoir mDNS. Discovered-devices list; tap to connect. Success = phone sees PC within ~2 s of app open, no IP typed. Diagnostics screen skeleton from the start (§5.3).
4. **Pairing:** verification code from both certs/keys, accept/reject, pin peer, auto-connect to pinned peers on discovery. QR pairing (with IPs + token) once code pairing works. Distinct pair/unpair types, timestamped.
5. **Op sync:** local edit → op row → send `op` if live (coalesced 16–33 ms for typing); receive → apply (HLC LWW, conflict loser preserved) → UI via stream. On connect, exchange `{epochId, maxOpSeq}` checkpoints, stream missing ops in order. **Measure:** log timestamps, show "synced in X ms" in debug UI. Target <100 ms, expect 3–15 ms awake.
6. **Reconnect hardening:** backoff, heartbeat death detection, Wi-Fi toggle, PC sleep/wake, app kill/restart, DHCP IP change. Offline-queued ops flush on reconnect. Control/bulk channel split introduced here if not earlier.
7. **Background:** Android `specialUse` FGS holding socket + low-importance notification (Send clipboard / Disconnect actions), battery-exemption onboarding + health UI, boot receiver; Windows tray + close-to-tray + autostart + single-instance.
8. **TLS everywhere:** self-signed cert per device, fingerprint pinning, identity re-verified inside TLS, downgrade guard, unknown-device rejection log.

### After prototype (in order)
1. Clipboard: PC→phone automatic; phone→PC via QS tile/notification + read-on-foreground; sensitive filter; ephemeral.
2. Tasks/reminders data type (same op engine, new table).
3. File send (prepare→token→parallel→SHA-256 on bulk channel) + shared folder watch; consider Syncthing for folders.
4. Tailscale address support (LAN first, tailnet fallback) + rotating discovery pseudonym.
5. Notifications mirror, media control (KDE Connect plugin ideas).
6. Rich-text CRDT only if real collaborative editing is wanted.

### Acceptance tests — "prototype done"
Base set:
- [ ] Fresh install both sides → discover each other <5 s, no IP typed
- [ ] Pair once → kill both apps → reopen → auto-connected, no taps
- [ ] Type note on PC → appears on phone <100 ms (measured, shown)
- [ ] Edit offline on both → reconnect → converge, no data loss
- [ ] Wi-Fi off/on, PC sleep/wake → reconnects itself, queued ops flush
- [ ] Unknown device on same Wi-Fi cannot connect without pairing approval

Discovery (angle 2): IP change → rediscovery without user action; client-isolation network → clear diagnosis + Tailscale path works; multicast blocked, unicast allowed → remembered-IP rung connects; simultaneous cold-start → exactly one connection (tiebreak); Android 17 permission denied → specific fix screen; Tailscale on + LAN available → LAN chosen, latency measured.

Security/session (angle 3): spoofed JSON fingerprint with wrong cert → rejected; paired peer presenting older protocol → refused with clear message; DB wiped (new epoch) → full resync, no missing notes; same note edited offline both sides → one winner + preserved conflict copy, identical on both; edit-vs-delete → resurrects; large file transferring → clipboard op still <100 ms; unknown device connects → rejected, attempt visible in UI log.

Android (angle 4): reboot phone → service back, syncs after unlock, no app open; screen off unplugged 2 h → PC note still arrives (exemption on), battery delta recorded; revoke exemption → detected + warned, degrades to maintenance-window flush, no crash; force-stop → clean stop, manual open restarts all; forced short `data_sync_fgs_timeout_duration` via adb → no crash; clipboard phone→PC via tile <1 s, PC→phone automatic with app closed.

Latency (angle 1): full §10 matrix with p50/p95/p99/max; typing-burst cell shows no 40/200 ms stalls on chosen transport; screen-off cell quantified honestly.

---

## 12. Risks & limits (honest list)

| Risk | Impact | Mitigation |
|---|---|---|
| Campus/hostel client isolation | Devices invisible, all rungs fail | Tailscale layer; diagnostics screen says so plainly; hotspot/own router |
| Multicast/broadcast filtering, IGMP pruning, VLAN segmentation | Discovery intermittent or dead | Ladder: remembered-IP unicast, custom UDP, mDNS, QR/manual; re-announce periodically |
| Windows Firewall / Public profile | Discovery/connection blocked | Detect + in-app guidance; allow Private; document ports |
| Nagle × delayed ACK (phone→PC worst, 200 ms) | Typing ops stall 40–200 ms | Raw TLS-TCP + `tcpNoDelay`; coalescing; batched acks; A/B measurement |
| Wi-Fi power-save / DTIM | Screen-off push 50–300 ms | Honest claim; heartbeat warmth trade-off; low-latency lock only foreground |
| Bufferbloat under load | Ops +100s of ms during transfers | Control/bulk split + pacing |
| Android FGS type rules (`dataSync` 6 h + no boot) | Always-on link dies | `specialUse` type; `onTimeout()`; guarded starts |
| Doze / standby buckets / Android 16 job quotas | Background delivery deferred | Battery exemption onboarding + re-check; FGS owns socket; WorkManager watchdog only; catch-up convergence guarantee |
| OEM battery killers | Socket dies minutes after screen-off | Per-brand onboarding, health UI, kill detection, graceful degradation; test on Bicky's phone |
| Android 17 `ACCESS_LOCAL_NETWORK` | Silent discovery failure after targetSdk bump | Onboarding request + denial fix screen; test-matrix pin |
| Android 10+ clipboard read block | No silent phone→PC clipboard | QS tile/notification + foreground read; ADB trick documented only |
| Clipboard privacy (OTPs/passwords) | Sensitive data leaks to PC/history | Sensitive filter; ephemeral, not op-logged |
| Discovery privacy on shared LAN | Persistent identifier tied to Bicky | Generic name, rotating pseudonym, announce only when searching |
| PC asleep/off | No sync until wake | Queue ops; auto-reconnect on wake; optional WoL later |
| Clock skew | LWW picks wrong winner | HLC + deviceId tiebreak |
| bonsoir Windows weakness | mDNS layer unreliable on PC | Custom UDP primary; measure bonsoir on actual PC |
| Scope creep | Nothing finished | Notes-only prototype; prove transport first |
| Unresearched angles 5–10 | Windows detail, perf, schema/GC/migration, Noise-vs-TLS, battery maths undecided | Marked **[GAP]** throughout; run deep passes or settle by prototype measurement before locking those layers |

---

## 13. Decision log (locked by research so far)

1. Flutter, equal peers, no cloud, no account. Local DB is truth; UI never waits for network.
2. Trust: KDE/Syncthing model — pair once, pin cert/fingerprint, identity verified inside TLS, verification code. LocalSend open access rejected; PIN-only is not pairing; JSON fingerprint never trusted.
3. Transport: prototype WebSocket vs raw TLS-TCP length-prefixed framing behind one interface, measure, then choose. Raw framing is the expected winner (`tcpNoDelay` control, no upgrade RTT).
4. Channels: persistent control connection for ops/clipboard; files on separate bulk connections (prepare→token→parallel→SHA-256), paced.
5. Discovery ladder: remembered unicast → custom UDP announcement (multicast + broadcasts, per-interface, burst-then-silence, tiebreak) → mDNS (`bonsoir`, measured) → QR/manual/scan → Tailscale. Diagnostics screen is a feature.
6. Catch-up: Syncthing `{epochId, maxOpSeq}` checkpoint, ordered streaming, contiguous-advance, epoch mismatch → full exchange.
7. Conflicts: HLC + deviceId deterministic winner, loser preserved and visible, edit beats delete, tombstones, idempotent ops. CRDT deferred.
8. Handshake: capability flags, downgrade guard, per-peer connection rate-limit, distinct pair/unpair types, timestamped pair packets, small explicit error vocabulary, unknown-device attempts logged/shown.
9. Android: FGS type `specialUse` (not `dataSync`), battery exemption load-bearing + re-checked, boot restart with wait-for-unlock state, engine in service isolate, WorkManager watchdog/housekeeping only, no exact alarms, no permanent wake/Multicast locks, low-importance notification with Send-clipboard action.
10. Clipboard: PC→phone automatic; phone→PC QS tile/notification + foreground read; sensitive filter; ephemeral, not op-logged.
11. Tailscale adopted as outside-network + client-isolation layer, LAN-first racing, zero protocol change.
12. Honest claim: instant awake, under a second from pocket, never waits for a server. Measure p50/p95/p99/max; never averages alone.

**Open decisions [GAP]:** final transport (measurement), background plugin vs native Kotlin service (angle 6), Noise vs TLS pinning + SAS parameters (angle 8), op-log schema/tombstone GC/migration (angle 7), Windows installer/firewall/DPAPI detail (angle 5), heartbeat/batching final numbers (angle 9), Flutter perf budget (angle 6).

---

## 14. Sources

Full citations live in the notes; key sources per angle:

**Base report:** bonsoir / nsd pub.dev listings; LocalSend architecture write-up (multicast 224.0.0.167:53317, self-signed TLS); KDE Connect (UDP 1716, TLS pairing, clipboard limits); crdt_lf, flutter_crdt_sync_kit; flutter_background_service 5.0.7; Android background clipboard research; Tailscale guide; Syncthing comparison; leanflutter desktop packages.

**Angle 1 (latency):** Dart `SocketOption`/`Socket`/`WebSocketTransformer`/`HttpClient.connectionFactory` API docs; WebSocket vs TCP overhead; Nagle × delayed-ACK measurements (41 ms vs 0.03 ms; Linux 40 ms floor); Windows delayed-ACK/TcpAckFrequency; beacon/DTIM intervals; 802.11 power save (TIM/DTIM); Android DTIM multiplier issue; AOSP Wi-Fi low-latency conditions; WifiManager lock deprecation; Pixel 8 LAN RTT field report; bufferbloat queueing arithmetic + Wi-Fi FQ-CoDel testbed (arXiv:1703.00064); QUIC vs TCP head-of-line; TLS 1.3 1-RTT; HTTP/3-in-Flutter (dart:io HTTP/1.1 only).

**Angle 2 (discovery):** RFC 6762 mDNS, RFC 6763 DNS-SD, RFC 6335 service names; mDNS enterprise gotchas; Android `NsdManager` (MulticastLock, T-extensions 7, picker); legacy resolve race; Android local-network permission (API 37) + Android 17 behaviour changes; Windows mDNS history/limits; flutter_nsd, bonsoir, nsd package docs; LocalSend protocol/discovery (announce/register/scan); KDE Connect identity broadcast + kcd dual discovery; Dart `RawDatagramSocket` API; KDE announcement MTU fragmentation on Tailscale; client isolation / Mist AP isolation & filtering; IGMP snooping querier ageing, multicast-to-unicast conversion; campus Wi-Fi VLAN/mDNS/isolation field guide.

**Angle 3 (reference architecture):** LocalSend protocol v2.2 (official repo), LocalSend Rust-core architecture, monorepo layout; KDE Connect protocol v8 notes vs Android source (TLS role inversion, identity re-exchange, pair toggle, rate limit), protocol security review, LanLinkProvider header (downgrade guard), Valent protocol details (capabilities, payload side-connections), clipboard limits/workarounds; Syncthing BEP v1 spec, sync model + conflict handling, networking/ports, conflict-detection internals.

**Angle 4 (Android background):** Android FGS timeouts (6 h dataSync, onTimeout, adb testing), Android 15 behaviour changes (BOOT_COMPLETED type limits), FGS types reference, Android 14 FGS types required, background FGS start restrictions + exemptions, Doze/App Standby official docs, AOSP power management, Android 16 JobScheduler quotas, specialUse rationale for persistent sockets, BasicSync specialUse implementation, OEM background-killer matrices, flutter_background_service isolate reality, flutter_foreground_task specialUse, clipboard access limits summary.
