import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants.dart';
import '../../discovery/udp_announcer.dart';
import '../../engine/pairing_manager.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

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
  final TextEditingController _portCtrl = TextEditingController(
    text: SyncConstants.defaultControlPort.toString(),
  );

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
        const SnackBar(content: Text('That is not a DeskTwin QR code')),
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

  void _connectManual() {
    final ip = _ipCtrl.text.trim();
    if (ip.isEmpty) return;
    FocusScope.of(context).unfocus();
    final port = int.tryParse(_portCtrl.text.trim()) ??
        SyncConstants.defaultControlPort;
    ref.read(syncEngineProvider).connectManual(ip, port, requestPair: true);
  }

  @override
  Widget build(BuildContext context) {
    final discovered = ref.watch(discoveredDevicesProvider).valueOrNull ?? const [];
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final isAndroid = Platform.isAndroid;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: ListView(
          padding: appPagePadding(context, top: isWide ? 24 : 8),
          children: [
            if (isWide)
              const PageHeader(
                title: 'Pair a device',
                subtitle:
                    'Pair once, then reconnect automatically over USB, direct Wi-Fi, or relay.',
              ),
            if (snap != null && snap.pendingPairings.isNotEmpty) ...[
              ...snap.pendingPairings.map(
                (req) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PairingApprovalCard(
                    request: req,
                    onAccept: () => ref
                        .read(syncEngineProvider)
                        .acceptPairing(req.deviceId),
                    onDecline: () => ref
                        .read(syncEngineProvider)
                        .rejectPairing(req.deviceId),
                  ),
                ),
              ),
            ],
            if (isAndroid) ...[
              _ScanHero(onScan: _scanQrOnAndroid),
              const SizedBox(height: 12),
              _CodeEntryCard(
                title: 'Enter the 6-character code',
                subtitle:
                    'Type the code shown under the QR on your PC. Works anywhere, even when Wi-Fi blocks direct connections.',
                controller: _codeCtrl,
                buttonLabel: 'Pair with code',
                onSubmit: _submitShortCode,
              ),
              const SizedBox(height: 16),
              _NearbyCard(
                discovered: discovered,
                onRescan: () =>
                    ref.read(syncEngineProvider).triggerRescan(),
                onPair: (d) => ref
                    .read(syncEngineProvider)
                    .requestPairWithDiscovered(d),
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: const GlyphTile(
                      icon: Icons.qr_code_2_rounded,
                      color: AppTheme.warning,
                      size: 40,
                      iconSize: 20,
                    ),
                    title: const Text('Let another device pair this phone'),
                    subtitle: const Text(
                      'Show this phone’s QR code and relay code',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    children: [
                      _QrContent(
                        payload: _qrPayload,
                        shortCode: _shortCode,
                        onRefresh: _refreshQr,
                        compact: true,
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              _DesktopQrCard(
                payload: _qrPayload,
                shortCode: _shortCode,
                onRefresh: _refreshQr,
              ),
              const SizedBox(height: 14),
              _CodeEntryCard(
                title: 'Or enter the phone’s 6-character code',
                subtitle:
                    'Use the code shown on the phone to pair through the encrypted relay.',
                controller: _codeCtrl,
                buttonLabel: 'Pair via relay',
                onSubmit: _submitShortCode,
              ),
              const SizedBox(height: 14),
              _NearbyCard(
                discovered: discovered,
                onRescan: () =>
                    ref.read(syncEngineProvider).triggerRescan(),
                onPair: (d) => ref
                    .read(syncEngineProvider)
                    .requestPairWithDiscovered(d),
              ),
            ],
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: const GlyphTile(
                    icon: Icons.lan_outlined,
                    color: AppTheme.accentCyan,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: const Text('Connect by IP'),
                  subtitle: const Text(
                    'Manual escape hatch for LAN or Tailscale',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  children: [
                    Text(
                      'Only needed if discovery fails. Find the address on the other device under Connection health → Local interfaces.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _ipCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'IP address',
                        hintText: '192.168.1.42 or 100.x.x.x',
                        prefixIcon: Icon(Icons.dns_outlined, size: 20),
                      ),
                      onSubmitted: (_) => _connectManual(),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final portField = SizedBox(
                          width: constraints.maxWidth < 420
                              ? double.infinity
                              : 132,
                          child: TextField(
                            controller: _portCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Port',
                              prefixIcon: Icon(Icons.tag_rounded, size: 20),
                            ),
                          ),
                        );
                        final connectButton = FilledButton.tonalIcon(
                          onPressed: _connectManual,
                          icon: const Icon(Icons.link_rounded, size: 19),
                          label: const Text('Connect'),
                        );
                        if (constraints.maxWidth < 420) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              portField,
                              const SizedBox(height: 10),
                              connectButton,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            portField,
                            const SizedBox(width: 10),
                            Expanded(child: connectButton),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded,
                    size: 14, color: AppTheme.textMuted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Every pairing is verified by a 6-digit code on both screens and pinned to this device.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanHero extends StatelessWidget {
  const _ScanHero({required this.onScan});

  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: const Color(0xFF17210F),
      borderColor: AppTheme.accent.withValues(alpha: 0.4),
      padding: null,
      child: Stack(
        children: [
          const Positioned(
            right: -20,
            top: -24,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(200, 200),
                painter: SignalArcsPainter(color: AppTheme.accent),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const GlyphTile(
                      icon: Icons.qr_code_scanner_rounded,
                      color: AppTheme.accent,
                      size: 46,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PAIR WITH YOUR PC',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: 9.5,
                                  color: AppTheme.accent,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Scan the code on your computer',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontSize: 23, height: 1.08),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Open DeskTwin on your PC, choose Pair, then point your camera at its QR code. No account and no cable needed.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textSecondary,
                        height: 1.45,
                      ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onScan,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                    label: const Text('Scan QR code'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.keyboard_alt_outlined,
                        size: 15, color: AppTheme.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'No camera? Use the 6-character code below.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopQrCard extends StatelessWidget {
  const _DesktopQrCard({
    required this.payload,
    required this.shortCode,
    required this.onRefresh,
  });

  final PairingQrPayload? payload;
  final String? shortCode;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.qr_code_2_rounded,
                color: AppTheme.accent,
                size: 46,
                iconSize: 24,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PAIR ONCE',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 9.5,
                            color: AppTheme.accent,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Scan from DeskTwin on your phone',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontSize: 23),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Regenerate QR and code',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'After this one step, both devices remember each other and reconnect automatically. No IP address to type.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: 18),
          _QrContent(
            payload: payload,
            shortCode: shortCode,
            onRefresh: onRefresh,
            compact: false,
          ),
        ],
      ),
    );
  }
}

class _QrContent extends StatelessWidget {
  const _QrContent({
    required this.payload,
    required this.shortCode,
    required this.onRefresh,
    required this.compact,
  });

  final PairingQrPayload? payload;
  final String? shortCode;
  final VoidCallback onRefresh;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final codePanel = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (shortCode != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.bg.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.accentCyan.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_queue_rounded,
                        size: 14, color: AppTheme.accentCyan),
                    const SizedBox(width: 6),
                    Text(
                      '6-CHARACTER RELAY CODE',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 9.5,
                            color: AppTheme.accentCyan,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  shortCode!,
                  style: const TextStyle(
                    fontFamily: AppTheme.monoFamily,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    height: 1.1,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Type this on the other device. Valid for 10 minutes and works over the encrypted relay.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                'Or scan this QR code with the other device’s camera.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('New code'),
            ),
          ],
        ),
      ],
    );

    final qr = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: payload == null
              ? const SizedBox(
                  width: 176,
                  height: 176,
                  child: Center(child: CircularProgressIndicator()),
                )
              : QrImageView(
                  data: payload!.encode(),
                  size: compact ? 168 : 190,
                  version: QrVersions.auto,
                  backgroundColor: Colors.white,
                ),
        ),
        const SizedBox(height: 10),
        if (payload != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              '${payload!.name} · ${payload!.ips.join(', ')}:${payload!.port}',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppTheme.monoFamily,
                fontSize: 10.5,
                color: AppTheme.textMuted,
              ),
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: codePanel),
              const SizedBox(width: 24),
              qr,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            codePanel,
            const SizedBox(height: 16),
            Center(child: qr),
          ],
        );
      },
    );
  }
}

class _CodeEntryCard extends StatelessWidget {
  const _CodeEntryCard({
    required this.title,
    required this.subtitle,
    required this.controller,
    required this.buttonLabel,
    required this.onSubmit,
  });

  final String title;
  final String subtitle;
  final TextEditingController controller;
  final String buttonLabel;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.key_rounded,
                color: AppTheme.accentCyan,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final field = TextField(
                controller: controller,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(7),
                  _UpperCaseFormatter(),
                ],
                style: const TextStyle(
                  fontFamily: AppTheme.monoFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.5,
                ),
                decoration: const InputDecoration(
                  labelText: '6-character code',
                  hintText: 'K7M-4P9',
                  prefixIcon: Icon(Icons.password_rounded, size: 20),
                ),
                onSubmitted: (_) => onSubmit(),
              );
              final button = FilledButton.tonalIcon(
                onPressed: onSubmit,
                icon: const Icon(Icons.link_rounded, size: 19),
                label: Text(buttonLabel),
              );
              if (constraints.maxWidth < 480) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field,
                    const SizedBox(height: 10),
                    button,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 3, child: field),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: button),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.discovered,
    required this.onRescan,
    required this.onPair,
  });

  final List<DiscoveredDevice> discovered;
  final VoidCallback onRescan;
  final ValueChanged<DiscoveredDevice> onPair;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.radar_rounded,
                color: AppTheme.accentCyan,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nearby devices',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Same Wi-Fi or Tailscale',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onRescan,
                icon: const Icon(Icons.radar_rounded, size: 17),
                label: const Text('Scan'),
              ),
            ],
          ),
          if (discovered.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Looking for DeskTwin devices on this network…',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'On isolated campus or hostel Wi-Fi, use the QR or 6-character code above instead.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                children: discovered.map((d) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        GlyphTile(
                          icon: d.deviceType == 'desktop'
                              ? Icons.computer_rounded
                              : Icons.smartphone_rounded,
                          color: AppTheme.accentCyan,
                          size: 40,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                d.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${d.ip}:${d.port} · ${d.sourceRung}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: AppTheme.monoFamily,
                                  fontSize: 10.5,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () => onPair(d),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(66, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: const Text('Pair'),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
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
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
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
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.22, 0.72, 1],
                colors: [
                  Color(0xCC000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0xE6000000),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Close scanner',
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const Spacer(),
                      Text(
                        'Scan pairing QR',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                      ),
                      const Spacer(),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: 264,
                      height: 264,
                      child: CustomPaint(painter: _ScanFramePainter()),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 30),
                  child: Column(
                    children: [
                      Text(
                        'Point at the QR code on your PC',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Open DeskTwin → Pair on your computer and hold the code inside the frame.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const inset = 6.0;
    const len = 34.0;
    final l = inset;
    final t = inset;
    final r = size.width - inset;
    final b = size.height - inset;

    final path = Path()
      // top-left
      ..moveTo(l, t + len)
      ..lineTo(l, t)
      ..lineTo(l + len, t)
      // top-right
      ..moveTo(r - len, t)
      ..lineTo(r, t)
      ..lineTo(r, t + len)
      // bottom-right
      ..moveTo(r, b - len)
      ..lineTo(r, b)
      ..lineTo(r - len, b)
      // bottom-left
      ..moveTo(l + len, b)
      ..lineTo(l, b)
      ..lineTo(l, b - len);

    canvas.drawPath(path, paint);

    final dim = Paint()..color = Colors.black.withValues(alpha: 0.28);
    final hole = RRect.fromRectAndRadius(
      const Rect.fromLTWH(inset, inset, inset * 2, inset * 2),
      const Radius.circular(2),
    );
    // Subtle inner hairline to help focus without boxing in the camera.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(inset + 8, inset + 8, size.width - (inset + 8) * 2,
            size.height - (inset + 8) * 2),
        const Radius.circular(18),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    dim.color = const Color(0x00000000);
    canvas.drawRRect(hole, dim);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
