import 'dart:async';

import 'package:crm_task_manager/core/festive/celebration.dart';
import 'package:crm_task_manager/core/festive/festive_strings.dart';
import 'package:crm_task_manager/core/festive/snowfall_layer.dart';
import 'package:crm_task_manager/core/festive/year_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Первая неделя января считается праздником: вместо отсчёта — поздравление.
bool _isHolidayWeek(DateTime now) => now.month == 1 && now.day <= 7;

/// Снег на фоне и салют в полночь Нового года.
class FestiveHost extends StatefulWidget {
  const FestiveHost({super.key});

  @override
  State<FestiveHost> createState() => _FestiveHostState();
}

class _FestiveHostState extends State<FestiveHost> {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _scheduleMidnight();
    unawaited(_greetIfMissed());
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  /// Таймер не держим неделями: проверяем раз в час, пока полночь не близко.
  void _scheduleMidnight() {
    final now = DateTime.now();
    final until = DateTime(now.year + 1).difference(now);
    final wait =
        until < const Duration(hours: 1) ? until : const Duration(hours: 1);
    _midnight = Timer(wait, () {
      if (!mounted) return;
      if (wait == until) {
        Celebration.fireworks();
        unawaited(_markGreeted(DateTime.now().year));
      }
      _scheduleMidnight();
    });
  }

  /// Если полночь прошла при закрытом приложении — салют при первом входе.
  Future<void> _greetIfMissed() async {
    final now = DateTime.now();
    if (!_isHolidayWeek(now)) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_greetedKey(now.year)) ?? false) return;
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!mounted) return;
    Celebration.fireworks();
    await _markGreeted(now.year);
  }

  static String _greetedKey(int year) => 'festive_new_year_greeted_$year';

  static Future<void> _markGreeted(int year) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_greetedKey(year), true);
  }

  @override
  Widget build(BuildContext context) => const SnowfallLayer();
}

/// Карточка в профиле: отсчёт до Нового года и вход в «Итоги года».
class NewYearCountdownCard extends StatefulWidget {
  const NewYearCountdownCard({super.key});

  @override
  State<NewYearCountdownCard> createState() => _NewYearCountdownCardState();
}

class _NewYearCountdownCardState extends State<NewYearCountdownCard> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final holiday = _isHolidayWeek(now);
    final nextYear = holiday ? now.year : now.year + 1;
    final reviewYear = holiday ? now.year - 1 : now.year;
    String t(String key) => FestiveStrings.of(context, key);

    final left = DateTime(now.year + 1).difference(now);
    final clock = '${left.inHours.remainder(24).toString().padLeft(2, '0')}:'
        '${left.inMinutes.remainder(60).toString().padLeft(2, '0')}:'
        '${left.inSeconds.remainder(60).toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F2A4A), Color(0xFF1B4D5C), Color(0xFF7A1F2B)],
            ),
          ),
          child: Stack(
            children: [
              const Positioned.fill(child: SnowfallLayer()),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                child: Row(
                  children: [
                    const Text('🎄', style: TextStyle(fontSize: 34)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            holiday
                                ? t('happy_new_year').fill({'year': nextYear})
                                : t('countdown_title').fill({'year': nextYear}),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!holiday) ...[
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${left.inDays} ${t('countdown_days')}  $clock',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => YearReviewScreen.open(context, reviewYear),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Text(
                            t('review_button').fill({'year': reviewYear}),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
