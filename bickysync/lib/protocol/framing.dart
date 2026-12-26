import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'relay_transport.dart';

/// Length-prefixed binary frame codec over raw TCP/TLS sockets.
///
/// Format:
///   [4-byte big-endian payload length][1-byte frame type][payload bytes]
///
/// Control frame type = 0x01 (UTF-8 JSON message)
/// Bulk chunk frame type = 0x02 (headerLen u16 BE + UTF-8 JSON header + raw binary bytes)
///
/// Critical optimization (report §4.2):
///   Each logical frame is copied into ONE contiguous buffer and sent in ONE socket.add()
///   call to eliminate Nagle × delayed-ACK header/payload split stalls.
class FrameType {
  FrameType._();
  static const int json = 0x01;
  static const int bulkChunk = 0x02;
}

class DecodedFrame {
  const DecodedFrame({
    required this.type,
    required this.json,
    this.binaryPayload,
  });

  final int type;
  final Map<String, dynamic> json;
  final Uint8List? binaryPayload;
}

class FrameCodec {
  FrameCodec._();

  static Uint8List encodeJson(Map<String, dynamic> message) {
    final body = utf8.encode(jsonEncode(message));
    final totalLen = 1 + body.length;
    final out = Uint8List(4 + totalLen);
    final bd = ByteData.sublistView(out);
    bd.setUint32(0, totalLen, Endian.big);
    out[4] = FrameType.json;
    out.setRange(5, 5 + body.length, body);
    return out;
  }

  static Uint8List encodeBulkChunk(
    Map<String, dynamic> header,
    Uint8List chunkBytes,
  ) {
    final headerBytes = utf8.encode(jsonEncode(header));
    if (headerBytes.length > 0xFFFF) {
      throw ArgumentError('Bulk chunk header too large: ${headerBytes.length}');
    }
    final totalLen = 1 + 2 + headerBytes.length + chunkBytes.length;
    final out = Uint8List(4 + totalLen);
    final bd = ByteData.sublistView(out);
    bd.setUint32(0, totalLen, Endian.big);
    out[4] = FrameType.bulkChunk;
    bd.setUint16(5, headerBytes.length, Endian.big);
    out.setRange(7, 7 + headerBytes.length, headerBytes);
    out.setRange(
      7 + headerBytes.length,
      7 + headerBytes.length + chunkBytes.length,
      chunkBytes,
    );
    return out;
  }
}

/// Incremental streaming frame reader safe against partial TCP reads and coalesced frames.
class FrameDecoder {
  FrameDecoder({required this.maxFrameBytes});

  final int maxFrameBytes;
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  List<DecodedFrame> addBytes(List<int> chunk) {
    _buffer.add(chunk);
    final frames = <DecodedFrame>[];
    var data = _buffer.toBytes();
    var offset = 0;

    while (data.length - offset >= 4) {
      final bd = ByteData.sublistView(data, offset, offset + 4);
      final frameLen = bd.getUint32(0, Endian.big);
      if (frameLen <= 0 || frameLen > maxFrameBytes) {
        throw FormatException('Invalid frame length: $frameLen');
      }
      if (data.length - offset < 4 + frameLen) {
        break; // wait for more bytes
      }

      final type = data[offset + 4];
      final payloadStart = offset + 5;
      final payloadEnd = offset + 4 + frameLen;

      if (type == FrameType.json) {
        final jsonStr = utf8.decode(
          Uint8List.sublistView(data, payloadStart, payloadEnd),
        );
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map<String, dynamic>) {
          frames.add(DecodedFrame(type: type, json: decoded));
        }
      } else if (type == FrameType.bulkChunk) {
        if (payloadEnd - payloadStart < 2) {
          throw const FormatException('Truncated bulk chunk header');
        }
        final headerLen = ByteData.sublistView(
          data,
          payloadStart,
          payloadStart + 2,
        ).getUint16(0, Endian.big);
        final headerStart = payloadStart + 2;
        final headerEnd = headerStart + headerLen;
        if (headerEnd > payloadEnd) {
          throw const FormatException('Corrupt bulk chunk header length');
        }
        final headerStr = utf8.decode(
          Uint8List.sublistView(data, headerStart, headerEnd),
        );
        final headerMap = jsonDecode(headerStr);
        if (headerMap is Map<String, dynamic>) {
          final binary = Uint8List.fromList(
            Uint8List.sublistView(data, headerEnd, payloadEnd),
          );
          frames.add(
            DecodedFrame(
              type: type,
              json: headerMap,
              binaryPayload: binary,
            ),
          );
        }
      } else {
        throw FormatException('Unknown frame type: $type');
      }

      offset += 4 + frameLen;
    }

    if (offset > 0) {
      _buffer.clear();
      if (offset < data.length) {
        _buffer.add(Uint8List.sublistView(data, offset));
      }
    }

    return frames;
  }
}

/// Safely applies TCP_NODELAY on a raw or TLS-upgraded socket.
void trySetTcpNoDelay(Socket socket, bool enabled) {
  try {
    socket.setOption(SocketOption.tcpNoDelay, enabled);
  } catch (_) {
    // Some platform wrappers may throw if already closed; ignore safely.
  }
}

/// Wraps a SecureSocket with single-write framing and clean close semantics.
class FramedTlsConnection implements FramedChannel {
  FramedTlsConnection({
    required this.socket,
    required this.isBulk,
    required this.maxFrameBytes,
  }) : _decoder = FrameDecoder(maxFrameBytes: maxFrameBytes) {
    // Control channel disables Nagle (instant ops). Bulk keeps Nagle enabled (throughput).
    trySetTcpNoDelay(socket, !isBulk);
    _subscription = socket.listen(
      (Uint8List data) {
        try {
          final decoded = _decoder.addBytes(data);
          for (final frame in decoded) {
            if (_activeHandler != null) {
              _activeHandler!(frame);
            } else {
              _pendingFrames.addLast(frame);
            }
            if (!_framesController.isClosed) {
              _framesController.add(frame);
            }
          }
        } catch (e, st) {
          if (!_framesController.isClosed) {
            _framesController.addError(e, st);
          }
          close();
        }
      },
      onError: (Object error, StackTrace st) {
        if (!_framesController.isClosed) {
          _framesController.addError(error, st);
        }
        close();
      },
      onDone: () {
        _closed = true;
        if (!_framesController.isClosed) {
          _framesController.close();
        }
        _onClosed?.call();
      },
      cancelOnError: true,
    );
  }

  final SecureSocket socket;
  final bool isBulk;
  final int maxFrameBytes;
  final FrameDecoder _decoder;
  final StreamController<DecodedFrame> _framesController =
      StreamController<DecodedFrame>();
  final Queue<DecodedFrame> _pendingFrames = Queue<DecodedFrame>();
  void Function(DecodedFrame frame)? _activeHandler;
  void Function()? _onClosed;
  StreamSubscription<Uint8List>? _subscription;
  bool _closed = false;

  /// Attaches a lossless frame handler and IMMEDIATELY drains any buffered frames
  /// that arrived on ultra-fast USB (<1 ms RTT) or LAN before handler attachment!
  void attachMessageHandler(
    void Function(DecodedFrame frame) onFrame, {
    void Function()? onClosed,
  }) {
    _activeHandler = onFrame;
    _onClosed = onClosed;
    while (_pendingFrames.isNotEmpty) {
      onFrame(_pendingFrames.removeFirst());
    }
    if (_closed && onClosed != null) {
      onClosed();
    }
  }

  /// Waits for the very next frame losslessly (never drops subsequent frames!).
  Future<DecodedFrame> nextFrame({required Duration timeout}) {
    if (_pendingFrames.isNotEmpty) {
      return Future.value(_pendingFrames.removeFirst());
    }
    final completer = Completer<DecodedFrame>();
    final prevHandler = _activeHandler;
    Timer? timer;
    timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        _activeHandler = prevHandler;
        completer.completeError(
          TimeoutException('Timed out waiting for TLS frame', timeout),
        );
      }
    });
    _activeHandler = (DecodedFrame frame) {
      if (!completer.isCompleted) {
        timer?.cancel();
        _activeHandler = prevHandler;
        completer.complete(frame);
      } else {
        _pendingFrames.addLast(frame);
      }
    };
    return completer.future;
  }

  @override
  Stream<DecodedFrame> get frames => _framesController.stream;
  @override
  bool get isClosed => _closed;
  @override
  bool get isRelayed => false;
  @override
  String get remoteLabel => '$remoteAddress:$remotePort';
  String get remoteAddress => socket.remoteAddress.address;
  int get remotePort => socket.remotePort;
  X509Certificate? get peerCertificate => socket.peerCertificate;

  /// Sends a JSON control message in ONE contiguous write (no Nagle split).
  @override
  void sendJson(Map<String, dynamic> message) {
    if (_closed) return;
    final bytes = FrameCodec.encodeJson(message);
    socket.add(bytes);
  }

  /// Sends a bulk binary chunk in ONE contiguous write and flushes when requested.
  @override
  Future<void> sendBulkChunk(
    Map<String, dynamic> header,
    Uint8List chunk, {
    bool flush = false,
  }) async {
    if (_closed) return;
    final bytes = FrameCodec.encodeBulkChunk(header, chunk);
    socket.add(bytes);
    if (flush) {
      await socket.flush();
    }
  }

  @override
  Future<void> flush() async {
    if (_closed) return;
    await socket.flush();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription?.cancel();
    try {
      await socket.close();
    } catch (_) {
      socket.destroy();
    }
    if (!_framesController.isClosed) {
      await _framesController.close();
    }
    _onClosed?.call();
  }
}
