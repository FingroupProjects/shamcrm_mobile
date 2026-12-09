import 'dart:math' as math;

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/app/app_keys.dart';
import 'package:crm_task_manager/core/festive/festive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _Show { confetti, fireworks }

/// Салют поверх всего приложения. Нажатия проходят сквозь него.
abstract final class Celebration {
  static OverlayEntry? _entry;

  /// Успешная сделка или выполненная задача — короткое конфетти.
  static void confetti() => _show(_Show.confetti);

  /// Полночь Нового года и финал «Итогов года».
  static void fireworks() => _show(_Show.fireworks);

  static Future<void> dealStatusChanged(
    ApiService api,
    List<int> statusIds,
  ) async {
    if (!Festive.enabled) return;
    try {
      final statuses = await api.getDealStatuses();
      if (statuses.any((s) => s.isSuccess && statusIds.contains(s.id))) {
        confetti();
      }
    } catch (e) {
      debugPrint('Celebration: deal statuses failed: $e');
    }
  }

  static Future<void> taskStatusChanged(ApiService api, int statusId) async {
    if (!Festive.enabled) return;
    try {
      final statuses = await api.getTaskStatuses();
      if (statuses.any((s) => s.finalStep && s.id == statusId)) confetti();
    } catch (e) {
      debugPrint('Celebration: task statuses failed: $e');
    }
  }

  static void _show(_Show show) {
    if (!Festive.enabled) return;
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    _entry?.remove();
    HapticFeedback.mediumImpact();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CelebrationLayer(
        show: show,
        onDone: () {
          if (_entry != entry) return;
          entry.remove();
          _entry = null;
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }
}

class _CelebrationLayer extends StatefulWidget {
  const _CelebrationLayer({required this.show, required this.onDone});

  final _Show show;
  final VoidCallback onDone;

  @override
  State<_CelebrationLayer> createState() => _CelebrationLayerState();
}

class _CelebrationLayerState extends State<_CelebrationLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: widget.show == _Show.confetti
        ? const Duration(milliseconds: 2200)
        : const Duration(milliseconds: 4200),
  )
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    })
    ..forward();

  late final List<_Particle> _particles = widget.show == _Show.confetti
      ? _Particle.confetti(math.Random())
      : _Particle.fireworks(math.Random());

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _CelebrationPainter(
            time: _time,
            particles: _particles,
            seconds: _time.duration!.inMilliseconds / 1000,
          ),
        ),
      ),
    );
  }
}

const List<Color> _palette = [
  Color(0xFFE53935),
  Color(0xFFFFC107),
  Color(0xFF43A047),
  Color(0xFF1E88E5),
  Color(0xFFAB47BC),
  Color(0xFFFFFFFF),
];

class _Particle {
  const _Particle({
    required this.origin,
    required this.velocity,
    required this.color,
    required this.start,
    required this.life,
    required this.size,
    required this.spin,
    required this.isSpark,
  });

  /// Доли экрана: (0,0) — левый верх, (1,1) — правый низ.
  final Offset origin;

  /// Доли экрана в секунду.
  final Offset velocity;
  final Color color;
  final double start;
  final double life;
  final double size;
  final double spin;
  final bool isSpark;

  static List<_Particle> confetti(math.Random random) {
    return List.generate(110, (i) {
      final fromLeft = i.isEven;
      final angle =
          (fromLeft ? -1.05 : -2.09) + (random.nextDouble() - 0.5) * 0.7;
      final speed = 1.1 + random.nextDouble() * 0.7;
      return _Particle(
        origin: Offset(fromLeft ? -0.02 : 1.02, 0.95),
        velocity:
            Offset(math.cos(angle) * speed * 0.6, math.sin(angle) * speed),
        color: _palette[random.nextInt(_palette.length)],
        start: random.nextDouble() * 0.15,
        life: 1.8 + random.nextDouble() * 0.4,
        size: 5 + random.nextDouble() * 5,
        spin: (random.nextDouble() - 0.5) * 14,
        isSpark: false,
      );
    }, growable: false);
  }

  static List<_Particle> fireworks(math.Random random) {
    final particles = <_Particle>[];
    for (var burst = 0; burst < 6; burst++) {
      final center = Offset(
        0.15 + random.nextDouble() * 0.7,
        0.15 + random.nextDouble() * 0.35,
      );
      final color = _palette[random.nextInt(_palette.length - 1)];
      final start = burst * 0.5 + random.nextDouble() * 0.2;
      for (var i = 0; i < 46; i++) {
        final angle = i / 46 * math.pi * 2;
        final speed = 0.18 + random.nextDouble() * 0.12;
        particles.add(_Particle(
          origin: center,
          velocity: Offset(math.cos(angle) * speed, math.sin(angle) * speed),
          color: i.isEven ? color : Colors.white,
          start: start,
          life: 1.3 + random.nextDouble() * 0.4,
          size: 1.6 + random.nextDouble() * 1.4,
          spin: 0,
          isSpark: true,
        ));
      }
    }
    return particles;
  }
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter({
    required this.time,
    required this.particles,
    required this.seconds,
  }) : super(repaint: time);

  final Animation<double> time;
  final List<_Particle> particles;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final now = time.value * seconds;
    final paint = Paint();
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    for (final p in particles) {
      final t = now - p.start;
      if (t < 0 || t > p.life) continue;
      final fade = (1 - t / p.life).clamp(0.0, 1.0);

      if (p.isSpark) {
        // Искры тормозят воздухом и медленно оседают.
        final drag = (1 - math.exp(-2.2 * t)) / 2.2;
        final position = Offset(
          (p.origin.dx + p.velocity.dx * drag) * size.width,
          (p.origin.dy + p.velocity.dy * drag + 0.04 * t * t) * size.height,
        );
        canvas.drawCircle(
          position,
          p.size * 2.4,
          glow..color = p.color.withValues(alpha: 0.35 * fade),
        );
        canvas.drawCircle(
          position,
          p.size,
          paint..color = p.color.withValues(alpha: fade),
        );
        continue;
      }

      final position = Offset(
        (p.origin.dx + p.velocity.dx * t) * size.width,
        (p.origin.dy + p.velocity.dy * t + 0.75 * t * t) * size.height,
      );
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(p.spin * t);
      // Сплющивание по ширине имитирует вращение бумажки в воздухе.
      final flip = math.cos(p.spin * t * 0.7).abs() * 0.8 + 0.2;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size * flip,
          height: p.size * 0.55,
        ),
        paint..color = p.color.withValues(alpha: math.min(1, fade * 1.6)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter old) => false;
}
