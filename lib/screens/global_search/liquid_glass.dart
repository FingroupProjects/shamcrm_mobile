import 'dart:ui';

import 'package:flutter/material.dart';

/// Liquid Glass как в iOS 26: размытие с усиленной насыщенностью,
/// лёгкая заливка, блик сверху и светящаяся кромка вместо рамки.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    required this.radius,
    this.tint = 1,
  });

  final Widget child;
  final double radius;

  /// Множитель плотности заливки: 1 — стандарт, больше — менее прозрачно.
  final double tint;

  static final ColorFilter _saturate = ColorFilter.matrix(_saturation(1.7));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = BorderRadius.circular(radius);
    final fill = (isDark ? 0.10 : 0.34) * tint;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: _saturate,
            inner: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          ),
          child: CustomPaint(
            foregroundPainter: _RimPainter(radius: radius, isDark: isDark),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: (fill + 0.10).clamp(0, 1)),
                    Colors.white.withValues(alpha: fill.clamp(0, 1)),
                  ],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  static List<double> _saturation(double s) {
    const r = 0.2126, g = 0.7152, b = 0.0722;
    final i = 1 - s;
    return [
      r * i + s, g * i, b * i, 0, 0, //
      r * i, g * i + s, b * i, 0, 0, //
      r * i, g * i, b * i + s, 0, 0, //
      0, 0, 0, 1, 0,
    ];
  }
}

/// Кромка светится сверху-слева и снизу-справа и гаснет посередине —
/// так стекло ловит свет, а сплошной обводки нет.
class _RimPainter extends CustomPainter {
  const _RimPainter({required this.radius, required this.isDark});

  final double radius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.45 : 0.9),
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: isDark ? 0.22 : 0.55),
        ],
        stops: const [0, 0.35, 0.65, 1],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.radius != radius || old.isDark != isDark;
}
