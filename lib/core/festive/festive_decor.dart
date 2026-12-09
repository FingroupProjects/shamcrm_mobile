import 'dart:math' as math;

import 'package:crm_task_manager/core/festive/festive_clock.dart';
import 'package:flutter/material.dart';

/// Снеговик для пустых списков.
class Snowman extends StatelessWidget {
  const Snowman({super.key, this.height = 56});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size(height * 0.78, height),
        painter: _SnowmanPainter(
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _SnowmanPainter extends CustomPainter {
  const _SnowmanPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final snow = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, Color(0xFFD9E4F5)],
      ).createShader(Offset.zero & size);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF9FB3D1).withValues(alpha: isDark ? 0.4 : 0.7);
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    final bottom = Offset(cx, h * 0.74);
    final middle = Offset(cx, h * 0.45);
    final head = Offset(cx, h * 0.22);
    final rBottom = w * 0.40;
    final rMiddle = w * 0.30;
    final rHead = w * 0.22;

    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, h * 0.97), width: w * 0.9, height: h * 0.06),
      shadow,
    );
    for (final (center, r) in [
      (bottom, rBottom),
      (middle, rMiddle),
      (head, rHead)
    ]) {
      canvas.drawCircle(center, r, snow);
      canvas.drawCircle(center, r, outline);
    }

    // Шарф.
    final scarf = Paint()..color = const Color(0xFFE53935);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, head.dy + rHead * 0.95),
          width: rHead * 2.1,
          height: h * 0.05,
        ),
        Radius.circular(h * 0.025),
      ),
      scarf,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + rHead * 0.35, head.dy + rHead, w * 0.09, h * 0.12),
        Radius.circular(h * 0.02),
      ),
      scarf,
    );

    final coal = Paint()..color = const Color(0xFF2B2F36);
    canvas.drawCircle(
        Offset(cx - rHead * 0.38, head.dy - rHead * 0.2), w * 0.03, coal);
    canvas.drawCircle(
        Offset(cx + rHead * 0.38, head.dy - rHead * 0.2), w * 0.03, coal);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(cx, middle.dy - rMiddle * 0.4 + i * rMiddle * 0.42),
        w * 0.032,
        coal,
      );
    }

    final nose = Path()
      ..moveTo(cx, head.dy - rHead * 0.02)
      ..lineTo(cx + rHead * 0.85, head.dy + rHead * 0.12)
      ..lineTo(cx, head.dy + rHead * 0.2)
      ..close();
    canvas.drawPath(nose, Paint()..color = const Color(0xFFFF8F00));
  }

  @override
  bool shouldRepaint(_SnowmanPainter old) => old.isDark != isDark;
}

/// Гирлянда во всю ширину: провисающий провод и мерцающие лампочки.
class FestiveGarland extends StatelessWidget {
  const FestiveGarland({super.key, this.height = 34});

  final double height;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: _GarlandPainter(
            clock: animate ? FestiveClock.instance : null,
            isDark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    );
  }
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter({required this.clock, required this.isDark})
      : super(repaint: clock);

  final FestiveClock? clock;
  final bool isDark;

  static const List<Color> _colors = [
    Color(0xFFE53935),
    Color(0xFFFFC107),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
    Color(0xFFAB47BC),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const spans = 4;
    final spanWidth = size.width / spans;
    const top = 2.0;
    final sag = size.height * 0.45;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = (isDark ? Colors.white : const Color(0xFF2E4636))
          .withValues(alpha: 0.45);

    final path = Path()..moveTo(0, top);
    for (var i = 0; i < spans; i++) {
      final x0 = spanWidth * i;
      path.quadraticBezierTo(
          x0 + spanWidth / 2, top + sag * 2, x0 + spanWidth, top);
    }
    canvas.drawPath(path, wire);

    final t = clock?.seconds;
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final bulb = Paint();
    var index = 0;
    for (var span = 0; span < spans; span++) {
      for (var k = 1; k <= 5; k++) {
        final u = k / 6;
        final x = spanWidth * (span + u);
        // Точка на параболе пролёта.
        final y = top + sag * 2 * 2 * u * (1 - u);
        final color = _colors[index % _colors.length];
        final level = t == null
            ? 1.0
            : 0.3 + 0.7 * (0.5 + 0.5 * math.sin(t * 2.1 - index * 0.9));
        final center = Offset(x, y + 5);
        canvas.drawLine(Offset(x, y), center.translate(0, -3), wire);
        canvas.drawCircle(
            center, 7, glow..color = color.withValues(alpha: 0.5 * level));
        canvas.drawOval(
          Rect.fromCenter(center: center, width: 6, height: 8),
          bulb..color = Color.lerp(color.withValues(alpha: 0.5), color, level)!,
        );
        canvas.drawCircle(
          center.translate(-1, -1.5),
          1,
          bulb..color = Colors.white.withValues(alpha: 0.75),
        );
        index++;
      }
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) =>
      old.clock != clock || old.isDark != isDark;
}

/// Сугроб по нижнему краю экрана, под кнопками навигации.
class SnowDrift extends StatelessWidget {
  const SnowDrift({super.key, this.height = 18});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _DriftPainter(
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _DriftPainter extends CustomPainter {
  const _DriftPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final random = math.Random(7);
    final path = Path()..moveTo(0, h);
    path.lineTo(0, h * 0.55);
    var x = 0.0;
    while (x < w) {
      final step = 40 + random.nextDouble() * 50;
      final peak = h * (0.05 + random.nextDouble() * 0.4);
      path.quadraticBezierTo(x + step / 2, peak, x + step, h * 0.5);
      x += step;
    }
    path
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      path.shift(const Offset(0, -1)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.3 : 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.85 : 0.95),
            (isDark ? const Color(0xFFBFD0EA) : const Color(0xFFDDE8F8))
                .withValues(alpha: isDark ? 0.75 : 0.95),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.isDark != isDark;
}
