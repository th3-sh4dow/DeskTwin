import 'dart:async';
import 'dart:io';

import '../core/constants.dart';
import '../crypto/identity.dart';
import 'framing.dart';

/// Abstract transport interface so raw TLS-TCP can be swapped or benchmarked
/// against WebSocket behind a single contract (report §4.1 & §11).
abstract class PeerTransport {
  int? get boundPort;
  Stream<FramedTlsConnection> get incomingControl;
  Stream<FramedTlsConnection> get incomingBulk;

  Future<int> startServer();
  Future<void> stopServer();
  Future<FramedTlsConnection> connectControl(
    String host,
    int port, {
    Duration timeout,
  });
  Future<FramedTlsConnection> connectBulk(
    String host,
    int port, {
    Duration timeout,
  });
}

/// Primary transport: raw TLS-TCP with 4-byte length-prefixed frames.
///
/// Why this wins over WebSocket (report §4.1):
///   - Direct TCP_NODELAY control (no 40–200 ms Nagle × delayed-ACK stalls)
///   - No HTTP-upgrade round trip on reconnect
///   - Separate control & bulk connections (zero head-of-line blocking)
///   - Pinned self-signed TLS certs directly via dart:io SecurityContext
class RawTlsTcpTransport implements PeerTransport {
  RawTlsTcpTransport({required this.identity});

  final DeviceIdentity identity;
  SecureServerSocket? _server;
  int? _boundPort;

  final StreamController<FramedTlsConnection> _incomingControl =
      StreamController<FramedTlsConnection>.broadcast();
  final StreamController<FramedTlsConnection> _incomingBulk =
      StreamController<FramedTlsConnection>.broadcast();

  @override
  int? get boundPort => _boundPort;

  @override
  Stream<FramedTlsConnection> get incomingControl => _incomingControl.stream;

  @override
  Stream<FramedTlsConnection> get incomingBulk => _incomingBulk.stream;

  @override
  Future<int> startServer() async {
    if (_server != null) return _boundPort!;
    final ctx = identity.buildSecurityContext();

    Object? lastError;
    for (var step = 0; step <= SyncConstants.maxPortStep; step++) {
      final candidatePort = SyncConstants.defaultControlPort + step;
      try {
        _server = await SecureServerSocket.bind(
          InternetAddress.anyIPv4,
          candidatePort,
          ctx,
          shared: false,
          // Note: dart:io SecureServerSocket has no `onBadCertificate` callback for
          // self-signed client certs (throws CERTIFICATE_VERIFY_FAILED silently).
          // Instead, TLS 1.3 encrypts the link with the server's pinned cert, and
          // client identity is cryptographically verified inside TLS via ECDSA
          // challenge-response bound to the client's self-signed cert fingerprint.
          requestClientCertificate: false,
          requireClientCertificate: false,
        );
        _boundPort = candidatePort;
        _listenServer(_server!);
        return candidatePort;
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError(
      'Unable to bind TLS server on ports '
      '${SyncConstants.defaultControlPort}..${SyncConstants.defaultControlPort + SyncConstants.maxPortStep}: $lastError',
    );
  }

  void _listenServer(SecureServerSocket server) {
    server.listen(
      (SecureSocket socket) {
        // Default incoming connections as control; engine routes bulk when
        // first frame is `bulk_auth`.
        final framed = FramedTlsConnection(
          socket: socket,
          isBulk: false,
          maxFrameBytes: SyncConstants.maxControlFrameBytes,
        );
        if (!_incomingControl.isClosed) {
          _incomingControl.add(framed);
        }
      },
      onError: (_) {
        // Keep server alive on transient client handshake errors.
      },
    );
  }

  @override
  Future<FramedTlsConnection> connectControl(
    String host,
    int port, {
    Duration timeout = SyncConstants.connectTimeout,
  }) async {
    final socket = await _dialSecure(host, port, timeout: timeout);
    return FramedTlsConnection(
      socket: socket,
      isBulk: false,
      maxFrameBytes: SyncConstants.maxControlFrameBytes,
    );
  }

  @override
  Future<FramedTlsConnection> connectBulk(
    String host,
    int port, {
    Duration timeout = SyncConstants.connectTimeout,
  }) async {
    final socket = await _dialSecure(host, port, timeout: timeout);
    return FramedTlsConnection(
      socket: socket,
      isBulk: true,
      maxFrameBytes: SyncConstants.maxBulkFrameBytes,
    );
  }

  Future<SecureSocket> _dialSecure(
    String host,
    int port, {
    required Duration timeout,
  }) async {
    final ctx = identity.buildSecurityContext();
    // Self-signed peer certificates are verified by SHA-256 fingerprint pinning
    // right after TLS handshake (before any sensitive data is exchanged).
    final socket = await SecureSocket.connect(
      host,
      port,
      context: ctx,
      timeout: timeout,
      onBadCertificate: (X509Certificate cert) => true,
    );
    return socket;
  }

  @override
  Future<void> stopServer() async {
    final s = _server;
    _server = null;
    _boundPort = null;
    await s?.close();
    await _incomingControl.close();
    await _incomingBulk.close();
  }
}
