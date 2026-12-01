import 'dart:math' as math;

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/analytics/models/telephony_events_model.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_details_sheet.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/utils/chart_request_policy.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_empty_overlay.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_shimmer_loader.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:crm_task_manager/screens/analytics/utils/responsive_helper.dart';

class TelephonyEventsChart extends StatefulWidget {
  const TelephonyEventsChart({super.key, required this.title});

  final String title;

  @override
  State<TelephonyEventsChart> createState() => _TelephonyEventsChartState();
}

class _TelephonyEventsChartState extends State<TelephonyEventsChart> {
  static const Color _incomingColor = Color(0xff20B486);
  static const Color _outgoingColor = Color(0xff5F62E0);
  static const Color _missedColor = Color(0xffEF4444);
  static const Color _createdColor = Color(0xff7B4CE2);
  static const Color _closedColor = Color(0xffF59E0B);
  static const Color _labelColor = Color(0xff64748B);

  bool _isLoading = true;
  String? _error;
  TelephonyEventsResponse? _data;
  bool _showIncoming = true;
  bool _showOutgoing = true;
  bool _showMissed = true;
  bool _showCreated = true;
  bool _showClosed = true;
  int? _touchedGroupIndex;

  String get _title => widget.title;

  static final List<TelephonyEventDay> _previewDays = [
    TelephonyEventDay(
      day: 1,
      incoming: 140,
      outgoing: 98,
      missed: 12,
      noticesCreated: 45,
      noticesFinished: 38,
    ),
    TelephonyEventDay(
      day: 2,
      incoming: 155,
      outgoing: 112,
      missed: 18,
      noticesCreated: 52,
      noticesFinished: 48,
    ),
    TelephonyEventDay(
      day: 3,
      incoming: 132,
      outgoing: 89,
      missed: 14,
      noticesCreated: 47,
      noticesFinished: 42,
    ),
    TelephonyEventDay(
      day: 4,
      incoming: 166,
      outgoing: 134,
      missed: 21,
      noticesCreated: 60,
      noticesFinished: 53,
    ),
    TelephonyEventDay(
      day: 5,
      incoming: 188,
      outgoing: 145,
      missed: 24,
      noticesCreated: 68,
      noticesFinished: 58,
    ),
    TelephonyEventDay(
      day: 6,
      incoming: 97,
      outgoing: 68,
      missed: 8,
      noticesCreated: 32,
      noticesFinished: 28,
    ),
    TelephonyEventDay(
      day: 7,
      incoming: 86,
      outgoing: 57,
      missed: 6,
      noticesCreated: 29,
      noticesFinished: 25,
    ),
  ];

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
      final apiService = ApiService();
      final response = await apiService.getTelephonyAndEventsChartV2();

      AnalyticsChartRequestPolicy.reset(chartId, readyState: this);
      if (!mounted) return;
      setState(() {
        _data = response;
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

  void _showDetails() {
    final items = _data?.chart ?? const <TelephonyEventDay>[];
    if (items.isEmpty) return;
    final colors = context.appColors;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height *
                kAnalyticsDetailsSheetHeightFactor,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _title,
                          style: TextStyle(
                            fontSize: ResponsiveHelper(context).titleFontSize,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            fontFamily: 'Golos',
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _loadData();
                        },
                        icon: Icon(Icons.refresh, color: colors.iconSecondary),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: colors.iconSecondary),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: colors.borderSubtle),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final shortDay = analyticsWeekdayShort(context, index);
                        final dayLabel = shortDay.isNotEmpty
                            ? shortDay
                            : analyticsDayLabel(context, item.day);

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            dayLabel,
                            style: TextStyle(
                              fontSize:
                                  ResponsiveHelper(context).subtitleFontSize,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                              fontFamily: 'Golos',
                            ),
                          ),
                          subtitle: Text(
                            '${analyticsText(context, 'incoming', fallback: 'Incoming')}: ${item.incoming}, ${analyticsText(context, 'outgoing', fallback: 'Outgoing')}: ${item.outgoing}, ${analyticsText(context, 'missed', fallback: 'Missed')}: ${item.missed}',
                            style: TextStyle(
                              fontSize:
                                  ResponsiveHelper(context).captionFontSize,
                              color: _labelColor,
                              fontFamily: 'Golos',
                            ),
                          ),
                          trailing: Text(
                            '${item.noticesCreated}/${item.noticesFinished}',
                            style: TextStyle(
                              fontSize: ResponsiveHelper(context).bodyFontSize,
                              fontWeight: FontWeight.w700,
                              color: _createdColor,
                              fontFamily: 'Golos',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<BarChartGroupData> _buildGroups(List<TelephonyEventDay> items) {
    return List.generate(items.length, (index) {
      final item = items[index];
      final incoming = item.incoming.toDouble();
      final outgoing = item.outgoing.toDouble();
      final missed = item.missed.toDouble();
      var sum = 0.0;
      final stackItems = <BarChartRodStackItem>[];

      if (_showIncoming) {
        stackItems
            .add(BarChartRodStackItem(sum, sum + incoming, _incomingColor));
        sum += incoming;
      }
      if (_showOutgoing) {
        stackItems
            .add(BarChartRodStackItem(sum, sum + outgoing, _outgoingColor));
        sum += outgoing;
      }
      if (_showMissed) {
        stackItems.add(BarChartRodStackItem(sum, sum + missed, _missedColor));
        sum += missed;
      }

      if (stackItems.isEmpty) {
        stackItems.add(BarChartRodStackItem(0, 0.001, Colors.transparent));
      }

      return BarChartGroupData(
        x: index,
        barsSpace: 0,
        barRods: [
          BarChartRodData(
            toY: sum,
            width: 38,
            borderRadius: BorderRadius.circular(2),
            rodStackItems: stackItems,
          ),
        ],
      );
    });
  }

  List<LineChartBarData> _buildLineBars(List<TelephonyEventDay> items) {
    final createdSpots = <FlSpot>[];
    final closedSpots = <FlSpot>[];

    for (int i = 0; i < items.length; i++) {
      createdSpots
          .add(FlSpot(i.toDouble(), items[i].noticesCreated.toDouble()));
      closedSpots
          .add(FlSpot(i.toDouble(), items[i].noticesFinished.toDouble()));
    }

    final bars = <LineChartBarData>[];

    if (_showCreated) {
      bars.add(
        LineChartBarData(
          spots: createdSpots,
          color: _createdColor,
          isCurved: false,
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: true,
            getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
              radius: 4,
              color: Colors.white,
              strokeColor: _createdColor,
              strokeWidth: 3,
            ),
          ),
        ),
      );
    }

    if (_showClosed) {
      bars.add(
        LineChartBarData(
          spots: closedSpots,
          color: _closedColor,
          isCurved: false,
          barWidth: 4,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: true,
            getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
              radius: 3,
              color: Colors.white,
              strokeColor: _closedColor,
              strokeWidth: 3,
            ),
          ),
        ),
      );
    }

    return bars;
  }

  Widget _buildLineOverlay({
    required List<TelephonyEventDay> items,
    required double leftReserved,
    required double bottomReserved,
    required double maxY,
  }) {
    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          left: leftReserved,
          bottom: bottomReserved,
        ),
        child: IgnorePointer(
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: (items.length - 1).toDouble(),
              minY: 0,
              maxY: maxY,
              clipData: const FlClipData.all(),
              lineBarsData: _buildLineBars(items),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              lineTouchData: const LineTouchData(enabled: false),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTooltipRow({
    required String label,
    required int value,
    required Color color,
    required double fontSize,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '● $label',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: fontSize,
                fontFamily: 'Golos',
              ),
            ),
          ),
          Text(
            value.toString(),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
              fontFamily: 'Golos',
            ),
          ),
        ],
      ),
    );
  }

  double _maxY(List<TelephonyEventDay> items) {
    if (items.isEmpty) return 6;

    final maxBar = items
        .map((e) =>
            (_showIncoming ? e.incoming : 0) +
            (_showOutgoing ? e.outgoing : 0) +
            (_showMissed ? e.missed : 0))
        .fold<int>(0, (prev, curr) => math.max(prev, curr));
    final maxCreated = _showCreated
        ? items
            .map((e) => e.noticesCreated)
            .fold<int>(0, (prev, curr) => math.max(prev, curr))
        : 0;
    final maxClosed = _showClosed
        ? items
            .map((e) => e.noticesFinished)
            .fold<int>(0, (prev, curr) => math.max(prev, curr))
        : 0;

    final maxBase = math.max(maxBar, math.max(maxCreated, maxClosed));
    final padded = (maxBase * 1.1).ceil();

    if (padded <= 6) return 6;
    if (padded <= 12) return 12;
    if (padded <= 18) return 18;
    if (padded <= 24) return 24;
    return padded.toDouble();
  }

  int _leftInterval(double maxY) {
    if (maxY <= 6) return 1;
    if (maxY <= 12) return 2;
    if (maxY <= 18) return 3;
    if (maxY <= 24) return 4;
    return math.max(1, (maxY / 6).round());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final items = _data?.chart ?? const <TelephonyEventDay>[];
    final isEmpty = items.isEmpty ||
        items.every((e) =>
            e.incoming == 0 &&
            e.outgoing == 0 &&
            e.missed == 0 &&
            e.noticesCreated == 0 &&
            e.noticesFinished == 0);
    final displayItems = isEmpty ? _previewDays : items;

    final maxY = _maxY(displayItems);
    final leftInterval = _leftInterval(maxY);

    final totalCalls = _data?.totalCalls ?? 0;
    final totalMissed = _data?.totalMissed ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 400;
        final isVeryCompact = constraints.maxWidth < 360;
        final headerIconSize = isVeryCompact ? 30.0 : (isCompact ? 34.0 : 38.0);
        final headerPadding = isVeryCompact ? 10.0 : (isCompact ? 12.0 : 14.0);
        final chartHeight = isVeryCompact ? 220.0 : (isCompact ? 245.0 : 270.0);
        final numberFontSize = isVeryCompact ? 18.0 : (isCompact ? 22.0 : 26.0);
        final titleSize = isVeryCompact ? 16.0 : (isCompact ? 17.0 : 18.0);
        final leftReserved = isVeryCompact ? 28.0 : 32.0;
        final bottomReserved = isVeryCompact ? 28.0 : 32.0;
        final tooltipMaxWidth = math.max(
          180.0,
          (constraints.maxWidth - (headerPadding * 2)) * 0.55,
        );

        return Container(
          decoration: BoxDecoration(
            color: colors.surfacePrimary.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(isCompact ? 18 : 20),
            border:
                Border.all(color: colors.borderSubtle.withValues(alpha: 0.4)),
            boxShadow: context.appShadows.card,
          ),
          child: Padding(
            padding: EdgeInsets.all(headerPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: headerIconSize,
                      height: headerIconSize,
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow.withValues(alpha: 0.10),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.call,
                        color: colors.iconPrimary,
                        size: isVeryCompact ? 13 : (isCompact ? 14 : 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _title,
                        maxLines: isVeryCompact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: titleSize,
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                          fontFamily: 'Golos',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _showDetails,
                          icon: Icon(
                            Icons.crop_free,
                            color: colors.iconSecondary,
                            size: 22,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: colors.surfaceElevated,
                            minimumSize: Size(
                              isVeryCompact ? 36 : 40,
                              isVeryCompact ? 36 : 40,
                            ),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(isVeryCompact ? 12 : 14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: isVeryCompact ? 8 : 10,
                  runSpacing: 6,
                  children: [
                    _LegendRect(
                      color: _incomingColor,
                      label: analyticsText(
                        context,
                        'incoming',
                        fallback: 'Incoming',
                      ),
                      enabled: _showIncoming,
                      onTap: () =>
                          setState(() => _showIncoming = !_showIncoming),
                    ),
                    _LegendRect(
                      color: _outgoingColor,
                      label: analyticsText(
                        context,
                        'outgoing',
                        fallback: 'Outgoing',
                      ),
                      enabled: _showOutgoing,
                      onTap: () =>
                          setState(() => _showOutgoing = !_showOutgoing),
                    ),
                    _LegendRect(
                      color: _missedColor,
                      label: analyticsText(
                        context,
                        'missed',
                        fallback: 'Missed',
                      ),
                      enabled: _showMissed,
                      onTap: () => setState(() => _showMissed = !_showMissed),
                    ),
                    _LegendLine(
                      color: _createdColor,
                      label: analyticsText(
                        context,
                        'analytics_events_created',
                        fallback: 'Events created',
                      ),
                      enabled: _showCreated,
                      onTap: () => setState(() => _showCreated = !_showCreated),
                    ),
                    _LegendLine(
                      color: _closedColor,
                      label: analyticsText(
                        context,
                        'analytics_events_closed',
                        fallback: 'Events closed',
                      ),
                      enabled: _showClosed,
                      onTap: () => setState(() => _showClosed = !_showClosed),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: chartHeight,
                  child: _isLoading
                      ? const AnalyticsChartShimmerLoader()
                      : _error != null
                          ? Center(
                              child: Text(
                                analyticsText(
                                  context,
                                  _error!,
                                  fallback: _error!,
                                ),
                                style: const TextStyle(
                                  fontFamily: 'Golos',
                                ).copyWith(color: colors.error),
                              ),
                            )
                          : ChartEmptyOverlay(
                              show: isEmpty,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Positioned.fill(
                                      child: BarChart(
                                        BarChartData(
                                          maxY: maxY,
                                          minY: 0,
                                          alignment:
                                              BarChartAlignment.spaceAround,
                                          barGroups: _buildGroups(displayItems),
                                          gridData: FlGridData(
                                            show: true,
                                            drawVerticalLine: false,
                                            horizontalInterval: math
                                                .max(1, leftInterval)
                                                .toDouble(),
                                            getDrawingHorizontalLine: (_) =>
                                                FlLine(
                                              color: colors.borderSubtle,
                                              strokeWidth: 1,
                                            ),
                                          ),
                                          borderData: FlBorderData(
                                            show: true,
                                            border: const Border(
                                              bottom: BorderSide(
                                                  color: Color(0xffD5DEE8),
                                                  width: 1),
                                              left: BorderSide(
                                                  color: Colors.transparent),
                                              right: BorderSide(
                                                  color: Colors.transparent),
                                              top: BorderSide(
                                                  color: Colors.transparent),
                                            ),
                                          ),
                                          barTouchData: BarTouchData(
                                            enabled: true,
                                            handleBuiltInTouches: false,
                                            touchCallback: (FlTouchEvent event,
                                                BarTouchResponse? response) {
                                              final touchedIndex =
                                                  event.isInterestedForInteractions &&
                                                          response?.spot != null
                                                      ? response!.spot!
                                                          .touchedBarGroupIndex
                                                      : null;
                                              if (_touchedGroupIndex !=
                                                  touchedIndex) {
                                                setState(() {
                                                  _touchedGroupIndex =
                                                      touchedIndex;
                                                });
                                              }
                                            },
                                            touchTooltipData:
                                                BarTouchTooltipData(
                                              getTooltipColor: (_) =>
                                                  colors.surfacePrimary,
                                              tooltipRoundedRadius: 12,
                                              tooltipPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 12,
                                              ),
                                              maxContentWidth: tooltipMaxWidth,
                                              fitInsideHorizontally: true,
                                              fitInsideVertically: true,
                                              getTooltipItem:
                                                  (group, _, __, ___) => null,
                                            ),
                                          ),
                                          titlesData: FlTitlesData(
                                            topTitles: const AxisTitles(
                                              sideTitles:
                                                  SideTitles(showTitles: false),
                                            ),
                                            rightTitles: const AxisTitles(
                                              sideTitles:
                                                  SideTitles(showTitles: false),
                                            ),
                                            leftTitles: AxisTitles(
                                              axisNameWidget: Text(
                                                analyticsText(
                                                  context,
                                                  'quantity',
                                                  fallback: 'Quantity',
                                                ),
                                                style: TextStyle(
                                                  fontSize:
                                                      isVeryCompact ? 10 : 11,
                                                  color: Color(0xff94A3B8),
                                                  fontFamily: 'Golos',
                                                ),
                                              ),
                                              axisNameSize: 16,
                                              sideTitles: SideTitles(
                                                showTitles: true,
                                                interval:
                                                    leftInterval.toDouble(),
                                                reservedSize: leftReserved,
                                                getTitlesWidget: (value, meta) {
                                                  return Text(
                                                    value.toInt().toString(),
                                                    style: TextStyle(
                                                      fontSize: isVeryCompact
                                                          ? 10
                                                          : 11,
                                                      color: _labelColor,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontFamily: 'Golos',
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                            bottomTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: true,
                                                reservedSize: bottomReserved,
                                                getTitlesWidget: (value, meta) {
                                                  final index = value.toInt();
                                                  if (index < 0 ||
                                                      index >=
                                                          displayItems.length) {
                                                    return const SizedBox
                                                        .shrink();
                                                  }
                                                  final shortDay =
                                                      analyticsWeekdayShort(
                                                    context,
                                                    index,
                                                  );
                                                  final text = shortDay
                                                          .isNotEmpty
                                                      ? shortDay
                                                      : analyticsDayLabel(
                                                          context,
                                                          displayItems[index]
                                                              .day,
                                                        );
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 6),
                                                    child: Text(
                                                      text,
                                                      style: TextStyle(
                                                        fontSize: isVeryCompact
                                                            ? 12
                                                            : 14,
                                                        color: _labelColor,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontFamily: 'Golos',
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_showCreated || _showClosed)
                                      _buildLineOverlay(
                                        items: displayItems,
                                        leftReserved: leftReserved,
                                        bottomReserved: bottomReserved,
                                        maxY: maxY,
                                      ),
                                    if (_touchedGroupIndex != null &&
                                        _touchedGroupIndex! >= 0 &&
                                        _touchedGroupIndex! <
                                            displayItems.length)
                                      Align(
                                        alignment: Alignment.topCenter,
                                        child: Container(
                                          constraints: BoxConstraints(
                                            maxWidth: tooltipMaxWidth,
                                          ),
                                          margin: const EdgeInsets.only(top: 8),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.surfacePrimary,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: colors.borderSubtle,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: colors.shadow
                                                    .withValues(alpha: 0.08),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: Builder(
                                            builder: (context) {
                                              final item = displayItems[
                                                  _touchedGroupIndex!];
                                              final shortDay =
                                                  analyticsWeekdayShort(
                                                context,
                                                _touchedGroupIndex!,
                                              );
                                              final day = shortDay.isNotEmpty
                                                  ? shortDay
                                                  : analyticsDayLabel(
                                                      context,
                                                      item.day,
                                                    );
                                              final metricFont =
                                                  ResponsiveHelper(context)
                                                      .captionFontSize;
                                              return Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    day,
                                                    style: TextStyle(
                                                      color: colors.textPrimary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize:
                                                          ResponsiveHelper(
                                                        context,
                                                      ).subtitleFontSize,
                                                      fontFamily: 'Golos',
                                                    ),
                                                  ),
                                                  if (_showIncoming)
                                                    _buildTooltipRow(
                                                      label: analyticsText(
                                                        context,
                                                        'incoming',
                                                        fallback: 'Incoming',
                                                      ),
                                                      value: item.incoming,
                                                      color: _incomingColor,
                                                      fontSize: metricFont,
                                                    ),
                                                  if (_showOutgoing)
                                                    _buildTooltipRow(
                                                      label: analyticsText(
                                                        context,
                                                        'outgoing',
                                                        fallback: 'Outgoing',
                                                      ),
                                                      value: item.outgoing,
                                                      color: _outgoingColor,
                                                      fontSize: metricFont,
                                                    ),
                                                  if (_showMissed)
                                                    _buildTooltipRow(
                                                      label: analyticsText(
                                                        context,
                                                        'missed',
                                                        fallback: 'Missed',
                                                      ),
                                                      value: item.missed,
                                                      color: _missedColor,
                                                      fontSize: metricFont,
                                                    ),
                                                  if (_showCreated)
                                                    _buildTooltipRow(
                                                      label: analyticsText(
                                                        context,
                                                        'analytics_events_created',
                                                        fallback:
                                                            'Events created',
                                                      ),
                                                      value:
                                                          item.noticesCreated,
                                                      color: _createdColor,
                                                      fontSize: metricFont,
                                                    ),
                                                  if (_showClosed)
                                                    _buildTooltipRow(
                                                      label: analyticsText(
                                                        context,
                                                        'analytics_events_closed',
                                                        fallback:
                                                            'Events closed',
                                                      ),
                                                      value:
                                                          item.noticesFinished,
                                                      color: _closedColor,
                                                      fontSize: metricFont,
                                                    ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                ),
                const SizedBox(height: 8),
                Divider(color: colors.borderSubtle, height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            analyticsText(
                              context,
                              'total_calls',
                              fallback: 'Total calls',
                            ),
                            style: TextStyle(
                              color: _labelColor,
                              fontSize: isVeryCompact
                                  ? 10.0
                                  : (isCompact ? 11.0 : 12.0),
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Golos',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$totalCalls',
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: numberFontSize,
                              height: 0.92,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Golos',
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            analyticsText(
                              context,
                              'missed',
                              fallback: 'Missed',
                            ),
                            style: TextStyle(
                              color: _labelColor,
                              fontSize: isVeryCompact
                                  ? 10.0
                                  : (isCompact ? 11.0 : 12.0),
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Golos',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$totalMissed',
                            style: TextStyle(
                              color: _missedColor,
                              fontSize: numberFontSize,
                              height: 0.92,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Golos',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LegendRect extends StatelessWidget {
  const _LegendRect({
    required this.color,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? color : const Color(0xffCBD5E1);
    final effectiveText =
        enabled ? const Color(0xff64748B) : const Color(0xff94A3B8);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 22,
            decoration: BoxDecoration(
              color: effectiveColor,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              color: effectiveText,
              fontSize: ResponsiveHelper(context).captionFontSize,
              fontWeight: FontWeight.w600,
              fontFamily: 'Golos',
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendLine extends StatelessWidget {
  const _LegendLine({
    required this.color,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? color : const Color(0xffCBD5E1);
    final effectiveText =
        enabled ? const Color(0xff64748B) : const Color(0xff94A3B8);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            child: Row(
              children: [
                Expanded(child: Container(height: 2.5, color: effectiveColor)),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: effectiveColor, width: 3),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              color: effectiveText,
              fontSize: ResponsiveHelper(context).captionFontSize,
              fontWeight: FontWeight.w600,
              fontFamily: 'Golos',
            ),
          ),
        ],
      ),
    );
  }
}
