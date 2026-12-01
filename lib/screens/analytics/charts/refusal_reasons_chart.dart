import 'dart:math' as math;

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/analytics/details/refusal_reasons_details_screen.dart';
import 'package:crm_task_manager/screens/analytics/models/refusal_reasons_model.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_details_sheet.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/utils/chart_request_policy.dart';
import 'package:crm_task_manager/screens/analytics/utils/responsive_helper.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_empty_overlay.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_shimmer_loader.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Линия графика: одна причина или сводная «Другие».
class _ReasonSeries {
  const _ReasonSeries({
    required this.key,
    required this.label,
    required this.color,
    required this.count,
    required this.percent,
    required this.memberKeys,
    this.isOthers = false,
  });

  final String key;
  final String label;
  final Color color;
  final int count;
  final double percent;

  /// Ключи причин, которые суммируются в эту линию.
  final List<String> memberKeys;
  final bool isOthers;

  int countFor(RefusalReasonsResponse data, String month) {
    var sum = 0;
    for (final key in memberKeys) {
      sum += data.countFor(month, key);
    }
    return sum;
  }
}

class RefusalReasonsChart extends StatefulWidget {
  const RefusalReasonsChart({super.key, required this.title});

  final String title;

  @override
  State<RefusalReasonsChart> createState() => _RefusalReasonsChartState();
}

class _RefusalReasonsChartState extends State<RefusalReasonsChart> {
  static const List<Color> _palette = [
    Color(0xffEF4444),
    Color(0xff3B82F6),
    Color(0xff10B981),
    Color(0xffF59E0B),
    Color(0xff8B5CF6),
    Color(0xff06B6D4),
    Color(0xffEC4899),
    Color(0xff84CC16),
    Color(0xffF97316),
    Color(0xff6366F1),
  ];

  /// До 10 причин включительно рисуем все линии, без «Другие» и без кнопки.
  /// Больше 10 — топ-9 отдельными линиями, остальные в одну линию «Другие».
  static const int _maxLines = 10;
  static const int _topCount = _maxLines - 1;
  static const String _othersKey = '__others__';

  bool _isLoading = true;
  String? _error;
  RefusalEntityType _type = RefusalEntityType.lead;
  RefusalReasonsResponse? _data;
  RefusalDateRange _range = const RefusalDateRange();
  final Set<String> _hiddenSeries = {};

  String get _title => widget.title;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final chartId = AnalyticsChartRequestPolicy.chartIdForState(this);
    AnalyticsChartRequestPolicy.cancelPendingRetry(chartId);
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = ApiService();
      final response = await api.getDashboardRefusals(type: _type.apiValue);
      final range = api.currentRefusalDateRange();
      AnalyticsChartRequestPolicy.reset(chartId, readyState: this);
      if (!mounted) return;
      setState(() {
        _data = response;
        _range = range;
        _hiddenSeries.clear();
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      await AnalyticsChartRequestPolicy.handleLoadError(
        state: this,
        setStateCallback: setState,
        chartId: chartId,
        error: e,
        stackTrace: stackTrace,
        onFatalError: () {
          _error = AnalyticsChartRequestPolicy.userFacingMessage(e);
          _isLoading = false;
        },
        retry: _loadData,
      );
    }
  }

  void _selectType(RefusalEntityType type) {
    if (_type == type || _isLoading) return;
    setState(() => _type = type);
    _loadData();
  }

  void _showDetails() {
    RefusalReasonsDetailsScreen.open(
      context,
      title: _title,
      type: _type,
    );
  }

  Color _colorForIndex(int index) => _palette[index % _palette.length];

  String _reasonLabel(RefusalReasonItem reason) {
    if (reason.text.trim().isNotEmpty) return reason.text.trim();
    return analyticsText(
      context,
      'analytics_without_reason',
      fallback: 'Без причины',
    );
  }

  List<RefusalReasonItem> _ranked(List<RefusalReasonItem> reasons) {
    final ranked = List<RefusalReasonItem>.from(reasons);
    // Стабильная сортировка по убыванию количества.
    final order = {for (var i = 0; i < ranked.length; i++) ranked[i]: i};
    ranked.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
    });
    return ranked;
  }

  /// Топ причин отдельными линиями + одна линия «Другие».
  /// Если «других» всего одна, показываем её как обычную линию.
  List<_ReasonSeries> _buildSeries(List<RefusalReasonItem> ranked) {
    final split = ranked.length <= _maxLines ? ranked.length : _topCount;
    final series = <_ReasonSeries>[
      for (var i = 0; i < split; i++)
        _ReasonSeries(
          key: ranked[i].seriesKey,
          label: _reasonLabel(ranked[i]),
          color: _colorForIndex(i),
          count: ranked[i].count,
          percent: ranked[i].percent,
          memberKeys: [ranked[i].seriesKey],
        ),
    ];
    if (split < ranked.length) {
      final rest = ranked.sublist(split);
      series.add(
        _ReasonSeries(
          key: _othersKey,
          label: analyticsText(
            context,
            'analytics_refusal_others',
            fallback: 'Другие',
          ),
          color: context.appColors.textMuted,
          count: rest.fold(0, (sum, item) => sum + item.count),
          percent: rest.fold(0.0, (sum, item) => sum + item.percent),
          memberKeys: [for (final item in rest) item.seriesKey],
          isOthers: true,
        ),
      );
    }
    return series;
  }

  void _showAllReasons(List<RefusalReasonItem> ranked, int total) {
    final colors = context.appColors;
    final topVisible = ranked.length <= _maxLines ? ranked.length : _topCount;
    final maxCount = ranked.isEmpty ? 1 : math.max(1, ranked.first.count);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.35,
          maxChildSize: kAnalyticsDetailsSheetHeightFactor,
          builder: (context, controller) {
            return Container(
              decoration: BoxDecoration(
                color: colors.surfacePrimary,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            analyticsText(
                              context,
                              'analytics_refusal_all_reasons',
                              fallback: 'Все причины отказа',
                            ),
                            style: TextStyle(
                              fontFamily: 'Golos',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.buttonPrimaryBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${ranked.length}',
                            style: TextStyle(
                              fontFamily: 'Golos',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.buttonPrimaryFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: ranked.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final reason = ranked[index];
                        final color = index < topVisible
                            ? _colorForIndex(index)
                            : colors.textMuted;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 22,
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontFamily: 'Golos',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _reasonLabel(reason),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Golos',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${_formatCount(reason.count)} · ${_formatPercent(reason.percent)}%',
                                  style: TextStyle(
                                    fontFamily: 'Golos',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Padding(
                              padding: const EdgeInsets.only(left: 22),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: reason.count / maxCount,
                                  minHeight: 6,
                                  color: color,
                                  backgroundColor: colors.surfaceElevated,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _typeLabel(RefusalEntityType type) {
    switch (type) {
      case RefusalEntityType.lead:
        return analyticsText(context, 'leads', fallback: 'Лиды');
      case RefusalEntityType.deal:
        return analyticsText(context, 'deals', fallback: 'Сделки');
      case RefusalEntityType.order:
        return analyticsText(context, 'appbar_orders', fallback: 'Заказы');
    }
  }

  String _formatCount(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    if (negative) buffer.write('-');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('\u00A0');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  String _formatPercent(double value) {
    final rounded = (value * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return rounded.toStringAsFixed(0);
    }
    return rounded.toStringAsFixed(1);
  }

  String _formatAxis(double value) {
    final rounded = value.round();
    if (rounded.abs() >= 1000) {
      final thousands = rounded / 1000;
      final text = thousands >= 10
          ? thousands.toStringAsFixed(0)
          : thousands.toStringAsFixed(1).replaceAll('.0', '');
      return '${text}k';
    }
    return rounded.toString();
  }

  String _monthLabel(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length < 2) return monthKey;
    final month = int.tryParse(parts[1]) ?? 0;
    if (month < 1 || month > 12) return monthKey;
    return analyticsMonthShort(context, month);
  }

  ({double max, double step}) _axis(double rawMax) {
    // Количество отказов — целое: при малых значениях шаг 1,
    // иначе подписи оси повторяются («1 1 1 0 0»).
    if (rawMax <= 4) {
      return (max: math.max(4, rawMax.ceil() + 1).toDouble(), step: 1);
    }
    final padded = rawMax * 1.08;
    var magnitude = 1.0;
    while (magnitude < padded) {
      magnitude *= 10;
    }
    magnitude /= 10;
    for (var mag = magnitude / 10; mag <= magnitude * 10; mag *= 10) {
      for (final factor in const [1.0, 2.0, 2.5, 5.0]) {
        final step = factor * mag;
        // Только целые шаги: дробных отказов не бывает.
        if (step < 1 || step != step.roundToDouble()) continue;
        final top = (padded / step).ceil() * step;
        final ticks = top / step;
        if (top >= padded && top / padded <= 1.25 && ticks >= 2 && ticks <= 5) {
          return (max: top, step: step);
        }
      }
    }
    final fallback = padded.ceilToDouble();
    return (max: fallback, step: fallback / 4);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final responsive = ResponsiveHelper(context);
    final data = _data;
    final reasons = _ranked(data?.reasons ?? const <RefusalReasonItem>[]);
    final series = _buildSeries(reasons);
    final hasHidden = series.any((item) => item.isOthers);
    final months = data == null
        ? const <String>[]
        : RefusalDashboardQuery.chartMonths(data: data, range: _range);
    final isEmpty =
        data == null || !data.enabled || data.total == 0 || reasons.isEmpty;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfacePrimary.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(responsive.borderRadius),
        border: Border.all(
          color: colors.borderSubtle.withValues(alpha: 0.4),
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(responsive.cardPadding),
            child: Row(
              children: [
                Container(
                  width: responsive.iconSize,
                  height: responsive.iconSize,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xffF87171), Color(0xffDC2626)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xffEF4444).withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.block_outlined,
                    color: colors.textInverse,
                    size: responsive.smallIconSize,
                  ),
                ),
                SizedBox(width: responsive.smallSpacing),
                Expanded(
                  child: Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: responsive.titleFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      fontFamily: 'Golos',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _showDetails,
                  icon: Icon(
                    Icons.crop_free,
                    color: colors.iconSecondary,
                    size: responsive.smallIconSize,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceElevated,
                    minimumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              responsive.cardPadding,
              0,
              responsive.cardPadding,
              8,
            ),
            child: _TypeSwitch(
              selected: _type,
              labelOf: _typeLabel,
              onSelected: _selectType,
            ),
          ),
          SizedBox(
            height: responsive.chartHeight,
            child: _isLoading
                ? const AnalyticsChartShimmerLoader()
                : _error != null
                    ? _ErrorState(message: _error!, onRetry: _loadData)
                    : ChartEmptyOverlay(
                        show: isEmpty,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8, top: 8),
                          child: _buildChart(
                            series: series,
                            months: months,
                            data: data,
                          ),
                        ),
                      ),
          ),
          if (!_isLoading && _error == null && reasons.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                responsive.cardPadding,
                0,
                responsive.cardPadding,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      for (final item in series)
                        _LegendChip(
                          color: item.color,
                          label:
                              '${item.isOthers ? '${item.label} (${item.memberKeys.length})' : item.label} · ${_formatCount(item.count)}',
                          dashed: item.isOthers,
                          active: !_hiddenSeries.contains(item.key),
                          onTap: () {
                            setState(() {
                              if (!_hiddenSeries.remove(item.key)) {
                                _hiddenSeries.add(item.key);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  if (hasHidden) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () =>
                          _showAllReasons(reasons, data?.total ?? 0),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: colors.buttonPrimaryBg,
                      ),
                      icon: const Icon(Icons.format_list_numbered_rounded,
                          size: 18),
                      label: Text(
                        '${analyticsText(context, 'analytics_refusal_all_reasons_short', fallback: 'Все причины')} (${reasons.length})',
                        style: const TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (_isLoading)
            AnalyticsChartFooterSkeleton(padding: responsive.cardPadding)
          else if (_error == null && data != null)
            Container(
              padding: EdgeInsets.all(responsive.cardPadding),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _FooterStat(
                      label: analyticsText(
                        context,
                        'analytics_total_refusals',
                        fallback: 'Всего отказов',
                      ),
                      value: _formatCount(data.total),
                      valueColor: colors.textPrimary,
                      alignment: CrossAxisAlignment.start,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FooterStat(
                      label: analyticsText(
                        context,
                        'analytics_main_refusal_reason',
                        fallback: 'Главная причина',
                      ),
                      value: data.mainReason == null
                          ? '—'
                          : '${_reasonLabel(data.mainReason!)} · ${_formatCount(data.mainReason!.count)} ${analyticsText(context, 'analytics_piece_suffix', fallback: 'шт')} · ${_formatPercent(data.mainReason!.percent)}%',
                      valueColor: const Color(0xffEF4444),
                      alignment: CrossAxisAlignment.end,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChart({
    required List<_ReasonSeries> series,
    required List<String> months,
    required RefusalReasonsResponse? data,
  }) {
    if (data == null || months.isEmpty || series.isEmpty) {
      return const SizedBox.expand();
    }

    final visible = [
      for (final item in series)
        if (!_hiddenSeries.contains(item.key)) item,
    ];
    if (visible.isEmpty) {
      return const SizedBox.expand();
    }

    var rawMax = 0.0;
    for (final item in visible) {
      for (final month in months) {
        rawMax = math.max(rawMax, item.countFor(data, month).toDouble());
      }
    }
    final axis = _axis(rawMax);
    final maxY = axis.max;
    final interval = axis.step;
    final colors = context.appColors;
    final responsive = ResponsiveHelper(context);
    final curved = months.length > 2;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(0, months.length - 1).toDouble(),
        minY: 0,
        maxY: maxY,
        clipData: const FlClipData.all(),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: interval <= 0 ? 1 : interval,
          getDrawingHorizontalLine: (value) => FlLine(
            color: colors.borderSubtle.withValues(alpha: 0.45),
            strokeWidth: 1,
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceElevated,
            tooltipRoundedRadius: 10,
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) {
              return spots.asMap().entries.map((entry) {
                if (entry.key != 0) return null;
                final monthIndex = entry.value.x.round();
                if (monthIndex < 0 || monthIndex >= months.length) {
                  return null;
                }
                final lines = <String>[
                  _monthLabel(months[monthIndex]),
                ];
                for (final item in visible) {
                  final count = item.countFor(data, months[monthIndex]);
                  if (count <= 0) continue;
                  lines.add('${item.label}: $count');
                }
                return LineTooltipItem(
                  lines.join('\n'),
                  TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: responsive.smallFontSize,
                    fontFamily: 'Golos',
                    height: 1.35,
                  ),
                );
              }).toList();
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            axisNameWidget: Text(
              analyticsText(context, 'quantity', fallback: 'Количество'),
              style: TextStyle(
                fontSize: responsive.smallFontSize,
                color: colors.textMuted,
                fontFamily: 'Golos',
              ),
            ),
            axisNameSize: 16,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: interval <= 0 ? 1 : interval,
              getTitlesWidget: (value, meta) {
                if (value < 0 || value > maxY) {
                  return const SizedBox.shrink();
                }
                return Text(
                  _formatAxis(value),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: responsive.smallFontSize,
                    fontFamily: 'Golos',
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: months.length > 8 ? 36 : 26,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if ((value - index).abs() > 0.01) {
                  return const SizedBox.shrink();
                }
                if (index < 0 || index >= months.length) {
                  return const SizedBox.shrink();
                }
                final label = Text(
                  _monthLabel(months[index]),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: responsive.smallFontSize,
                    fontFamily: 'Golos',
                  ),
                );
                if (months.length > 8) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RotatedBox(quarterTurns: 3, child: label),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: label,
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          for (final item in visible)
            LineChartBarData(
              spots: [
                for (var monthIndex = 0;
                    monthIndex < months.length;
                    monthIndex++)
                  FlSpot(
                    monthIndex.toDouble(),
                    item.countFor(data, months[monthIndex]).toDouble(),
                  ),
              ],
              isCurved: curved,
              curveSmoothness: 0.16,
              preventCurveOverShooting: true,
              color: item.color,
              barWidth: item == visible.first ? 2.6 : 1.8,
              dashArray: item.isOthers ? const [5, 4] : null,
              isStrokeCapRound: true,
              dotData: FlDotData(show: months.length <= 2),
              belowBarData: BarAreaData(
                show: item == visible.first && !item.isOthers,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    item.color.withValues(alpha: 0.28),
                    item.color.withValues(alpha: 0.02),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TypeSwitch extends StatelessWidget {
  const _TypeSwitch({
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final RefusalEntityType selected;
  final String Function(RefusalEntityType type) labelOf;
  final ValueChanged<RefusalEntityType> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final type in RefusalEntityType.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: type == selected
                        ? colors.buttonPrimaryBg
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labelOf(type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Golos',
                      color: type == selected
                          ? colors.buttonPrimaryFg
                          : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.color,
    required this.label,
    required this.active,
    required this.onTap,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool active;
  final bool dashed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveHelper(context);
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: active ? 1 : 0.35,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            dashed
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 2; i++)
                        Container(
                          width: 4,
                          height: 2.5,
                          margin: const EdgeInsets.only(right: 2),
                          color: color,
                        ),
                    ],
                  )
                : Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: responsive.smallFontSize,
                color: context.appColors.textSecondary,
                fontFamily: 'Golos',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterStat extends StatelessWidget {
  const _FooterStat({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.alignment,
  });

  final String label;
  final String value;
  final Color valueColor;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveHelper(context);
    final textAlign =
        alignment == CrossAxisAlignment.end ? TextAlign.end : TextAlign.start;
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: (responsive.smallFontSize - 1).clamp(9, 14).toDouble(),
            color: context.appColors.textSecondary,
            fontFamily: 'Golos',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: responsive.subtitleFontSize,
            fontWeight: FontWeight.w700,
            color: valueColor,
            fontFamily: 'Golos',
          ),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final responsive = ResponsiveHelper(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 40, color: colors.error),
            const SizedBox(height: 8),
            Text(
              analyticsText(context, message, fallback: message),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: responsive.bodyFontSize,
                fontFamily: 'Golos',
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(analyticsText(context, 'retry', fallback: 'Retry')),
            ),
          ],
        ),
      ),
    );
  }
}
