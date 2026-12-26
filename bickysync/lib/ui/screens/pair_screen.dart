import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants.dart';
import '../../engine/pairing_manager.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

class PairScreen extends ConsumerStatefulWidget {
  const PairScreen({super.key});

  @override
  ConsumerState<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends ConsumerState<PairScreen> {
  PairingQrPayload? _qrPayload;
  String? _shortCode;
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _ipCtrl = TextEditingController();
  final TextEditingController _portCtrl =
      TextEditingController(text: SyncConstants.defaultControlPort.toString());

  @override
  void initState() {
    super.initState();
    _refreshQr();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _ipCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshQr() async {
    final engine = ref.read(syncEngineProvider);
    final qr = await engine.generatePairingQr();
    if (mounted) {
      setState(() {
        _qrPayload = qr;
        _shortCode = engine.activeShortPairCode;
      });
    }
  }

  Future<void> _scanQrOnAndroid() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _QrScannerPage()),
    );
    if (raw == null || !mounted) return;
    final payload = PairingQrPayload.tryDecode(raw);
    if (payload == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not a valid BickySync QR code')),
      );
      return;
    }
    await ref.read(syncEngineProvider).connectFromQr(payload);
  }

  Future<void> _submitShortCode() async {
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) return;
    FocusScope.of(context).unfocus();
    await ref.read(syncEngineProvider).connectWithShortCode(raw);
  }

  @override
  Widget build(BuildContext context) {
    final discoveredAsync = ref.watch(discoveredDevicesProvider);
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final discovered = discoveredAsync.valueOrNull ?? const [];

    final isAndroid = Platform.isAndroid;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Active SAS requests banner (shown right at the top!)
        if (snap != null && snap.pendingPairings.isNotEmpty)
          ...snap.pendingPairings.map(
            (req) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                color: const Color(0xFF132620),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppTheme.accent, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_user,
                              color: AppTheme.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              req.isIncoming
                                  ? '${req.name} wants to pair'
                                  : 'Confirm code on ${req.name}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Text(
                              req.formattedCode,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.accent,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (req.isIncoming) ...[
                            TextButton(
                              onPressed: () => ref
                                  .read(syncEngineProvider)
                                  .rejectPairing(req.deviceId),
                              child: const Text('Decline'),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: () => ref
                                  .read(syncEngineProvider)
                                  .acceptPairing(req.deviceId),
                              child: const Text('Approve'),
                            ),
                          ] else
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // On Android: put QUICK CONNECT (Scan QR + 6-Char Relay Code) RIGHT AT THE TOP!
        if (isAndroid) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.bolt_rounded, color: AppTheme.accent),
                      SizedBox(width: 8),
                      Text(
                        'Connect to PC (Works Anywhere)',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Scan the PC QR code or type its 6-character code — works even on restricted campus/hostel Wi-Fi or 4G/5G via Cloudflare E2E Relay.',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _scanQrOnAndroid,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Scan PC QR Code'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(7),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Or enter 6-char code',
                            hintText: 'K7M-4P9',
                          ),
                          onSubmitted: (_) => _submitShortCode(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        onPressed: _submitShortCode,
                        child: const Text('Pair'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Pairing QR + Big 6-Char Code Card (primary on Windows PC!)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded, color: AppTheme.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isAndroid
                            ? 'Or Pair This Phone From Another Device'
                            : 'Pair Once — Auto-Connect Forever',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshQr,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Regenerate QR & pairing code (10 min)',
                    ),
                  ],
                ),
                if (_shortCode != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.accentCyan.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'CLOUDFLARE RELAY PAIR CODE (NO CAMERA NEEDED)',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.0,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentCyan,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          _shortCode!,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 4,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Valid for 10 min · Type this on your phone to pair via E2E Relay',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: _qrPayload == null
                      ? const CircularProgressIndicator()
                      : Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: QrImageView(
                                data: _qrPayload!.encode(),
                                size: isAndroid ? 160 : 200,
                                version: QrVersions.auto,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${_qrPayload!.name} · ${_qrPayload!.ips.join(', ')}:${_qrPayload!.port}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Enter code option on Windows too (so PC can initiate to phone!)
        if (!isAndroid) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Or Enter Phone\'s 6-Char Pair Code',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(7),
                          ],
                          decoration: const InputDecoration(
                            labelText: '6-char code',
                            hintText: 'K7M-4P9',
                          ),
                          onSubmitted: (_) => _submitShortCode(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        onPressed: _submitShortCode,
                        child: const Text('Pair via Relay'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Discovered Devices on LAN
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Nearby Devices (LAN)',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          ref.read(syncEngineProvider).triggerRescan(),
                      icon: const Icon(Icons.radar, size: 16),
                      label: const Text('Scan'),
                    ),
                  ],
                ),
                if (discovered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Searching via UDP multicast + broadcast…\nOn isolated campus/hostel Wi-Fi, use the QR code or 6-char Relay code above.',
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 12.5),
                    ),
                  )
                else
                  ...discovered.map(
                    (d) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        d.deviceType == 'desktop'
                            ? Icons.computer_rounded
                            : Icons.smartphone_rounded,
                        color: AppTheme.accentCyan,
                      ),
                      title: Text(d.name),
                      subtitle: Text(
                        '${d.ip}:${d.port} · via ${d.sourceRung}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => ref
                            .read(syncEngineProvider)
                            .requestPairWithDiscovered(d),
                        child: const Text('Pair'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Manual IP Escape Hatch (fixed responsive layout — Port no longer clips!)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connect by IP (LAN / Tailscale)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ipCtrl,
                  decoration: const InputDecoration(
                    labelText: 'IP Address',
                    hintText: '192.168.1.42 or 100.x.x.x',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _portCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Port'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () {
                            final ip = _ipCtrl.text.trim();
                            final port = int.tryParse(_portCtrl.text.trim()) ??
                                SyncConstants.defaultControlPort;
                            if (ip.isNotEmpty) {
                              ref
                                  .read(syncEngineProvider)
                                  .connectManual(ip, port, requestPair: true);
                            }
                          },
                          child: const Text('Connect'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QrScannerPage extends StatefulWidget {
  const _QrScannerPage();

  @override
  State<_QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<_QrScannerPage> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Pairing QR')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_handled) return;
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.contains('"bickysync"')) {
              _handled = true;
              Navigator.of(context).pop(value);
              return;
            }
          }
        },
      ),
    );
  }
}
