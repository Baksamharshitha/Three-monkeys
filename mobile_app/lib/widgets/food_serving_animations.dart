import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Soft rising aromatic steam wisps for freshly served hot meals.
class RisingSteamOverlay extends StatefulWidget {
  final double width;
  final double height;
  final Color color;

  const RisingSteamOverlay({
    super.key,
    this.width = 140,
    this.height = 68,
    this.color = Colors.white,
  });

  @override
  State<RisingSteamOverlay> createState() => _RisingSteamOverlayState();
}

class _RisingSteamOverlayState extends State<RisingSteamOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => CustomPaint(
          size: Size(widget.width, widget.height),
          painter: _SteamPainter(_ctrl.value, widget.color),
        ),
      ),
    );
  }
}

class _SteamPainter extends CustomPainter {
  final double progress;
  final Color baseColor;

  _SteamPainter(this.progress, this.baseColor);

  @override
  void paint(Canvas canvas, Size size) {
    final offsets = [0.22, 0.5, 0.78];
    for (int i = 0; i < offsets.length; i++) {
      final t = (progress + i * 0.33) % 1.0;
      final startX = size.width * offsets[i];
      final bottomY = size.height * (0.95 - t * 0.45);
      final topY = max(4.0, bottomY - size.height * 0.42);
      final alpha = sin(t * pi) * 0.52;

      final paint = Paint()
        ..color = baseColor.withValues(alpha: alpha.clamp(0.0, 0.6))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;

      final path = Path()..moveTo(startX, bottomY);
      final sway = sin((t * 2 * pi) + i) * 9.0;
      path.cubicTo(
        startX + sway,
        (bottomY + topY) * 0.62,
        startX - sway,
        (bottomY + topY) * 0.38,
        startX + sway * 0.5,
        topY,
      );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SteamPainter old) => old.progress != progress;
}

/// Interactive or auto-opening silver/blue serving cloche dome that lifts up to reveal the meal plate.
class ClocheServeReveal extends StatefulWidget {
  final Widget child;
  final double size;
  final bool autoLift;

  const ClocheServeReveal({
    super.key,
    required this.child,
    this.size = 200,
    this.autoLift = true,
  });

  @override
  State<ClocheServeReveal> createState() => _ClocheServeRevealState();
}

class _ClocheServeRevealState extends State<ClocheServeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _liftCurve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _liftCurve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    if (widget.autoLift) {
      Future.delayed(const Duration(milliseconds: 180), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _replayServe() {
    _ctrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _replayServe,
      child: SizedBox(
        width: widget.size + 28,
        height: widget.size + 44,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Plate scales & settles smoothly as cloche lifts
            AnimatedBuilder(
              animation: _liftCurve,
              builder: (context, child) {
                final v = _liftCurve.value.clamp(0.0, 1.2);
                return Transform.scale(
                  scale: 0.86 + 0.14 * min(1.0, v),
                  child: child,
                );
              },
              child: widget.child,
            ),
            // Rising hot steam once cloche lifts
            Positioned(
              top: 0,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, child) => Opacity(
                  opacity: _ctrl.value > 0.45 ? ((_ctrl.value - 0.45) / 0.55) : 0.0,
                  child: child,
                ),
                child: const RisingSteamOverlay(width: 150, height: 64),
              ),
            ),
            // Lifting Cloche Lid Dome
            AnimatedBuilder(
              animation: _liftCurve,
              builder: (context, _) {
                final t = _ctrl.value;
                final liftY = -88.0 * _liftCurve.value;
                final opacity = (1.0 - max(0.0, (t - 0.35) / 0.65)).clamp(0.0, 1.0);
                if (opacity <= 0.01) return const SizedBox.shrink();
                return Transform.translate(
                  offset: Offset(0, liftY),
                  child: Opacity(
                    opacity: opacity,
                    child: CustomPaint(
                      size: Size(widget.size * 0.92, widget.size * 0.52),
                      painter: _ClochePainter(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ClochePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    // Handle knob
    canvas.drawCircle(
      Offset(centerX, 12),
      9,
      Paint()..color = AppColors.amber,
    );
    // Dome gradient
    final domeRect = Rect.fromLTWH(8, 16, size.width - 16, size.height * 1.45);
    final domePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEFF4FC), Color(0xFF9FB4D8), AppColors.navyDeep],
      ).createShader(domeRect);

    final domePath = Path()
      ..moveTo(8, size.height - 6)
      ..arcTo(
        Rect.fromLTWH(8, 18, size.width - 16, (size.height - 24) * 2),
        pi,
        pi,
        false,
      )
      ..close();
    canvas.drawPath(domePath, domePaint);

    // Rim highlight
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height - 10, size.width, 10),
        const Radius.circular(6),
      ),
      Paint()..color = AppColors.amber,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Gentle staggered entrance wrapper so cards slide in smoothly like dishes placed on a table.
class PlatedEntrance extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const PlatedEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  @override
  State<PlatedEntrance> createState() => _PlatedEntranceState();
}

class _PlatedEntranceState extends State<PlatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}
