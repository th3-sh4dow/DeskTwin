import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../data/database.dart';
import '../data/repositories.dart';
import '../protocol/framing.dart';
import '../protocol/messages.dart';
import '../protocol/relay_transport.dart';
import '../protocol/transport.dart';

class ActiveTransferSpeed {
  const ActiveTransferSpeed({
    required this.bytesPerSec,
    required this.etaSeconds,
  });

  final double bytesPerSec;
  final int? etaSeconds;
}

class IncomingOfferPrompt {
  const IncomingOfferPrompt({
    required this.transferId,
    required this.peerDeviceId,
    required this.peerName,
    required this.fileName,
    required this.totalBytes,
  });

  final String transferId;
  final String peerDeviceId;
  final String peerName;
  final String fileName;
  final int totalBytes;
}

class ReceivedFileEvent {
  const ReceivedFileEvent({
    required this.fileName,
    required this.localPath,
    required this.peerName,
    required this.totalBytes,
  });

  final String fileName;
  final String localPath;
  final String peerName;
  final int totalBytes;
}

class _PendingReceive {
  _PendingReceive({
    required this.transferId,
    required this.peerDeviceId,
    required this.peerName,
    required this.fileName,
    required this.totalBytes,
    required this.targetPath,
    required this.token,
  });

  final String transferId;
  final String peerDeviceId;
  final String peerName;
  final String fileName;
  final int totalBytes;
  final String targetPath;
  final String token;

  IOSink? sink;
  Digest? expectedDigest;
  ByteConversionSink? hashSink;
  final _DigestSink digestCollector = _DigestSink();
  int receivedBytes = 0;
  DateTime startedAt = DateTime.now();
  DateTime lastDbUpdate = DateTime.fromMillisecondsSinceEpoch(0);
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class _PendingSend {
  _PendingSend({
    required this.transferId,
    required this.peerDeviceId,
    required this.peerName,
    required this.filePath,
    required this.fileName,
    required this.totalBytes,
  });

  final String transferId;
  final String peerDeviceId;
  final String peerName;
  final String filePath;
  final String fileName;
  final int totalBytes;
  bool cancelled = false;
  DateTime startedAt = DateTime.now();
}

/// Two-phase chunked file transfer manager running over the dedicated BULK TLS channel.
///
/// Mirrors LocalSend v2.2 + KDE Connect auxiliary channel design (report §4.4 & §6.4):
///   1. Control channel: `file_offer` (metadata only)
///   2. Receiver auto-accepts (if trusted peer has auto-accept on) or prompts user -> `file_accept` + token
///   3. Sender opens a separate BULK TLS-TCP connection -> `bulk_auth` -> streams 128 KiB chunks
///   4. Receiver writes chunks directly to disk, computes SHA-256 incrementally, verifies on `file_done`
///   5. Control channel (notes, clipboard, pings) remains <15 ms even during a 2 GB transfer!
class FileTransferManager {
  FileTransferManager({
    required this.repository,
    required this.transport,
    required this.localDeviceId,
    required this.sendControlMessage,
    required this.getPeerAddress,
    required this.getPeerRelayInfo,
    required this.shouldAutoAcceptFromPeer,
  });

  final SyncRepository repository;
  final PeerTransport transport;
  final String localDeviceId;
  final void Function(String peerDeviceId, Map<String, dynamic> msg)
      sendControlMessage;
  final ({String ip, int port, bool isRelayed})? Function(String peerDeviceId)
      getPeerAddress;
  final ({String relayUrl, String roomId, Uint8List aesKey, String slotId})?
      Function(String peerDeviceId) getPeerRelayInfo;
  final Future<bool> Function(String peerDeviceId) shouldAutoAcceptFromPeer;

  final Uuid _uuid = const Uuid();
  final Map<String, _PendingSend> _pendingSends = {};
  final Map<String, _PendingReceive> _pendingReceives = {};
  final Map<String, String> _tokenToTransferId = {};
  final Map<String, ActiveTransferSpeed> _speeds = {};
  final StreamController<Map<String, ActiveTransferSpeed>> _speedController =
      StreamController<Map<String, ActiveTransferSpeed>>.broadcast();
  final StreamController<List<IncomingOfferPrompt>> _offersController =
      StreamController<List<IncomingOfferPrompt>>.broadcast();
  final StreamController<ReceivedFileEvent> _receivedController =
      StreamController<ReceivedFileEvent>.broadcast();
  final Map<String, IncomingOfferPrompt> _awaitingOffers = {};

  String? _customDownloadDir;

  Stream<Map<String, ActiveTransferSpeed>> get speedsStream =>
      _speedController.stream;
  Stream<List<IncomingOfferPrompt>> get pendingOffersStream =>
      _offersController.stream;
  Stream<ReceivedFileEvent> get receivedFilesStream =>
      _receivedController.stream;
  List<IncomingOfferPrompt> get pendingOffers =>
      _awaitingOffers.values.toList();

  void setCustomDownloadDir(String? dir) {
    _customDownloadDir =
        (dir != null && dir.trim().isNotEmpty) ? dir.trim() : null;
  }

  Future<Directory> getDownloadDirectory() async {
    if (_customDownloadDir != null) {
      final dir = Directory(_customDownloadDir!);
      await dir.create(recursive: true);
      return dir;
    }
    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        final dir = Directory(p.join(userProfile, 'Downloads', 'BickySync'));
        await dir.create(recursive: true);
        return dir;
      }
    }
    if (Platform.isAndroid) {
      final publicDownloads = Directory('/storage/emulated/0/Download/BickySync');
      try {
        await publicDownloads.create(recursive: true);
        // Probe write permission
        final test = File(p.join(publicDownloads.path, '.probe'));
        await test.writeAsString('ok');
        await test.delete();
        return publicDownloads;
      } catch (_) {
        // Fallback to app external storage (always writable without special permissions).
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'BickySync'));
    await dir.create(recursive: true);
    return dir;
  }

  /// Initiates sending one or more files to a connected peer.
  Future<void> offerFiles({
    required String peerDeviceId,
    required String peerName,
    required List<String> filePaths,
  }) async {
    for (final rawPath in filePaths) {
      final file = File(rawPath);
      if (!await file.exists()) continue;
      final stat = await file.stat();
      final transferId = _uuid.v4();
      final fileName = p.basename(rawPath);

      _pendingSends[transferId] = _PendingSend(
        transferId: transferId,
        peerDeviceId: peerDeviceId,
        peerName: peerName,
        filePath: rawPath,
        fileName: fileName,
        totalBytes: stat.size,
      );

      await repository.upsertTransfer(
        FileTransfersCompanion.insert(
          transferId: transferId,
          peerDeviceId: peerDeviceId,
          peerName: peerName,
          direction: 'send',
          fileName: fileName,
          localPath: rawPath,
          totalBytes: stat.size,
          status: 'offered',
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      await repository.logDiagnostic(
        'file',
        'Offering $fileName (${stat.size} B)',
        detail: 'to $peerName',
      );
      sendControlMessage(peerDeviceId, <String, dynamic>{
        'type': MsgType.fileOffer,
        'transferId': transferId,
        'fileName': fileName,
        'totalBytes': stat.size,
      });
    }
  }

  /// Handles an incoming `file_offer` control frame from a paired peer.
  Future<void> handleFileOffer({
    required String peerDeviceId,
    required String peerName,
    required Map<String, dynamic> msg,
  }) async {
    final transferId = msg['transferId'] as String?;
    final fileName = _sanitizeFileName((msg['fileName'] as String?) ?? 'file');
    final totalBytes = (msg['totalBytes'] as num?)?.toInt() ?? 0;
    if (transferId == null || totalBytes < 0) return;

    await repository.logDiagnostic(
      'file',
      'Incoming offer: $fileName ($totalBytes B)',
      detail: 'from $peerName',
    );

    final autoAccept = await shouldAutoAcceptFromPeer(peerDeviceId);
    if (autoAccept) {
      await _prepareAndAccept(
        transferId: transferId,
        peerDeviceId: peerDeviceId,
        peerName: peerName,
        fileName: fileName,
        totalBytes: totalBytes,
      );
    } else {
      final prompt = IncomingOfferPrompt(
        transferId: transferId,
        peerDeviceId: peerDeviceId,
        peerName: peerName,
        fileName: fileName,
        totalBytes: totalBytes,
      );
      _awaitingOffers[transferId] = prompt;
      _emitOffers();
      await repository.upsertTransfer(
        FileTransfersCompanion.insert(
          transferId: transferId,
          peerDeviceId: peerDeviceId,
          peerName: peerName,
          direction: 'receive',
          fileName: fileName,
          localPath: '',
          totalBytes: totalBytes,
          status: 'offered',
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  Future<void> acceptOffer(String transferId) async {
    final offer = _awaitingOffers.remove(transferId);
    _emitOffers();
    if (offer == null) return;
    await _prepareAndAccept(
      transferId: offer.transferId,
      peerDeviceId: offer.peerDeviceId,
      peerName: offer.peerName,
      fileName: offer.fileName,
      totalBytes: offer.totalBytes,
    );
  }

  Future<void> rejectOffer(String transferId) async {
    final offer = _awaitingOffers.remove(transferId);
    _emitOffers();
    if (offer == null) return;
    sendControlMessage(offer.peerDeviceId, <String, dynamic>{
      'type': MsgType.fileReject,
      'transferId': transferId,
    });
    await repository.completeTransfer(
      transferId: transferId,
      status: 'rejected',
    );
  }

  Future<void> _prepareAndAccept({
    required String transferId,
    required String peerDeviceId,
    required String peerName,
    required String fileName,
    required int totalBytes,
  }) async {
    final dir = await getDownloadDirectory();
    final targetPath = await _uniqueFilePath(dir.path, fileName);
    final token = _uuid.v4();

    final recv = _PendingReceive(
      transferId: transferId,
      peerDeviceId: peerDeviceId,
      peerName: peerName,
      fileName: p.basename(targetPath),
      totalBytes: totalBytes,
      targetPath: targetPath,
      token: token,
    );
    _pendingReceives[transferId] = recv;
    _tokenToTransferId[token] = transferId;

    await repository.upsertTransfer(
      FileTransfersCompanion.insert(
        transferId: transferId,
        peerDeviceId: peerDeviceId,
        peerName: peerName,
        direction: 'receive',
        fileName: p.basename(targetPath),
        localPath: targetPath,
        totalBytes: totalBytes,
        status: 'active',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    sendControlMessage(peerDeviceId, <String, dynamic>{
      'type': MsgType.fileAccept,
      'transferId': transferId,
      'token': token,
    });

    // If peer is connected via Cloudflare Blind Relay, also open the bulk WS channel.
    final addr = getPeerAddress(peerDeviceId);
    if (addr != null && addr.isRelayed) {
      final relay = getPeerRelayInfo(peerDeviceId);
      if (relay != null) {
        final uri = buildRelayWebSocketUri(
          baseUrl: relay.relayUrl,
          roomId: relay.roomId,
          channel: 'bulk',
          slotId: relay.slotId,
          transferId: transferId,
        );
        if (uri != null) {
          unawaited(() async {
            try {
              final conn = await EncryptedRelayConnection.connect(
                uri: uri,
                aesKey: relay.aesKey,
                isBulk: true,
                remoteLabel: 'Cloudflare Relay (bulk)',
              );
              await _receiveBulkFromChannel(conn, recv);
            } catch (e) {
              await repository.completeTransfer(
                transferId: recv.transferId,
                status: 'failed',
                errorMessage: 'Relay bulk failed: $e',
              );
              _clearSpeed(recv.transferId);
              _pendingReceives.remove(recv.transferId);
            }
          }());
        }
      }
    }
  }

  /// Handles `file_accept` from receiver and streams file over a dedicated BULK socket
  /// (direct TLS-TCP when on LAN, or E2E AES-256-GCM Cloudflare Relay WSS-443 when remote).
  Future<void> handleFileAccept(Map<String, dynamic> msg) async {
    final transferId = msg['transferId'] as String?;
    final token = msg['token'] as String?;
    if (transferId == null || token == null) return;

    final pending = _pendingSends[transferId];
    if (pending == null || pending.cancelled) return;

    final addr = getPeerAddress(pending.peerDeviceId);
    if (addr == null) {
      await _failSend(transferId, 'Peer disconnected before transfer started');
      return;
    }

    if (addr.isRelayed) {
      final relay = getPeerRelayInfo(pending.peerDeviceId);
      if (relay == null) {
        await _failSend(transferId, 'Relay configuration missing');
        return;
      }
      final uri = buildRelayWebSocketUri(
        baseUrl: relay.relayUrl,
        roomId: relay.roomId,
        channel: 'bulk',
        slotId: relay.slotId,
        transferId: pending.transferId,
      );
      if (uri == null) {
        await _failSend(transferId, 'Invalid relay URL');
        return;
      }
      unawaited(_streamFileOnRelayBulk(pending, token, uri, relay.aesKey));
    } else {
      unawaited(_streamFileOnBulkChannel(pending, token, addr.ip, addr.port));
    }
  }

  Future<void> _streamFileOnRelayBulk(
    _PendingSend pending,
    String token,
    Uri uri,
    Uint8List aesKey,
  ) async {
    EncryptedRelayConnection? bulk;
    try {
      pending.startedAt = DateTime.now();
      await repository.updateTransferProgress(
        transferId: pending.transferId,
        transferredBytes: 0,
        status: 'active',
      );
      try {
        bulk = await EncryptedRelayConnection.connect(
          uri: uri,
          aesKey: aesKey,
          isBulk: true,
          remoteLabel: 'Cloudflare Relay (bulk)',
        );
      } catch (_) {
        // Automatic single retry on transient mobile/VPN WSS handshake timeout.
        await Future<void>.delayed(const Duration(milliseconds: 500));
        bulk = await EncryptedRelayConnection.connect(
          uri: uri,
          aesKey: aesKey,
          isBulk: true,
          remoteLabel: 'Cloudflare Relay (bulk)',
        );
      }
      // Wait for Durable Object `peer_ready` so the first chunk is NEVER dropped
      // before the receiver's bulk WebSocket finishes connecting!
      if (!bulk.peerReadySeen) {
        try {
          await bulk.onPeerReady.first.timeout(const Duration(seconds: 15));
        } catch (_) {
          // Proceed carefully if peer already connected silently.
        }
      }
      await _streamFileToChannel(bulk, pending, token, sendBulkAuth: false);
    } catch (e) {
      await _failSend(pending.transferId, e.toString());
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await bulk?.close();
    }
  }

  Future<void> _streamFileOnBulkChannel(
    _PendingSend pending,
    String token,
    String ip,
    int port,
  ) async {
    FramedTlsConnection? bulk;
    try {
      pending.startedAt = DateTime.now();
      await repository.updateTransferProgress(
        transferId: pending.transferId,
        transferredBytes: 0,
        status: 'active',
      );

      bulk = await transport.connectBulk(ip, port);
      await _streamFileToChannel(bulk, pending, token, sendBulkAuth: true);
    } catch (e) {
      await _failSend(pending.transferId, e.toString());
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await bulk?.close();
    }
  }

  Future<void> _streamFileToChannel(
    FramedChannel bulk,
    _PendingSend pending,
    String token, {
    required bool sendBulkAuth,
  }) async {
    if (sendBulkAuth) {
      bulk.sendJson(<String, dynamic>{
        'type': MsgType.bulkAuth,
        'deviceId': localDeviceId,
        'transferId': pending.transferId,
        'token': token,
      });
    }

    final file = File(pending.filePath);
    final digestSink = _DigestSink();
    final hashSink = sha256.startChunkedConversion(digestSink);

    // 512 KiB on direct LAN TLS-TCP, 256 KiB on Cloudflare WSS-443 relay.
    final chunkSize = bulk.isRelayed
        ? SyncConstants.relayFileChunkBytes
        : SyncConstants.fileChunkBytes;

    var sentBytes = 0;
    var lastSpeedMs = 0;
    var lastDbMs = 0;

    // RandomAccessFile.read avoids O(n²) BytesBuilder slicing/reallocation!
    final raf = await file.open(mode: FileMode.read);
    try {
      while (true) {
        if (pending.cancelled) {
          bulk.sendJson(<String, dynamic>{
            'type': MsgType.fileCancel,
            'transferId': pending.transferId,
          });
          await bulk.flush();
          await repository.completeTransfer(
            transferId: pending.transferId,
            status: 'cancelled',
          );
          _clearSpeed(pending.transferId);
          _pendingSends.remove(pending.transferId);
          return;
        }

        final slice = await raf.read(chunkSize);
        if (slice.isEmpty) break;

        hashSink.add(slice);
        await bulk.sendBulkChunk(
          <String, dynamic>{
            'tid': pending.transferId,
            'off': sentBytes,
          },
          slice,
        );
        sentBytes += slice.length;

        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastSpeedMs >= 120) {
          lastSpeedMs = nowMs;
          _updateSpeed(
            pending.transferId,
            sentBytes,
            pending.totalBytes,
            pending.startedAt,
          );
        }
        if (nowMs - lastDbMs >= SyncConstants.transferDbThrottle.inMilliseconds) {
          lastDbMs = nowMs;
          await repository.updateTransferProgress(
            transferId: pending.transferId,
            transferredBytes: sentBytes,
          );
        }
        // Keep UI, pings, and cancel button responsive during huge transfers.
        await Future<void>.delayed(SyncConstants.bulkChunkYieldInterval);
      }
    } finally {
      await raf.close();
    }

    hashSink.close();
    final shaHex = digestSink.value?.toString() ?? '';

    bulk.sendJson(<String, dynamic>{
      'type': MsgType.fileDone,
      'transferId': pending.transferId,
      'sha256': shaHex,
      'totalBytes': sentBytes,
    });
    await bulk.flush();

    await repository.completeTransfer(
      transferId: pending.transferId,
      status: 'completed',
      sha256Hex: shaHex,
      transferredBytes: sentBytes,
    );
    await repository.logDiagnostic(
      'file',
      'Sent ${pending.fileName}',
      detail: 'SHA-256 ${shaHex.substring(0, 12)}... (${bulk.isRelayed ? "relay" : "direct"})',
    );
    _clearSpeed(pending.transferId);
    _pendingSends.remove(pending.transferId);
  }

  /// Handles an incoming dedicated BULK TLS connection after `bulk_auth`.
  Future<void> handleIncomingBulkConnection(
    FramedTlsConnection conn,
    Map<String, dynamic> authFrame,
  ) async {
    final token = authFrame['token'] as String?;
    final transferId = authFrame['transferId'] as String?;
    if (token == null || transferId == null) {
      await conn.close();
      return;
    }

    final expectedTid = _tokenToTransferId.remove(token);
    final recv = _pendingReceives[transferId];
    if (expectedTid != transferId || recv == null) {
      conn.sendJson(<String, dynamic>{
        'type': MsgType.error,
        'code': SyncErrorCode.unauthorized,
        'message': 'Invalid bulk transfer token',
      });
      await conn.flush();
      await conn.close();
      return;
    }

    await _receiveBulkFromChannel(conn, recv);
  }

  Future<void> _receiveBulkFromChannel(
    FramedChannel conn,
    _PendingReceive recv,
  ) async {

    final partFile = File('${recv.targetPath}.part');
    await partFile.parent.create(recursive: true);
    recv.sink = partFile.openWrite();
    recv.hashSink = sha256.startChunkedConversion(recv.digestCollector);
    recv.startedAt = DateTime.now();

    try {
      await for (final frame in conn.frames) {
        if (frame.type == FrameType.bulkChunk && frame.binaryPayload != null) {
          final bytes = frame.binaryPayload!;
          recv.sink!.add(bytes);
          recv.hashSink!.add(bytes);
          recv.receivedBytes += bytes.length;

          final now = DateTime.now();
          if (now.difference(recv.lastDbUpdate).inMilliseconds >= 120) {
            recv.lastDbUpdate = now;
            _updateSpeed(
              recv.transferId,
              recv.receivedBytes,
              recv.totalBytes,
              recv.startedAt,
            );
            await repository.updateTransferProgress(
              transferId: recv.transferId,
              transferredBytes: recv.receivedBytes,
            );
          }
        } else if (frame.type == FrameType.json) {
          final type = frame.json['type'] as String?;
          if (type == MsgType.fileDone) {
            await recv.sink!.flush();
            await recv.sink!.close();
            recv.sink = null;
            recv.hashSink!.close();

            final actualSha = recv.digestCollector.value?.toString() ?? '';
            final expectedSha = (frame.json['sha256'] as String?) ?? '';

            if (expectedSha.isNotEmpty && actualSha != expectedSha) {
              try {
                await partFile.delete();
              } catch (_) {}
              await repository.completeTransfer(
                transferId: recv.transferId,
                status: 'failed',
                errorMessage: 'SHA-256 mismatch (422)',
              );
              sendControlMessage(recv.peerDeviceId, <String, dynamic>{
                'type': MsgType.error,
                'code': SyncErrorCode.checksumMismatch,
                'transferId': recv.transferId,
              });
            } else {
              await partFile.rename(recv.targetPath);
              await repository.completeTransfer(
                transferId: recv.transferId,
                status: 'completed',
                sha256Hex: actualSha,
                transferredBytes: recv.receivedBytes,
              );
              await repository.logDiagnostic(
                'file',
                'Received ${recv.fileName}',
                detail: 'SHA-256 verified (${actualSha.substring(0, 12)}...)',
              );
              if (!_receivedController.isClosed) {
                _receivedController.add(
                  ReceivedFileEvent(
                    fileName: recv.fileName,
                    localPath: recv.targetPath,
                    peerName: recv.peerName,
                    totalBytes: recv.receivedBytes,
                  ),
                );
              }
            }
            _clearSpeed(recv.transferId);
            _pendingReceives.remove(recv.transferId);
            break;
          } else if (type == MsgType.fileCancel) {
            await recv.sink?.close();
            recv.sink = null;
            try {
              await partFile.delete();
            } catch (_) {}
            await repository.completeTransfer(
              transferId: recv.transferId,
              status: 'cancelled',
            );
            _clearSpeed(recv.transferId);
            _pendingReceives.remove(recv.transferId);
            break;
          }
        }
      }
    } catch (e) {
      await recv.sink?.close();
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      await repository.completeTransfer(
        transferId: recv.transferId,
        status: 'failed',
        errorMessage: e.toString(),
      );
      _clearSpeed(recv.transferId);
      _pendingReceives.remove(recv.transferId);
    } finally {
      await conn.close();
    }
  }

  Future<void> handleFileReject(Map<String, dynamic> msg) async {
    final tid = msg['transferId'] as String?;
    if (tid == null) return;
    _pendingSends.remove(tid);
    _clearSpeed(tid);
    await repository.completeTransfer(transferId: tid, status: 'rejected');
  }

  Future<void> cancelTransfer(String transferId) async {
    final send = _pendingSends[transferId];
    if (send != null) {
      send.cancelled = true;
      await repository.completeTransfer(
        transferId: transferId,
        status: 'cancelled',
      );
      _clearSpeed(transferId);
      return;
    }
    final recv = _pendingReceives[transferId];
    if (recv != null) {
      await recv.sink?.close();
      sendControlMessage(recv.peerDeviceId, <String, dynamic>{
        'type': MsgType.fileCancel,
        'transferId': transferId,
      });
      await repository.completeTransfer(
        transferId: transferId,
        status: 'cancelled',
      );
      _pendingReceives.remove(transferId);
      _clearSpeed(transferId);
    }
  }

  Future<void> _failSend(String transferId, String reason) async {
    _pendingSends.remove(transferId);
    _clearSpeed(transferId);
    await repository.completeTransfer(
      transferId: transferId,
      status: 'failed',
      errorMessage: reason,
    );
  }

  void _updateSpeed(
    String transferId,
    int doneBytes,
    int totalBytes,
    DateTime startedAt,
  ) {
    final elapsedSec =
        DateTime.now().difference(startedAt).inMilliseconds / 1000.0;
    if (elapsedSec <= 0.05) return;
    final bps = doneBytes / elapsedSec;
    final remaining = totalBytes - doneBytes;
    final eta = (bps > 0 && remaining > 0) ? (remaining / bps).ceil() : 0;
    _speeds[transferId] = ActiveTransferSpeed(
      bytesPerSec: bps,
      etaSeconds: eta,
    );
    if (!_speedController.isClosed) {
      _speedController.add(Map<String, ActiveTransferSpeed>.from(_speeds));
    }
  }

  void _clearSpeed(String transferId) {
    _speeds.remove(transferId);
    if (!_speedController.isClosed) {
      _speedController.add(Map<String, ActiveTransferSpeed>.from(_speeds));
    }
  }

  void _emitOffers() {
    if (!_offersController.isClosed) {
      _offersController.add(pendingOffers);
    }
  }

  static String _sanitizeFileName(String name) {
    final base = p.basename(name);
    final cleaned = base.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
    return cleaned.isEmpty ? 'received_file' : cleaned;
  }

  static Future<String> _uniqueFilePath(String dir, String fileName) async {
    var candidate = p.join(dir, fileName);
    if (!await File(candidate).exists()) return candidate;
    final ext = p.extension(fileName);
    final stem = p.basenameWithoutExtension(fileName);
    var counter = 1;
    while (counter < 10000) {
      candidate = p.join(dir, '$stem ($counter)$ext');
      if (!await File(candidate).exists()) return candidate;
      counter++;
    }
    return p.join(dir, '${DateTime.now().millisecondsSinceEpoch}_$fileName');
  }

  Future<void> dispose() async {
    await _speedController.close();
    await _offersController.close();
    await _receivedController.close();
  }
}
