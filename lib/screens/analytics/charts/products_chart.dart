import 'package:flutter/material.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_details_sheet.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_shimmer_loader.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/analytics/utils/chart_request_policy.dart';
import 'package:crm_task_manager/screens/analytics/utils/responsive_helper.dart';
import 'package:crm_task_manager/screens/analytics/models/top_selling_products_model.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_empty_overlay.dart';

class ProductsChart extends StatefulWidget {
  const ProductsChart({
    super.key,
    required this.title,
    this.fetchData,
    this.sortBySoldDescending = true,
    this.treatZeroSoldAsEmpty = true,
    this.footerProductLabelKey = 'analytics_top_product',
    this.footerProductFallback = 'Top product',
  });

  final String title;

  /// Если не задано, грузим топ продаваемых товаров.
  final Future<TopSellingProductsResponse> Function()? fetchData;

  /// Для топа сортируем по продажам вниз. Для худших оставляем порядок API.
  final bool sortBySoldDescending;

  /// У топа нулевые продажи считаем пустым графиком.
  /// У худших нули — нормальные данные, preview не подставляем.
  final bool treatZeroSoldAsEmpty;

  /// Подпись внизу слева: «Топ продукт» или «Непродаваемый товар».
  final String footerProductLabelKey;
  final String footerProductFallback;

  @override
  State<ProductsChart> createState() => _ProductsChartState();
}

class _ProductsChartState extends State<ProductsChart> {
  bool _isLoading = true;
  String? _error;
  TopSellingProductsResponse? _data;

  String get _title => widget.title;

  static final List<TopSellingProductItem> _previewItems = [
    TopSellingProductItem(
      goodId: 1,
      name: 'Gold Ring 585',
      totalSold: 120,
      successful: 97,
      cancelled: 23,
      conversion: 80.8,
      revenue: 54000000,
      revenueFormatted: '54 000 000',
    ),
    TopSellingProductItem(
      goodId: 2,
      name: 'Classic Earrings',
      totalSold: 85,
      successful: 71,
      cancelled: 14,
      conversion: 83.5,
      revenue: 31500000,
      revenueFormatted: '31 500 000',
    ),
    TopSellingProductItem(
      goodId: 3,
      name: 'Silver Chain',
      totalSold: 93,
      successful: 81,
      cancelled: 12,
      conversion: 87.1,
      revenue: 22400000,
      revenueFormatted: '22 400 000',
    ),
    TopSellingProductItem(
      goodId: 4,
      name: 'Gold Bracelet',
      totalSold: 67,
      successful: 58,
      cancelled: 9,
      conversion: 86.6,
      revenue: 28900000,
      revenueFormatted: '28 900 000',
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
      final fetch =
          widget.fetchData ?? apiService.getTopSellingProductsChartV2;
      final response = await fetch();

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
    if (_data == null || _data!.list.isEmpty) return;
    final items = _data!.list;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: analyticsDetailsSheetConstraints(context),
      backgroundColor: context.appColors.surfacePrimary,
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
                        fontSize: ResponsiveHelper(context).bodyFontSize,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.textPrimary,
                        fontFamily: 'Golos',
                      ),
                      maxLines: 2,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close,
                        color: context.appColors.iconSecondary),
                  ),
                ],
              ),
              SizedBox(height: ResponsiveHelper(context).smallSpacing),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.name,
                        style: TextStyle(
                          fontSize: ResponsiveHelper(context).bodyFontSize,
                          fontWeight: FontWeight.w600,
                          color: context.appColors.textPrimary,
                          fontFamily: 'Golos',
                        ),
                      ),
                      subtitle: Text(
                        '${analyticsText(context, 'analytics_sold', fallback: 'Sold')}: ${item.totalSold} • ${analyticsText(context, 'successful', fallback: 'Successful')}: ${item.successful}',
                        style: TextStyle(
                          fontSize: ResponsiveHelper(context).smallFontSize,
                          color: context.appColors.textSecondary,
                          fontFamily: 'Golos',
                        ),
                      ),
                      trailing: Text(
                        item.revenueFormatted.isNotEmpty
                            ? item.revenueFormatted
                            : item.revenue.toStringAsFixed(0),
                        style: TextStyle(
                          fontSize: ResponsiveHelper(context).bodyFontSize,
                          fontWeight: FontWeight.w600,
                          color: context.appColors.warning,
                          fontFamily: 'Golos',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<TopSellingProductItem> get _topItems {
    final list = _data?.list ?? [];
    final items = List<TopSellingProductItem>.from(list);
    if (widget.sortBySoldDescending) {
      items.sort((a, b) => b.totalSold.compareTo(a.totalSold));
    }
    // Keep every product from the API. Extra bars stay visible via inner scroll.
    return items;
  }

  String _shortName(String name) {
    if (name.length <= 12) return name;
    return '${name.substring(0, 12)}…';
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveHelper(context);
    final isEmpty = _topItems.isEmpty ||
        (widget.treatZeroSoldAsEmpty &&
            _topItems.every((item) => item.totalSold == 0));
    final displayItems = isEmpty ? _previewItems : _topItems;
    final maxSold = displayItems.isEmpty
        ? 0.0
        : displayItems
            .map((e) => e.totalSold.toDouble())
            .reduce((a, b) => a > b ? a : b);

    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surfacePrimary,
        borderRadius: BorderRadius.circular(responsive.borderRadius),
        border: Border.all(color: context.appColors.borderSubtle),
        boxShadow: context.appShadows.card,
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
                      colors: [Color(0xffF97316), Color(0xffEA580C)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xffF97316).withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    color: context.appColors.textInverse,
                    size: ResponsiveHelper(context).smallIconSize,
                  ),
                ),
                SizedBox(width: ResponsiveHelper(context).smallSpacing),
                Expanded(
                  child: Text(
                    _title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: responsive.titleFontSize,
                      fontWeight: FontWeight.w600,
                      color: context.appColors.textPrimary,
                      fontFamily: 'Golos',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _showDetails,
                  icon: Icon(Icons.crop_free,
                      color: context.appColors.iconSecondary,
                      size: ResponsiveHelper(context).smallIconSize),
                  style: IconButton.styleFrom(
                    backgroundColor: context.appColors.backgroundSecondary,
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
          // Chart
          SizedBox(
            height: 400,
            child: _isLoading
                ? const AnalyticsChartShimmerLoader()
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: Color(0xffEF4444)),
                            SizedBox(
                                height: ResponsiveHelper(context).smallSpacing),
                            Text(
                              analyticsText(
                                context,
                                _error!,
                                fallback: _error!,
                              ),
                              style: TextStyle(
                                color: context.appColors.textSecondary,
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
                    : LayoutBuilder(
                        builder: (context, chartConstraints) {
                          // Same density as before (~7 bars in 400px). More items scroll inside.
                          const visibleBars = 7;
                          final itemCount = displayItems.length;
                          final innerHeight = itemCount <= visibleBars
                              ? chartConstraints.maxHeight
                              : chartConstraints.maxHeight /
                                  visibleBars *
                                  itemCount;

                          return ChartEmptyOverlay(
                            show: isEmpty,
                            child: SingleChildScrollView(
                              child: SizedBox(
                                height: innerHeight,
                                width: chartConstraints.maxWidth,
                                child: GestureDetector(
                                  onTap: _showDetails,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                        right: 20, left: 10, bottom: 20),
                                    child: RotatedBox(
                                      quarterTurns: 1,
                                      child: BarChart(
                                BarChartData(
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: maxSold <= 0 ? 1 : maxSold + 5,
                                  barTouchData: BarTouchData(
                                    enabled: true,
                                    touchTooltipData: BarTouchTooltipData(
                                      getTooltipColor: (group) =>
                                          context.appColors.surfacePrimary,
                                      tooltipBorder: BorderSide(
                                        color: context.appColors.borderSubtle,
                                      ),
                                      tooltipRoundedRadius: 10,
                                      tooltipPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      tooltipMargin: 10,
                                      fitInsideHorizontally: true,
                                      fitInsideVertically: true,
                                      getTooltipItem:
                                          (group, groupIndex, rod, rodIndex) {
                                        final item =
                                            displayItems[group.x.toInt()];
                                        final revenueText = item
                                                .revenueFormatted.isNotEmpty
                                            ? item.revenueFormatted
                                            : item.revenue.toStringAsFixed(0);
                                        return BarTooltipItem(
                                          '${item.name}\n',
                                          TextStyle(
                                            color:
                                                context.appColors.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: responsive.smallFontSize,
                                            fontFamily: 'Golos',
                                          ),
                                          children: [
                                            TextSpan(
                                              text:
                                                  '${analyticsText(context, 'analytics_sold', fallback: 'Sold')}: ${item.totalSold}\n',
                                              style: TextStyle(
                                                color:
                                                    context.appColors.warning,
                                                fontWeight: FontWeight.w600,
                                                fontSize:
                                                    responsive.smallFontSize,
                                                fontFamily: 'Golos',
                                              ),
                                            ),
                                            TextSpan(
                                              text:
                                                  '${analyticsText(context, 'successful', fallback: 'Successful')}: ${item.successful}\n',
                                              style: TextStyle(
                                                color:
                                                    context.appColors.success,
                                                fontWeight: FontWeight.w600,
                                                fontSize:
                                                    responsive.smallFontSize,
                                                fontFamily: 'Golos',
                                              ),
                                            ),
                                            TextSpan(
                                              text:
                                                  '${analyticsText(context, 'cancelled', fallback: 'Cancelled')}: ${item.cancelled}\n',
                                              style: TextStyle(
                                                color: context.appColors.error,
                                                fontWeight: FontWeight.w600,
                                                fontSize:
                                                    responsive.smallFontSize,
                                                fontFamily: 'Golos',
                                              ),
                                            ),
                                            TextSpan(
                                              text:
                                                  '${analyticsText(context, 'analytics_revenue', fallback: 'Revenue')}: $revenueText',
                                              style: TextStyle(
                                                color: context
                                                    .appColors.textSecondary,
                                                fontWeight: FontWeight.w600,
                                                fontSize:
                                                    responsive.smallFontSize,
                                                fontFamily: 'Golos',
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                  titlesData: FlTitlesData(
                                    show: true,
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 120,
                                        getTitlesWidget: (value, meta) {
                                          final index = value.toInt();
                                          if (index >= 0 &&
                                              index < displayItems.length) {
                                            return RotatedBox(
                                              quarterTurns: 3,
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                  _shortName(
                                                      displayItems[index].name),
                                                  style: TextStyle(
                                                    color: context.appColors
                                                        .textSecondary,
                                                    fontSize: responsive
                                                        .xSmallFontSize,
                                                    fontFamily: 'Golos',
                                                  ),
                                                ),
                                              ),
                                            );
                                          }
                                          return const SizedBox.shrink();
                                        },
                                      ),
                                    ),
                                    leftTitles: AxisTitles(
                                      axisNameWidget: Text(
                                        analyticsText(
                                          context,
                                          'quantity',
                                          fallback: 'Quantity',
                                        ),
                                        style: TextStyle(
                                          fontSize: responsive.smallFontSize,
                                          color: context.appColors.textMuted,
                                          fontFamily: 'Golos',
                                        ),
                                      ),
                                      axisNameSize: 16,
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 36,
                                        getTitlesWidget: (value, meta) {
                                          return RotatedBox(
                                            quarterTurns: 3,
                                            child: Padding(
                                              padding: EdgeInsets.zero,
                                              child: Text(
                                                value.toInt().toString(),
                                                style: TextStyle(
                                                  color: context
                                                      .appColors.textSecondary,
                                                  fontSize:
                                                      responsive.smallFontSize,
                                                  fontFamily: 'Golos',
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    topTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                  ),
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    horizontalInterval: maxSold <= 0
                                        ? 1
                                        : (maxSold / 5).ceilToDouble(),
                                    getDrawingHorizontalLine: (value) {
                                      return FlLine(
                                        color: context.appColors.borderSubtle,
                                        strokeWidth: 1,
                                      );
                                    },
                                  ),
                                  borderData: FlBorderData(show: false),
                                  barGroups: displayItems
                                      .asMap()
                                      .entries
                                      .map((entry) => _makeGroupData(entry.key,
                                          entry.value.totalSold.toDouble()))
                                      .toList(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                        },
                      ),
          ),
          // Footer
          if (_isLoading)
            AnalyticsChartFooterSkeleton(padding: responsive.cardPadding)
          else if (_error == null)
            Container(
              padding: EdgeInsets.all(responsive.cardPadding),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.appColors.borderSubtle),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Long product names must shrink. Otherwise the footer Row overflows.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          analyticsText(
                            context,
                            widget.footerProductLabelKey,
                            fallback: widget.footerProductFallback,
                          ),
                          style: TextStyle(
                            fontSize: responsive.smallFontSize,
                            color: context.appColors.textSecondary,
                            fontFamily: 'Golos',
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          _data?.top.name.isNotEmpty == true
                              ? _data!.top.name
                              : (_topItems.isNotEmpty
                                  ? _topItems.first.name
                                  : '-'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: responsive.largeFontSize,
                            fontWeight: FontWeight.w700,
                            color: context.appColors.textPrimary,
                            fontFamily: 'Golos',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        analyticsText(
                          context,
                          'analytics_total_sold',
                          fallback: 'Total sold',
                        ),
                        style: TextStyle(
                          fontSize: responsive.smallFontSize,
                          color: context.appColors.textSecondary,
                          fontFamily: 'Golos',
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${_topItems.isNotEmpty ? _topItems.fold<int>(0, (sum, item) => sum + item.totalSold) : 0} ${analyticsText(context, 'analytics_piece_suffix', fallback: 'pcs')}',
                        style: TextStyle(
                          fontSize: responsive.largeFontSize,
                          fontWeight: FontWeight.w700,
                          color: context.appColors.textPrimary,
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

  BarChartGroupData _makeGroupData(int x, double value) {
    final colors = [
      [const Color(0xffF97316), const Color(0xffEA580C)],
      [const Color(0xff6366F1), const Color(0xff4F46E5)],
      [const Color(0xff10B981), const Color(0xff059669)],
      [const Color(0xffEC4899), const Color(0xffDB2777)],
      [const Color(0xff8B5CF6), const Color(0xff7C3AED)],
      [const Color(0xff06B6D4), const Color(0xff0891B2)],
      [const Color(0xffF59E0B), const Color(0xffD97706)],
    ];

    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: value,
          gradient: LinearGradient(
            colors: colors[x % colors.length],
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
          ),
          width: 20,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(6),
          ),
        ),
      ],
    );
  }
}
