/// Protocol and tuning constants for BickySync.
/// All values follow the design decisions in local-sync-final-report.md.
library;

class SyncConstants {
  SyncConstants._();

  // App identity
  static const String appName = 'DeskTwin';
  static const String authorName = 'Bicky';
  static const String authorHandle = '@th3-sh4dow';
  static const String githubRepoUrl = 'https://github.com/th3-sh4dow/DeskTwin';
  static const int protocolVersion = 1;
  static const int minSupportedProtocolVersion = 1;

  // Capabilities negotiated inside TLS hello (KDE Connect v8 pattern)
  static const List<String> localCapabilities = <String>[
    'notes.v1',
    'clipboard.v1',
    'files.v1',
    'remote.v1',
  ];

  // Network ports (default TCP steps up if busy; actual port is announced)
  static const int defaultControlPort = 53318;
  static const int usbForwardPort = 53328;
  static const int maxPortStep = 10;
  static const int discoveryUdpPort = 53319;
  static const String multicastGroupIpv4 = '224.0.0.167';
  static const int maxAnnouncementBytes = 512;

  // Framing safety caps
  static const int maxControlFrameBytes = 4 * 1024 * 1024; // 4 MiB
  static const int maxBulkFrameBytes = 4 * 1024 * 1024; // 4 MiB (supports files & HD JPEG frames)

  // File transfer (bulk channel — tuned for real LAN & Cloudflare WSS throughput)
  static const int fileChunkBytes = 512 * 1024; // 512 KiB on direct LAN TLS-TCP
  static const int relayFileChunkBytes = 256 * 1024; // 256 KiB on Cloudflare WSS-443
  static const int maxConcurrentFileTransfers = 2;
  static const Duration bulkChunkYieldInterval = Duration.zero;
  static const Duration transferDbThrottle = Duration(milliseconds: 300);

  // Latency optimization
  static const Duration typingCoalesceWindow = Duration(milliseconds: 20);
  static const Duration ackBatchWindow = Duration(milliseconds: 250);
  static const int ackBatchCount = 8;

  // Heartbeat & timeouts (15s relay edge ping prevents WARP/NAT 120s drops)
  static const Duration heartbeatInterval = Duration(seconds: 20);
  static const Duration heartbeatTimeout = Duration(seconds: 90);
  static const Duration relayEdgePingInterval = Duration(seconds: 15);
  static const Duration connectTimeout = Duration(seconds: 4);
  static const Duration handshakeTimeout = Duration(seconds: 6);
  static const Duration peerRateLimitWindow = Duration(seconds: 1);

  // Discovery burst cadence (DTIM/power-save safe)
  static const List<Duration> discoveryBurstDelays = <Duration>[
    Duration.zero,
    Duration(milliseconds: 300),
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];
  static const List<Duration> discoveryBackoffSteps = <Duration>[
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];
  static const Duration pairingWindowDuration = Duration(minutes: 10);
  static const Duration candidateStaggerDelay = Duration(milliseconds: 250);

  // Reconnect backoff
  static const List<Duration> reconnectBackoffSteps = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
  ];

  // Pairing security
  static const Duration pairRequestMaxAge = Duration(minutes: 2);
  static const int maxRejectedAttemptsStored = 50;
  static const int maxDiagnosticEventsStored = 120;

  // Storage keys
  static const String keyDeviceId = 'device_id';
  static const String keyCertPem = 'cert_pem';
  static const String keyPrivateKeyPem = 'private_key_pem';
  static const String keyEpochId = 'epoch_id';
  static const String keyRelayUrl = 'relay_url';
  static const String keyRelaySecretPrefix = 'relay_secret_';

  // Relay fallback timing & deployed zero-knowledge Cloudflare Worker URL
  static const String defaultRelayUrl =
      'https://bickysync-relay.pennywish0101.workers.dev';
  static const Duration relayFallbackDelay = Duration(seconds: 4);
  static const Duration relayReconnectDelay = Duration(seconds: 6);
}
