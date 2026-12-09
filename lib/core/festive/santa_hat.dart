import 'dart:math' as math;

import 'package:crm_task_manager/core/festive/snowfall_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Колпак Деда Мороза, нарисованный кодом — чётко на любом размере.
/// Долгое нажатие: колпак подпрыгивает и начинается метель.
class SantaHat extends StatefulWidget {
  const SantaHat({super.key, this.width = 30, this.angle = -0.32, this.onTap});

  final double width;
  final double angle;

  /// Колпак лежит поверх аватара — обычное нажатие отдаём ему.
  final VoidCallback? onTap;

  @override
  State<SantaHat> createState() => _SantaHatState();
}

class _SantaHatState extends State<SantaHat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _celebrate() {
    HapticFeedback.mediumImpact();
    _bounce.forward(from: 0);
    SnowStorm.start();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: _celebrate,
      child: AnimatedBuilder(
        animation: _bounce,
        builder: (context, child) {
          final v = _bounce.value;
          final jump = -math.sin(v * math.pi) * widget.width * 0.35;
          final wobble = math.sin(v * math.pi * 3) * 0.3 * (1 - v);
          return Transform.translate(
            offset: Offset(0, jump),
            child: Transform.rotate(angle: widget.angle + wobble, child: child),
          );
        },
        child: CustomPaint(
          size: Size(widget.width, widget.width * 0.86),
          painter: const _SantaHatPainter(),
        ),
      ),
    );
  }
}

class _SantaHatPainter extends CustomPainter {
  const _SantaHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);

    final body = Path()
      ..moveTo(0.10 * w, 0.80 * h)
      ..cubicTo(0.12 * w, 0.30 * h, 0.45 * w, 0.02 * h, 0.78 * w, 0.12 * h)
      ..cubicTo(0.90 * w, 0.16 * h, 0.96 * w, 0.30 * h, 0.93 * w, 0.48 * h)
      ..lineTo(0.85 * w, 0.46 * h)
      ..cubicTo(0.84 * w, 0.34 * h, 0.76 * w, 0.27 * h, 0.66 * w, 0.30 * h)
      ..cubicTo(0.74 * w, 0.48 * h, 0.80 * w, 0.66 * h, 0.84 * w, 0.80 * h)
      ..close();

    canvas.drawPath(
      body.shift(const Offset(0, 1)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF44336), Color(0xFFB71C1C)],
        ).createShader(Offset.zero & size),
    );

    final fur = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Color(0xFFE2E8F0)],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(p(0.02, 0.70), p(0.94, 0.98)),
        Radius.circular(h * 0.14),
      ),
      fur,
    );
    canvas.drawCircle(p(0.90, 0.50), w * 0.11, fur);
  }

  @override
  bool shouldRepaint(_SantaHatPainter old) => false;
}
