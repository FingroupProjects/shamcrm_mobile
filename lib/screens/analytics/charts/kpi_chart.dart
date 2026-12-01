import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_details_sheet.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_shimmer_loader.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:crm_task_manager/screens/analytics/utils/chart_request_policy.dart';
import 'package:crm_task_manager/screens/analytics/utils/responsive_helper.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_empty_overlay.dart';

class KpiChart extends StatefulWidget {
  const KpiChart({super.key, required this.title});

  final String title;

  @override
  State<KpiChart> createState() => _KpiChartState();
}

class _KpiChartState extends State<KpiChart> {
  int _touchedIndex = -1;
  bool _isLoading = true;
  String? _error;
  List<int> _taskData = [];
  double _completionRate = 0.0;
  int _totalTasks = 0;

  // Toggle states for pie slices
  bool _showCompleted = true;
  bool _showInProgress = true;
  bool _showOverdue = true;

  String get _title => widget.title;

  static const List<int> _previewTaskData = [35, 48, 129];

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
      final response = await apiService.getTaskChartDataV2();

      AnalyticsChartRequestPolicy.reset(chartId, readyState: this);
      if (!mounted) return;
      setState(() {
        _taskData = response.data;
        _completionRate = response.completionRate;
        _totalTasks = response.total;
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
    if (_total == 0) return;
    final colors = context.appColors;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: analyticsDetailsSheetConstraints(context),
      backgroundColor: colors.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: colors.iconSecondary),
                  ),
                ],
              ),
              SizedBox(height: ResponsiveHelper(context).smallSpacing),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  analyticsText(context, 'completed', fallback: 'Completed'),
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    fontFamily: 'Golos',
                  ),
                ),
                trailing: Text(
                  '$_completed',
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.success,
                    fontFamily: 'Golos',
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  analyticsText(
                    context,
                    'in_progress',
                    fallback: 'In progress',
                  ),
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    fontFamily: 'Golos',
                  ),
                ),
                trailing: Text(
                  '$_inProgress',
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.buttonPrimaryBg,
                    fontFamily: 'Golos',
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  analyticsText(context, 'overdue', fallback: 'Overdue'),
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    fontFamily: 'Golos',
                  ),
                ),
                trailing: Text(
                  '$_overdue',
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.error,
                    fontFamily: 'Golos',
                  ),
                ),
              ),
              Divider(height: 1, color: colors.borderSubtle),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  analyticsText(
                    context,
                    'total_tasks',
                    fallback: 'Total tasks',
                  ),
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    fontFamily: 'Golos',
                  ),
                ),
                trailing: Text(
                  '$_total',
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).bodyFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                    fontFamily: 'Golos',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  int get _total => _totalTasks > 0
      ? _totalTasks
      : (_taskData.isEmpty ? 0 : _taskData.reduce((a, b) => a + b));
  int get _completed =>
      _taskData.isNotEmpty && _taskData.length > 2 ? _taskData[2] : 0;
  int get _inProgress => _taskData.isNotEmpty ? _taskData[0] : 0;
  int get _overdue =>
      _taskData.isNotEmpty && _taskData.length > 1 ? _taskData[1] : 0;

  double _calloutMaxWidth(double width) {
    final target = width * 0.44;
    return target.clamp(120.0, 180.0);
  }

  String _truncateCalloutLabel(String value, {int maxChars = 20}) {
    final normalized = value.trim();
    if (normalized.length <= maxChars) return normalized;
    return '${normalized.substring(0, maxChars)}...';
  }

  Widget _buildPieCallout(
    Size size,
    List<_KpiSlice> slices,
  ) {
    final colors = context.appColors;
    if (_touchedIndex < 0 || _touchedIndex >= slices.length) {
      return const SizedBox.shrink();
    }

    final total = slices.fold<double>(0, (sum, item) => sum + item.value);
    if (total <= 0) return const SizedBox.shrink();

    final selected = slices[_touchedIndex];

    const startAngleDeg = -90.0;
    var cumulativeDeg = 0.0;
    for (int i = 0; i < _touchedIndex; i++) {
      cumulativeDeg += (slices[i].value / total) * 360.0;
    }
    final sweepDeg = (selected.value / total) * 360.0;
    final midAngleDeg = startAngleDeg + cumulativeDeg + (sweepDeg / 2);
    final rad = midAngleDeg * math.pi / 180;

    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.shortestSide * 0.28;
    final anchor = Offset(
      center.dx + math.cos(rad) * outerRadius,
      center.dy + math.sin(rad) * outerRadius,
    );
    final isRight = math.cos(rad) >= 0;

    final bubbleWidth = _calloutMaxWidth(size.width);
    const bubbleHeight = 52.0;
    const outerPadding = 8.0;
    final bubbleTop = anchor.dy >= center.dy
        ? outerPadding
        : (size.height - bubbleHeight - outerPadding);
    final bubbleLeft =
        isRight ? (size.width - bubbleWidth - outerPadding) : outerPadding;
    final bubbleCenterY = bubbleTop + (bubbleHeight / 2);

    final radialOut = Offset(
      center.dx + math.cos(rad) * (outerRadius + 12),
      center.dy + math.sin(rad) * (outerRadius + 12),
    );
    final verticalTurn = Offset(
      radialOut.dx,
      bubbleCenterY.clamp(12.0, size.height - 12.0),
    );
    final lineEndX = isRight ? bubbleLeft : (bubbleLeft + bubbleWidth);
    final lineEnd = Offset(lineEndX, bubbleCenterY);

    return Stack(
      children: [
        CustomPaint(
          size: size,
          painter: _KpiCalloutPainter(
            color: selected.color,
            ringColor: colors.surfacePrimary,
            anchor: anchor,
            radialOut: radialOut,
            verticalTurn: verticalTurn,
            end: lineEnd,
          ),
        ),
        Positioned(
          left: bubbleLeft,
          top: bubbleTop,
          width: bubbleWidth,
          height: bubbleHeight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surfacePrimary,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: selected.color.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected.color,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _truncateCalloutLabel(selected.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ResponsiveHelper(context).smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      fontFamily: 'Golos',
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  '${selected.value.toInt()}',
                  style: TextStyle(
                    fontSize: ResponsiveHelper(context).captionFontSize,
                    fontWeight: FontWeight.w700,
                    color: selected.color,
                    fontFamily: 'Golos',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final responsive = ResponsiveHelper(context);
    final isEmpty = _total == 0;
    final displayTaskData = isEmpty ? _previewTaskData : _taskData;
    final displayCompleted =
        displayTaskData.isNotEmpty && displayTaskData.length > 2
            ? displayTaskData[2]
            : 0;
    final displayInProgress =
        displayTaskData.isNotEmpty ? displayTaskData[0] : 0;
    final displayOverdue =
        displayTaskData.isNotEmpty && displayTaskData.length > 1
            ? displayTaskData[1]
            : 0;
    final allSlices = <_KpiSlice>[
      if (_showCompleted)
        _KpiSlice(
          label: analyticsText(context, 'completed', fallback: 'Completed'),
          value: displayCompleted.toDouble(),
          color: colors.success,
        ),
      if (_showInProgress)
        _KpiSlice(
          label: analyticsText(
            context,
            'in_progress',
            fallback: 'In progress',
          ),
          value: displayInProgress.toDouble(),
          color: colors.buttonPrimaryBg,
        ),
      if (_showOverdue)
        _KpiSlice(
          label: analyticsText(context, 'overdue', fallback: 'Overdue'),
          value: displayOverdue.toDouble(),
          color: colors.error,
        ),
    ];
    final slices = allSlices.where((s) => s.value > 0).toList();
    if (slices.isEmpty && !isEmpty) {
      // All toggled off — show placeholder
      slices.add(_KpiSlice(label: '', value: 1, color: colors.borderSubtle));
    }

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
          // Header
          Padding(
            padding: EdgeInsets.all(responsive.cardPadding),
            child: Row(
              children: [
                Container(
                  width: ResponsiveHelper(context).iconSize,
                  height: ResponsiveHelper(context).iconSize,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff6366F1), Color(0xff4F46E5)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xff6366F1).withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.task_alt,
                    color: colors.textInverse,
                    size: ResponsiveHelper(context).smallIconSize,
                  ),
                ),
                SizedBox(width: ResponsiveHelper(context).smallSpacing),
                Expanded(
                  child: Text(
                    _title,
                    style: TextStyle(
                      fontSize: responsive.titleFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      fontFamily: 'Golos',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _showDetails,
                  icon: Icon(Icons.crop_free,
                      color: colors.iconSecondary,
                      size: ResponsiveHelper(context).smallIconSize),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceElevated,
                    minimumSize: Size(36, 36),
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Toggleable legend
          if (!_isLoading && _error == null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: responsive.cardPadding),
              child: Wrap(
                spacing: responsive.spacing,
                runSpacing: 6,
                children: [
                  _buildSliceToggle(
                    color: colors.success,
                    label: analyticsText(context, 'completed',
                        fallback: 'Completed'),
                    isActive: _showCompleted,
                    onTap: () => setState(() {
                      _showCompleted = !_showCompleted;
                      _touchedIndex = -1;
                    }),
                  ),
                  _buildSliceToggle(
                    color: colors.buttonPrimaryBg,
                    label: analyticsText(
                      context,
                      'in_progress',
                      fallback: 'In progress',
                    ),
                    isActive: _showInProgress,
                    onTap: () => setState(() {
                      _showInProgress = !_showInProgress;
                      _touchedIndex = -1;
                    }),
                  ),
                  _buildSliceToggle(
                    color: colors.error,
                    label:
                        analyticsText(context, 'overdue', fallback: 'Overdue'),
                    isActive: _showOverdue,
                    onTap: () => setState(() {
                      _showOverdue = !_showOverdue;
                      _touchedIndex = -1;
                    }),
                  ),
                ],
              ),
            ),
          SizedBox(height: responsive.smallSpacing),
          // Chart
          SizedBox(
            height: responsive.smallChartHeight,
            child: _isLoading
                ? const AnalyticsChartShimmerLoader()
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: colors.error),
                            SizedBox(
                                height: ResponsiveHelper(context).smallSpacing),
                            Text(
                              analyticsText(
                                context,
                                _error!,
                                fallback: _error!,
                              ),
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: responsive.bodyFontSize,
                                fontFamily: 'Golos',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(
                                height: ResponsiveHelper(context).smallSpacing),
                            TextButton(
                              onPressed: _loadData,
                              child: Text(
                                analyticsText(
                                  context,
                                  'retry',
                                  fallback: 'Retry',
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ChartEmptyOverlay(
                        show: isEmpty,
                        child: GestureDetector(
                          onTap: _showDetails,
                          child: Padding(
                            padding: EdgeInsets.all(responsive.cardPadding),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final size = Size(
                                  constraints.maxWidth,
                                  constraints.maxHeight,
                                );

                                return Stack(
                                  children: [
                                    PieChart(
                                      PieChartData(
                                        sectionsSpace: 3,
                                        centerSpaceRadius: 50,
                                        startDegreeOffset: -90,
                                        pieTouchData: PieTouchData(
                                          touchCallback: (FlTouchEvent event,
                                              pieTouchResponse) {
                                            setState(() {
                                              if (!event
                                                      .isInterestedForInteractions ||
                                                  pieTouchResponse == null ||
                                                  pieTouchResponse
                                                          .touchedSection ==
                                                      null) {
                                                _touchedIndex = -1;
                                                return;
                                              }
                                              _touchedIndex = pieTouchResponse
                                                  .touchedSection!
                                                  .touchedSectionIndex;
                                            });
                                          },
                                        ),
                                        sections: List.generate(slices.length,
                                            (index) {
                                          final isTouched =
                                              index == _touchedIndex;
                                          final slice = slices[index];
                                          return PieChartSectionData(
                                            value: slice.value,
                                            title: '',
                                            color: slice.color,
                                            radius: isTouched ? 45 : 40,
                                          );
                                        }),
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: _buildPieCallout(size, slices),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
          ),
          // Footer
          if (_isLoading)
            AnalyticsChartFooterSkeleton(padding: responsive.cardPadding)
          else if (_error == null && _total > 0)
            Container(
              padding: EdgeInsets.all(responsive.cardPadding),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        analyticsText(
                          context,
                          'analytics_overall_kpi',
                          fallback: 'Overall KPI',
                        ),
                        style: TextStyle(
                          fontSize: responsive.smallFontSize,
                          color: colors.textSecondary,
                          fontFamily: 'Golos',
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${_completionRate.toStringAsFixed(_completionRate % 1 == 0 ? 0 : 1)}%',
                        style: TextStyle(
                          fontSize: responsive.largeFontSize,
                          fontWeight: FontWeight.w700,
                          color: colors.success,
                          fontFamily: 'Golos',
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        analyticsText(
                          context,
                          'analytics_completed_tasks_count',
                          fallback: 'Completed tasks',
                        ),
                        style: TextStyle(
                          fontSize: responsive.smallFontSize,
                          color: colors.textSecondary,
                          fontFamily: 'Golos',
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '$_completed/$_total',
                        style: TextStyle(
                          fontSize: responsive.largeFontSize,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                          fontFamily: 'Golos',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSliceToggle({
    required Color color,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final responsive = ResponsiveHelper(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isActive ? 1.0 : 0.4,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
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

class _KpiSlice {
  const _KpiSlice({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

class _KpiCalloutPainter extends CustomPainter {
  const _KpiCalloutPainter({
    required this.color,
    required this.ringColor,
    required this.anchor,
    required this.radialOut,
    required this.verticalTurn,
    required this.end,
  });

  final Color color;
  final Color ringColor;
  final Offset anchor;
  final Offset radialOut;
  final Offset verticalTurn;
  final Offset end;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(anchor.dx, anchor.dy)
      ..lineTo(radialOut.dx, radialOut.dy)
      ..lineTo(verticalTurn.dx, verticalTurn.dy)
      ..lineTo(end.dx, end.dy);

    canvas.drawPath(path, linePaint);
    canvas.drawCircle(anchor, 3.2, Paint()..color = color);
    canvas.drawCircle(
      anchor,
      5.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = ringColor,
    );
  }

  @override
  bool shouldRepaint(covariant _KpiCalloutPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.anchor != anchor ||
        oldDelegate.radialOut != radialOut ||
        oldDelegate.verticalTurn != verticalTurn ||
        oldDelegate.end != end;
  }
}
