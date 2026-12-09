import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Короткая метель: колпак на аватаре запускает её долгим нажатием.
abstract final class SnowStorm {
  static const Duration length = Duration(seconds: 3);
  static DateTime? _startedAt;

  static void start() => _startedAt = DateTime.now();

  /// 0 — тихо, 1 — разгар. Плавно нарастает и стихает.
  static double intensity() {
    final startedAt = _startedAt;
    if (startedAt == null) return 0;
    final ms = DateTime.now().difference(startedAt).inMilliseconds;
    final total = length.inMilliseconds;
    if (ms >= total) {
      _startedAt = null;
      return 0;
    }
    if (ms < 400) return ms / 400;
    if (ms > total - 900) return (total - ms) / 900;
    return 1;
  }

  /// Секунды с начала метели — для косого ветра.
  static double elapsed() {
    final startedAt = _startedAt;
    if (startedAt == null) return 0;
    return DateTime.now().difference(startedAt).inMilliseconds / 1000;
  }
}

/// Мелкий снег поверх обоев, под содержимым экранов.
/// Положение каждой снежинки — функция времени, поэтому кадр стоит
/// одного прохода по списку и не трогает дерево виджетов.
class SnowfallLayer extends StatefulWidget {
  const SnowfallLayer({super.key});

  @override
  State<SnowfallLayer> createState() => _SnowfallLayerState();
}

class _SnowfallLayerState extends State<SnowfallLayer>
    with SingleTickerProviderStateMixin {
  static const Duration _cycle = Duration(minutes: 10);
  static final List<_Flake> _flakes = _Flake.generate(42, seed: 2026);
  static final List<_Flake> _stormFlakes = _Flake.generate(150, seed: 31);

  late final AnimationController _clock =
      AnimationController(vsync: this, duration: _cycle);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SnowPainter(
            clock: _clock,
            flakes: _flakes,
            stormFlakes: _stormFlakes,
            seconds: _cycle.inSeconds.toDouble(),
            isDark: isDark,
          ),
        ),
      ),
    );
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.sway,
    required this.swaySpeed,
    required this.phase,
    required this.alpha,
  });

  final double x;
  final double y;
  final double radius;
  final double speed;
  final double sway;
  final double swaySpeed;
  final double phase;
  final double alpha;

  static List<_Flake> generate(int count, {required int seed}) {
    final random = math.Random(seed);
    return List.generate(count, (_) {
      final depth = random.nextDouble();
      return _Flake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        // Крупные ближе: падают быстрее и ярче — даёт глубину.
        radius: 0.8 + depth * 1.8,
        speed: 10 + depth * 28,
        sway: 6 + random.nextDouble() * 16,
        swaySpeed: 0.25 + random.nextDouble() * 0.6,
        phase: random.nextDouble() * math.pi * 2,
        alpha: 0.35 + depth * 0.5,
      );
    }, growable: false);
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.clock,
    required this.flakes,
    required this.stormFlakes,
    required this.seconds,
    required this.isDark,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final List<_Flake> flakes;
  final List<_Flake> stormFlakes;
  final double seconds;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = clock.value * seconds;
    final height = size.height + 20;
    // На светлом фоне белый снег не виден — берём холодный голубой.
    final base = isDark ? Colors.white : const Color(0xFF9FB8E6);
    final paint = Paint();
    final alphaScale = isDark ? 0.85 : 0.75;

    for (final flake in flakes) {
      final y = (flake.y * height + flake.speed * t) % height - 10;
      final x = flake.x * size.width +
          math.sin(t * flake.swaySpeed + flake.phase) * flake.sway;
      _drawFlake(canvas, paint, Offset(x, y), flake, base, alphaScale);
    }

    final storm = SnowStorm.intensity();
    if (storm <= 0) return;
    // Метельные хлопья появляются с прозрачности, поэтому ветер и
    // ускорение у них не дают рывков.
    final gust = SnowStorm.elapsed();
    final width = size.width + 80;
    for (final flake in stormFlakes) {
      final y = (flake.y * height + flake.speed * 4 * (t + gust)) % height - 10;
      final x =
          (flake.x * width + gust * 140 + flake.speed * gust) % width - 40;
      _drawFlake(
        canvas,
        paint,
        Offset(x, y),
        flake,
        base,
        alphaScale * storm,
      );
    }
  }

  void _drawFlake(
    Canvas canvas,
    Paint paint,
    Offset center,
    _Flake flake,
    Color base,
    double alphaScale,
  ) {
    paint
      ..color = base.withValues(alpha: flake.alpha * alphaScale)
      ..maskFilter = flake.radius > 2
          ? const MaskFilter.blur(BlurStyle.normal, 0.8)
          : null;
    canvas.drawCircle(center, flake.radius, paint);
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.isDark != isDark;
}
