import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/pairing_manager.dart';
import '../../engine/sync_engine.dart';
import '../theme.dart';

const double kContentMaxWidth = 1120;

/// Consistent page rhythm for compact Android and wide desktop windows.
EdgeInsets appPagePadding(
  BuildContext context, {
  double top = 8,
  double bottom = 28,
}) {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  return EdgeInsets.fromLTRB(
    wide ? 32 : 18,
    top,
    wide ? 32 : 18,
    bottom,
  );
}

/// Bespoke BickySync mark: two linked nodes on a signal bridge.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _AppMarkPainter()),
    );
  }
}

class _AppMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bg = Paint()..color = AppTheme.accent;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(w * 0.29),
      ),
      bg,
    );

    final left = Offset(w * 0.27, h * 0.64);
    final right = Offset(w * 0.73, h * 0.36);

    final lower = Paint()
      ..color = AppTheme.accentInk.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.07
      ..strokeCap = StrokeCap.round;
    final lowerPath = Path()
      ..moveTo(right.dx, right.dy)
      ..quadraticBezierTo(w * 0.56, h * 0.86, left.dx, left.dy);
    canvas.drawPath(lowerPath, lower);

    final upper = Paint()
      ..color = AppTheme.accentInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..strokeCap = StrokeCap.round;
    final upperPath = Path()
      ..moveTo(left.dx, left.dy)
      ..quadraticBezierTo(w * 0.43, h * 0.14, right.dx, right.dy);
    canvas.drawPath(upperPath, upper);

    final node = Paint()..color = AppTheme.accentInk;
    canvas.drawCircle(left, w * 0.085, node);
    canvas.drawCircle(right, w * 0.085, node);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.live,
    required this.label,
    this.onTap,
    this.compact = false,
  });

  final bool live;
  final String label;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = live ? AppTheme.accent : AppTheme.warning;
    final content = Container(
      height: compact ? 34 : 38,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
      decoration: BoxDecoration(
        color: live
            ? AppTheme.accent.withValues(alpha: 0.12)
            : AppTheme.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: live
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.55),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppTheme.bodyFamily,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: live ? AppTheme.accent : AppTheme.warning,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = AppTheme.surface,
    this.borderColor = AppTheme.border,
    this.radius = 22,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor),
    );
    Widget content = padding == null ? child : Padding(padding: padding!, child: child);
    if (onTap != null) {
      content = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: content,
      );
    }
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.only(bottom: 10, top: 4),
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 4),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary)),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 16),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class GlyphTile extends StatelessWidget {
  const GlyphTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.iconSize = 22,
    this.solid = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: solid ? color : color.withValues(alpha: 0.26),
        ),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: solid ? AppTheme.accentInk : color,
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.color = AppTheme.textSecondary,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.monoFamily,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlyphTile(icon: icon, color: AppTheme.accent, size: 56, iconSize: 26),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PeerChoiceStrip extends StatelessWidget {
  const PeerChoiceStrip({
    super.key,
    this.label = 'Send to',
    required this.sessions,
    required this.selectedId,
    required this.onSelected,
  });

  final String label;
  final List<PeerSessionState> sessions;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.textMuted,
                  fontSize: 10,
                ),
          ),
          const SizedBox(width: 10),
          ...sessions.map((s) {
            final selected = selectedId == s.deviceId;
            final badge = s.isUsb ? 'USB' : (s.isRelayed ? 'Relay' : 'LAN');
            final dotColor = s.isUsb
                ? AppTheme.accent
                : (s.isRelayed ? AppTheme.accentCyan : AppTheme.accent);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: selected,
                showCheckmark: false,
                visualDensity: VisualDensity.standard,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                side: BorderSide(
                  color: selected ? AppTheme.accent : AppTheme.border,
                ),
                avatar: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                label: Text(
                  '${s.name} · $badge',
                  style: TextStyle(
                    fontFamily: AppTheme.bodyFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppTheme.accent : AppTheme.textPrimary,
                  ),
                ),
                onSelected: (_) => onSelected(s.deviceId),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Reusable pairing verification card shown on Home, Pair and More.
class PairingApprovalCard extends StatelessWidget {
  const PairingApprovalCard({
    super.key,
    required this.request,
    required this.onAccept,
    required this.onDecline,
  });

  final PendingPairingRequest request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: const Color(0xFF182312),
      borderColor: AppTheme.accent.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GlyphTile(
                icon: Icons.verified_user_rounded,
                color: AppTheme.accent,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.isIncoming
                          ? '${request.name} wants to pair'
                          : 'Confirm the code on ${request.name}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      request.isIncoming
                          ? 'Only approve if this is your device.'
                          : 'Waiting for the other device to approve.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!request.isIncoming)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.bg.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VERIFICATION CODE',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 9.5,
                        color: AppTheme.textMuted,
                      ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  request.formattedCode,
                  style: const TextStyle(
                    fontFamily: AppTheme.monoFamily,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.5,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Check that both screens show the same six digits.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (request.isIncoming) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: onAccept,
                    icon: const Icon(Icons.check_rounded, size: 19),
                    label: const Text('Pair & trust'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Large tappable row used on the More hub.
class AppListAction extends StatelessWidget {
  const AppListAction({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          GlyphTile(icon: icon, color: iconColor, size: 46, iconSize: 23),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 20,
            color: AppTheme.textMuted,
          ),
        ],
      ),
    );
  }
}

/// Subtle concentric arcs used behind hero content.
class SignalArcsPainter extends CustomPainter {
  const SignalArcsPainter({required this.color, this.origin = const Offset(1, 0)});

  final Color color;
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * origin.dx, size.height * origin.dy);
    for (var i = 1; i <= 5; i++) {
      final radius = size.shortestSide * 0.2 * i;
      final paint = Paint()
        ..color = color.withValues(alpha: 0.12 - (i * 0.014))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        math.pi * 0.5,
        math.pi * 0.5,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SignalArcsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.origin != origin;
}
