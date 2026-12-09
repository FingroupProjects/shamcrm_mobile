import 'dart:math' as math;

import 'package:crm_task_manager/core/festive/festive_clock.dart';
import 'package:flutter/material.dart';

/// Снег, лежащий на верхнем крае капсулы шапки, и гирлянда на широких
/// капсулах. Рисуется только по краю, чтобы не задевать текст и кнопки.
/// С [clock] огоньки мерцают; без него горят ровно.
class FestiveCapsulePainter extends CustomPainter {
  FestiveCapsulePainter({
    required this.radius,
    required this.isDark,
    this.lights = true,
    this.clock,
  }) : super(repaint: clock);

  final double radius;
  final bool isDark;
  final bool lights;
  final FestiveClock? clock;

  static const List<Color> _bulbColors = [
    Color(0xFFE53935),
    Color(0xFFFFC107),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final corner = math.min(radius, size.height / 2);
    final rrect =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner));
    final straightStart = corner * 0.7;
    final straightEnd = size.width - straightStart;

    _paintSnow(canvas, size, rrect, straightStart, straightEnd);
    if (lights && size.width > size.height * 2.2) {
      _paintLights(canvas, straightStart + 6, straightEnd - 6);
    }
  }

  void _paintSnow(
    Canvas canvas,
    Size size,
    RRect rrect,
    double straightStart,
    double straightEnd,
  ) {
    // Полоса между капсулой, поднятой вверх, и капсулой, опущенной вниз:
    // сверху толще, к бокам сходит на нет — как настоящий сугроб.
    final outer = Path()
      ..addRRect(rrect.shift(const Offset(0, -2.2)).inflate(0.6));
    final inner = Path()..addRRect(rrect.shift(const Offset(0, 3.2)));
    var snow = Path.combine(PathOperation.difference, outer, inner);

    if (straightEnd - straightStart > 12) {
      final random = math.Random(size.width.round());
      final lumps = Path();
      for (var x = straightStart;
          x < straightEnd;
          x += 9 + random.nextDouble() * 10) {
        lumps.addOval(Rect.fromCircle(
          center: Offset(x, -0.6),
          radius: 2.2 + random.nextDouble() * 1.8,
        ));
      }
      snow = Path.combine(PathOperation.union, snow, lumps);
    }
    snow = Path.combine(
      PathOperation.intersect,
      snow,
      Path()
        ..addRect(Rect.fromLTRB(-4, -10, size.width + 4, size.height * 0.42)),
    );

    canvas.drawPath(
      snow.shift(const Offset(0, 0.8)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.28 : 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    canvas.drawPath(
      snow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.95 : 1),
            isDark ? const Color(0xFFD5E2F5) : const Color(0xFFE3ECFA),
          ],
        ).createShader(Rect.fromLTWH(0, -5, size.width, 10)),
    );
  }

  void _paintLights(Canvas canvas, double start, double end) {
    final count = ((end - start) / 30).floor();
    if (count < 2) return;
    final step = (end - start) / count;
    const wireY = 2.5;
    const sag = 3.5;

    final wire = Path()..moveTo(start, wireY);
    for (var i = 0; i < count; i++) {
      final x0 = start + step * i;
      wire.quadraticBezierTo(x0 + step / 2, wireY + sag * 2, x0 + step, wireY);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = (isDark ? Colors.white : const Color(0xFF2E4636))
            .withValues(alpha: 0.35),
    );

    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final bulb = Paint();
    final t = clock?.seconds;
    for (var i = 0; i < count; i++) {
      final center = Offset(start + step * i + step / 2, wireY + sag + 2);
      final color = _bulbColors[i % _bulbColors.length];
      // Соседние лампочки в разной фазе — огонёк «бежит» по гирлянде.
      final glowLevel = t == null
          ? 1.0
          : 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2.4 - i * 1.3));
      canvas.drawCircle(
        center,
        4,
        glow..color = color.withValues(alpha: 0.5 * glowLevel),
      );
      canvas.drawCircle(
        center,
        2.2,
        bulb
          ..color =
              Color.lerp(color.withValues(alpha: 0.55), color, glowLevel)!,
      );
      canvas.drawCircle(
        center.translate(-0.7, -0.7),
        0.7,
        bulb..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(FestiveCapsulePainter old) =>
      old.radius != radius ||
      old.isDark != isDark ||
      old.lights != lights ||
      old.clock != clock;
}
