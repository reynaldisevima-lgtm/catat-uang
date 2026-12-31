import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';

/// Playful spring-bouncing icon for navigation tabs and action buttons.
class BouncyNavIcon extends StatelessWidget {
  const BouncyNavIcon({
    super.key,
    required this.icon,
    required this.selected,
    required this.activeColor,
    this.inactiveColor,
    this.size = 24,
  });

  final IconData icon;
  final bool selected;
  final Color activeColor;
  final Color? inactiveColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final resolvedInactive = inactiveColor ?? PastelColors.muted;
    return TweenAnimationBuilder<double>(
      key: ValueKey<bool>(selected),
      tween: Tween<double>(begin: selected ? 0.72 : 1.0, end: selected ? 1.12 : 1.0),
      duration: Duration(milliseconds: selected ? 460 : 180),
      curve: selected ? Curves.elasticOut : Curves.easeOut,
      builder: (context, scale, child) {
        return Transform.translate(
          offset: Offset(0, selected ? -1.5 : 0),
          child: Transform.scale(
            scale: scale,
            child: Icon(
              icon,
              size: size,
              color: selected ? activeColor : resolvedInactive,
            ),
          ),
        );
      },
    );
  }
}

/// Receipt icon with a smooth animated laser-scan beam sweeping up and down.
class AnimatedScanReceiptIcon extends StatefulWidget {
  const AnimatedScanReceiptIcon({
    super.key,
    this.size = 22,
    this.color,
    this.beamColor = const Color(0xFF14B8A6),
  });

  final double size;
  final Color? color;
  final Color beamColor;

  @override
  State<AnimatedScanReceiptIcon> createState() =>
      _AnimatedScanReceiptIconState();
}

class _AnimatedScanReceiptIconState extends State<AnimatedScanReceiptIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedColor = widget.color ?? PastelColors.mintDeep;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final dy = 3 + (_controller.value * (widget.size - 8));
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.receipt_long_rounded,
                size: widget.size,
                color: resolvedColor,
              ),
              Positioned(
                top: dy,
                left: 0,
                right: 0,
                child: Container(
                  height: 2.2,
                  decoration: BoxDecoration(
                    color: widget.beamColor,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: widget.beamColor.withValues(alpha: 0.65),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Smooth count-up Rupiah display that animates whenever the amount changes.
class AnimatedBalanceText extends StatelessWidget {
  const AnimatedBalanceText({
    super.key,
    required this.amount,
    required this.style,
    this.showSign = false,
  });

  final int amount;
  final TextStyle style;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    if (IdFormatters.maskAmounts) {
      return Text(
        IdFormatters.rupiah(amount, showSign: showSign),
        style: style,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount.toDouble()),
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (context, val, _) {
        return Text(
          IdFormatters.rupiah(val.round(), showSign: showSign),
          style: style,
        );
      },
    );
  }
}

/// Adorable floating Playful Pastel mascot that wiggles and bursts confetti on tap.
class AnimatedPastelMascot extends StatefulWidget {
  const AnimatedPastelMascot({
    super.key,
    this.size = 64,
    this.enableTapBurst = true,
  });

  final double size;
  final bool enableTapBurst;

  @override
  State<AnimatedPastelMascot> createState() => _AnimatedPastelMascotState();
}

class _AnimatedPastelMascotState extends State<AnimatedPastelMascot>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _burstCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _triggerCelebration() {
    if (!widget.enableTapBurst) return;
    HapticFeedback.lightImpact();
    _burstCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _triggerCelebration,
      child: SizedBox(
        width: widget.size + 12,
        height: widget.size + 12,
        child: AnimatedBuilder(
          animation: Listenable.merge([_floatCtrl, _burstCtrl]),
          builder: (context, child) {
            final bob = math.sin(_floatCtrl.value * math.pi) * -3.5;
            final burst = _burstCtrl.value;
            final wiggle = burst > 0 && burst < 1
                ? math.sin(burst * math.pi * 4) * 0.12 * (1 - burst)
                : 0.0;
            final pop = burst > 0 && burst < 1
                ? 1.0 + math.sin(burst * math.pi) * 0.12
                : 1.0;

            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (burst > 0 && burst < 1)
                  CustomPaint(
                    size: Size(widget.size + 24, widget.size + 24),
                    painter: _SparkleBurstPainter(progress: burst),
                  ),
                Transform.translate(
                  offset: Offset(0, bob),
                  child: Transform.rotate(
                    angle: wiggle,
                    child: Transform.scale(
                      scale: pop,
                      child: child,
                    ),
                  ),
                ),
              ],
            );
          },
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.size * 0.3),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD97706).withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.size * 0.27),
              child: Image.asset(
                'assets/images/mascot_pastel.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SparkleBurstPainter extends CustomPainter {
  _SparkleBurstPainter({required this.progress});

  final double progress;

  static const List<Color> _colors = [
    Color(0xFFF59E0B),
    Color(0xFF10B981),
    Color(0xFFEC4899),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFF97316),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxDist = size.width * 0.56;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (int i = 0; i < 10; i++) {
      final angle = (math.pi * 2 * i) / 10;
      final dist = maxDist * Curves.easeOut.transform(progress);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: opacity);
      canvas.drawCircle(pos, 3.8 * (1 - progress * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
