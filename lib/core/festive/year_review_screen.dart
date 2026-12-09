import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/festive/celebration.dart';
import 'package:crm_task_manager/core/festive/festive_strings.dart';
import 'package:crm_task_manager/core/festive/snowfall_layer.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/services/app_shortcuts_service.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «Итоги года» в стиле сторис: цифры пользователя и поздравление.
class YearReviewScreen extends StatefulWidget {
  const YearReviewScreen({super.key, required this.year});

  final int year;

  static Future<void> open(BuildContext context, int year) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => YearReviewScreen(year: year),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 1.06, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  State<YearReviewScreen> createState() => _YearReviewScreenState();
}

class _YearStats {
  double? leads;
  double? deals;
  double? sum;
  double? conversion;
  int? tasksDone;
  int? bestMonth;
  String? favoriteAction;
  int favoriteCount = 0;
}

/// Палитра слайда: тёмная база и два цвета сияния.
class _Palette {
  const _Palette(this.base, this.glowA, this.glowB);

  final Color base;
  final Color glowA;
  final Color glowB;
}

const _intro =
    _Palette(Color(0xFF070B1F), Color(0xFF5B5BF7), Color(0xFFE0408A));
const _leads =
    _Palette(Color(0xFF041A1F), Color(0xFF14B8A6), Color(0xFF3B82F6));
const _deals =
    _Palette(Color(0xFF1A0710), Color(0xFFF43F5E), Color(0xFFF59E0B));
const _conversion =
    _Palette(Color(0xFF06170D), Color(0xFF22C55E), Color(0xFF06B6D4));
const _tasks =
    _Palette(Color(0xFF120A24), Color(0xFF8B5CF6), Color(0xFFEC4899));
const _favorite =
    _Palette(Color(0xFF0B1226), Color(0xFF0EA5E9), Color(0xFFA855F7));
const _finale =
    _Palette(Color(0xFF16060A), Color(0xFFEF4444), Color(0xFF16A34A));

class _YearReviewScreenState extends State<YearReviewScreen>
    with TickerProviderStateMixin {
  _YearStats? _stats;
  int _index = 0;

  /// Полоска текущего слайда; по её концу листаем дальше.
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) _go(1, auto: true);
    });

  /// Плавающее сияние на фоне.
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _progress.dispose();
    _drift.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<ApiService>();
    final stats = _YearStats();
    await Future.wait([
      () async {
        try {
          final data = await api.getDashboardStatisticsV2();
          stats
            ..leads = data.leads.count
            ..deals = data.deals.count
            ..sum = data.totalSum.count
            ..conversion = data.conversion.count;
        } catch (_) {}
      }(),
      () async {
        try {
          final months =
              (await api.getCompletedTasksChartV2()).monthlyCompleted;
          if (months.isEmpty) return;
          stats.tasksDone = months.fold<int>(0, (a, b) => a + b);
          var best = 0;
          for (var i = 1; i < months.length; i++) {
            if (months[i] > months[best]) best = i;
          }
          if (months[best] > 0) stats.bestMonth = best + 1;
        } catch (_) {}
      }(),
      () async {
        final prefs = await SharedPreferences.getInstance();
        const prefix = 'global_search_usage_';
        for (final key in prefs.getKeys()) {
          if (!key.startsWith(prefix)) continue;
          final count = prefs.getInt(key) ?? 0;
          if (count > stats.favoriteCount) {
            stats
              ..favoriteCount = count
              ..favoriteAction = key.substring(prefix.length);
          }
        }
      }(),
    ]);
    if (!mounted) return;
    setState(() => _stats = stats);
    _progress.forward(from: 0);
  }

  List<_SlideData> _slides(_YearStats s) {
    String t(String key) => FestiveStrings.of(context, key);
    final year = widget.year;
    final translate = AppLocalizations.of(context)!.translate;
    final favorite =
        s.favoriteAction == null ? null : ShakeAction.fromId(s.favoriteAction!);

    return [
      _SlideData(
        palette: _intro,
        emoji: '✨',
        title: t('review_intro_title').fill({'year': year}),
        caption: t('review_intro_hint'),
      ),
      if ((s.leads ?? 0) > 0)
        _SlideData(
          palette: _leads,
          emoji: '🧲',
          number: s.leads,
          label: t('review_leads'),
          caption: t('review_leads_hint'),
        ),
      if ((s.deals ?? 0) > 0)
        _SlideData(
          palette: _deals,
          emoji: '🤝',
          number: s.deals,
          label: t('review_deals'),
          caption: (s.sum ?? 0) > 0
              ? t('review_deals_sum').fill({'sum': _group(s.sum!)})
              : null,
        ),
      if ((s.conversion ?? 0) > 0)
        _SlideData(
          palette: _conversion,
          emoji: '🎯',
          number: s.conversion,
          suffix: '%',
          label: t('review_conversion'),
          caption: t('review_conversion_hint'),
        ),
      if ((s.tasksDone ?? 0) > 0)
        _SlideData(
          palette: _tasks,
          emoji: '✅',
          number: s.tasksDone!.toDouble(),
          label: t('review_tasks'),
          caption: s.bestMonth == null
              ? null
              : t('review_best_month').fill({
                  'month': FestiveStrings.month(context, s.bestMonth!),
                }),
        ),
      if (favorite != null && favorite != ShakeAction.none)
        _SlideData(
          palette: _favorite,
          emoji: '🔎',
          label: t('review_favorite'),
          title: AppShortcutsService.titleFor(favorite, translate),
          caption: t('review_favorite_hint').fill({'count': s.favoriteCount}),
        ),
      _SlideData(
        palette: _finale,
        emoji: '🎄',
        title: t('review_final_title').fill({'year': year + 1}),
        caption: t('review_final_hint'),
        action: t('review_close'),
      ),
    ];
  }

  void _go(int delta, {bool auto = false}) {
    final stats = _stats;
    if (stats == null) return;
    final count = _slides(stats).length;
    final next = _index + delta;
    if (next < 0) {
      _progress.forward(from: 0);
      return;
    }
    if (next >= count) {
      if (!auto) Navigator.of(context).pop();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _index = next);
    if (next == count - 1) {
      _progress.value = 1;
      Celebration.fireworks();
    } else {
      _progress.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final slides = stats == null ? const <_SlideData>[] : _slides(stats);
    final current = slides.isEmpty ? null : slides[_index];
    final palette = current?.palette ?? _intro;
    final topInset = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: palette.base,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final width = MediaQuery.sizeOf(context).width;
            _go(details.localPosition.dx < width * 0.3 ? -1 : 1);
          },
          // Удержание пальца ставит сторис на паузу.
          onLongPressStart: (_) => _progress.stop(),
          onLongPressEnd: (_) {
            if (_index < slides.length - 1) _progress.forward();
          },
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 300) {
              Navigator.of(context).pop();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                color: palette.base,
              ),
              _Aurora(drift: _drift, palette: palette),
              const SnowfallLayer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previous) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previous,
                    if (currentChild != null) currentChild
                  ],
                ),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                    child: child,
                  ),
                ),
                child: current == null
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : _Slide(
                        key: ValueKey(_index),
                        data: current,
                        onAction: () => Navigator.of(context).pop(),
                      ),
              ),
              if (slides.isNotEmpty)
                Positioned(
                  top: topInset + 10,
                  left: 14,
                  right: 14,
                  child: AnimatedBuilder(
                    animation: _progress,
                    builder: (context, _) => Row(
                      children: [
                        for (var i = 0; i < slides.length; i++)
                          Expanded(
                            child: Container(
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: i < _index
                                    ? 1
                                    : i == _index
                                        ? _progress.value
                                        : 0,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                top: topInset + 22,
                right: 8,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _group(double value) {
    final digits = value.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}

class _SlideData {
  const _SlideData({
    required this.palette,
    required this.emoji,
    this.title,
    this.number,
    this.suffix = '',
    this.label,
    this.caption,
    this.action,
  });

  final _Palette palette;
  final String emoji;
  final String? title;
  final double? number;
  final String suffix;
  final String? label;
  final String? caption;
  final String? action;
}

/// Три размытых пятна цвета медленно плавают по фону.
class _Aurora extends StatelessWidget {
  const _Aurora({required this.drift, required this.palette});

  final Animation<double> drift;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final blob = size.width * 1.1;

    Widget glow(Color color, double phase, Offset anchor) {
      return AnimatedBuilder(
        animation: drift,
        builder: (context, child) {
          final a = drift.value * math.pi * 2 + phase;
          return Positioned(
            left: anchor.dx * size.width - blob / 2 + math.sin(a) * 50,
            top: anchor.dy * size.height - blob / 2 + math.cos(a * 0.8) * 70,
            child: child!,
          );
        },
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: const Duration(milliseconds: 700),
          builder: (context, value, _) => Container(
            width: blob,
            height: blob,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  value!.withValues(alpha: 0.55),
                  value.withValues(alpha: 0.18),
                  value.withValues(alpha: 0),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
        ),
      );
    }

    return IgnorePointer(
      child: Stack(
        children: [
          glow(palette.glowA, 0, const Offset(0.1, 0.2)),
          glow(palette.glowB, 2.1, const Offset(0.95, 0.75)),
          glow(palette.glowA, 4.2, const Offset(0.4, 1.05)),
        ],
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({super.key, required this.data, required this.onAction});

  final _SlideData data;
  final VoidCallback onAction;

  static const _gold = [Colors.white, Color(0xFFFFE6A3), Color(0xFFFFC857)];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 70, 28, 40),
        child: Column(
          children: [
            const Spacer(flex: 3),
            _Appear(
              delay: 0,
              child: _GlassOrb(emoji: data.emoji, glow: data.palette.glowA),
            ),
            const SizedBox(height: 28),
            if (data.label != null && data.number == null)
              _Appear(
                delay: 120,
                child: _Kicker(text: data.label!),
              ),
            if (data.number != null)
              _Appear(
                delay: 120,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: data.number),
                  duration: const Duration(milliseconds: 1600),
                  curve: Curves.easeOutExpo,
                  builder: (_, value, __) => _GradientText(
                    '${_YearReviewScreenState._group(value)}${data.suffix}',
                    colors: _gold,
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: math.min(width * 0.28, 120),
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            if (data.title != null) ...[
              if (data.label != null) const SizedBox(height: 14),
              _Appear(
                delay: 160,
                child: _GradientText(
                  data.title!,
                  colors: data.number == null && data.label == null
                      ? _gold
                      : const [Colors.white, Colors.white],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: math.min(width * 0.11, 46),
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.2,
                  ),
                ),
              ),
            ],
            if (data.label != null && data.number != null) ...[
              const SizedBox(height: 10),
              _Appear(
                delay: 220,
                child: Text(
                  data.label!,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
            const Spacer(flex: 2),
            if (data.caption != null)
              _Appear(
                delay: 320,
                child: _GlassPill(text: data.caption!),
              ),
            if (data.action != null) ...[
              const SizedBox(height: 20),
              _Appear(
                delay: 420,
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: data.palette.base,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onAction,
                    child: Text(
                      data.action!,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Элементы слайда выезжают снизу по очереди.
class _Appear extends StatelessWidget {
  const _Appear({required this.delay, required this.child});

  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = 700 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (context, value, child) {
        final local = ((value * total - delay) / 700).clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(local);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, (1 - eased) * 24),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _GradientText extends StatelessWidget {
  const _GradientText(
    this.text, {
    required this.colors,
    required this.style,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final List<Color> colors;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(bounds),
      child: Text(
        text,
        textAlign: textAlign,
        style: style.copyWith(color: Colors.white),
      ),
    );
  }
}

class _Kicker extends StatelessWidget {
  const _Kicker({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Gilroy',
        color: Colors.white.withValues(alpha: 0.7),
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 2.4,
      ),
    );
  }
}

class _GlassOrb extends StatelessWidget {
  const _GlassOrb({required this.emoji, required this.glow});

  final String emoji;
  final Color glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.55),
            blurRadius: 48,
            spreadRadius: 4,
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.28),
                  Colors.white.withValues(alpha: 0.06),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 48)),
          ),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              color: Colors.white,
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
