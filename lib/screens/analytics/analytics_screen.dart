import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'dart:convert';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/utils/nav_list_padding.dart';
import 'package:crm_task_manager/screens/analytics/widgets/chart_shimmer_loader.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/analytics/charts/advertising_roi_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/connected_accounts_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/conversion_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/goals_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/kpi_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/lead_conversion_statuses_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/managers_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/orders_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/products_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/refusal_reasons_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/replies_messages_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/sources_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/speed_gauge.dart';
import 'package:crm_task_manager/screens/analytics/charts/targeted_ads_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/task_stats_by_project_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/telephony_by_hour_chart.dart';
import 'package:crm_task_manager/screens/analytics/charts/telephony_events_chart.dart';
import 'package:crm_task_manager/screens/analytics/models/dashboard_setting_item.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/utils/chart_request_policy.dart';
import 'package:crm_task_manager/screens/analytics/widgets/analytics_filter_sheet.dart';
import 'package:crm_task_manager/screens/analytics/widgets/analytics_stat_card.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/sales_planning/widgets/sales_plan_dashboard_widget.dart';
import 'package:crm_task_manager/services/dashboard_prefetch_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    Key? key,
    this.showAppBar = true,
    this.filterTrigger = 0,
    this.chartSettingsTrigger = 0,
    this.showStatistics = true,
    this.showInitialLoader = true,
    this.onFirstContentReady,
  }) : super(key: key);

  final bool showAppBar;
  final int filterTrigger;
  final int chartSettingsTrigger;
  final bool showStatistics;
  final bool showInitialLoader;
  final VoidCallback? onFirstContentReady;

  @override
  _AnalyticsScreenState createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  static const String _defaultPeriodKey = 'current_year';
  static const String _allPeriodKey = 'all';
  static const Set<String> _defaultHiddenChartKeys = {
    'replies_to_messages',
    'task_statistics_by_project',
    'targeted_advertising',
    'connected_accounts',
    'advertising_effectiveness',
    'calls_by_hour',
  };
  static const Map<String, String> _fallbackChartTitles = {
    'conversion': 'Lead conversion',
    'lead_sources': 'Lead sources',
    'manager_deals': 'Deals by managers',
    'speed_chart': 'Lead processing speed',
    'achieving_goals': 'Goal achievement',
    'achieving_tasks': 'Task completion (KPI)',
    'online_store_orders': 'Online store orders',
    'top_selling_products': 'Top selling products',
    'worst_selling_products': 'Top unsold products',
    'telephony_and_events': 'Telephony and events',
    'replies_to_messages': 'Replies to messages',
    'task_statistics_by_project': 'Task statistics by project',
    'project_statistics': 'Project statistics',
    'targeted_advertising': 'Targeted advertising (Meta Ads)',
    'connected_accounts': 'Connected accounts',
    'advertising_effectiveness': 'Advertising effectiveness (ROI)',
    'conversion_by_statuses': 'Conversion by statuses',
    'calls_by_hour': 'Calls by hour',
    'refusal_reasons': 'Refusal reasons',
  };

  static const List<String> _defaultVisibleChartKeys = [
    'conversion',
    'lead_sources',
    'manager_deals',
    'speed_chart',
    'achieving_goals',
    'achieving_tasks',
    'online_store_orders',
    'top_selling_products',
    'telephony_and_events',
    'conversion_by_statuses',
  ];

  static List<DashboardSettingItem> _defaultChartSettings() {
    return [
      for (var i = 0; i < _defaultVisibleChartKeys.length; i++)
        DashboardSettingItem(
          id: i + 1,
          name: _fallbackChartTitles[_defaultVisibleChartKeys[i]] ??
              _defaultVisibleChartKeys[i],
          nameEn: _defaultVisibleChartKeys[i],
          position: i + 1,
        ),
    ];
  }

  String? _selectedPeriodKey;
  List<String> _selectedManagerIds = [];
  List<String> _selectedFunnelIds = [];
  List<String> _selectedSourceIds = [];
  int _chartsVersion = 0;
  String? _chartSettingsError;
  final Map<String, String> _chartTitlesByKey = {};
  final Set<String> _availableChartKeys = {};
  List<DashboardSettingItem> _orderedChartSettings = [];
  bool _hasResolvedChartSettings = false;

  // Local reorder state – canonical keys in user-defined order
  List<String> _localChartOrder = [];

  // Stats data
  bool _hasLoadedStatsOnce = false;
  String _totalLeads = '0';
  String _closedDeals = '0';
  String _totalRevenue = '0';
  String _conversionRate = '0%';
  double _leadsChange = 0.0;
  double _dealsChange = 0.0;
  double _revenueChange = 0.0;
  double _conversionChange = 0.0;
  int _lastFilterTrigger = 0;
  int _lastChartSettingsTrigger = 0;
  bool _didNotifyFirstContentReady = false;
  Map<String, bool> _chartVisibility = {};
  late final _ChartRevealController _revealController;

  void _notifyFirstContentReady() {
    if (_didNotifyFirstContentReady) return;
    _didNotifyFirstContentReady = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFirstContentReady?.call();
    });
  }

  @override
  void initState() {
    super.initState();
    _lastFilterTrigger = widget.filterTrigger;
    _lastChartSettingsTrigger = widget.chartSettingsTrigger;
    _selectedPeriodKey = _defaultPeriodKey;
    _orderedChartSettings = _defaultChartSettings();
    _hasResolvedChartSettings = true;
    _initializeDefaultFilters();
    _revealController = _ChartRevealController(
      batchSize: 1,
    )..addListener(_onRevealControllerChanged);
    _loadStats();
    _loadDashboardSettings();
    _loadChartVisibilityPrefs();
    _loadLocalChartOrder();
  }

  void _onRevealControllerChanged() {
    if (_revealController.batchRevealed) {
      _notifyFirstContentReady();
    }
  }

  @override
  void dispose() {
    _revealController
      ..removeListener(_onRevealControllerChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _initializeDefaultFilters() async {
    await DashboardPrefetchService.applyDefaultFilters();
    if (!mounted) return;

    final salesFunnelId = await ApiService().getSelectedSalesFunnel();
    if (salesFunnelId != null &&
        salesFunnelId.isNotEmpty &&
        (_selectedFunnelIds.length != 1 ||
            _selectedFunnelIds.first != salesFunnelId)) {
      setState(() {
        _selectedFunnelIds = [salesFunnelId];
      });
    }
  }

  @override
  void didUpdateWidget(covariant AnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.showAppBar && widget.filterTrigger != _lastFilterTrigger) {
      _lastFilterTrigger = widget.filterTrigger;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showFilterSheet();
        }
      });
    }
    if (!widget.showAppBar &&
        widget.chartSettingsTrigger != _lastChartSettingsTrigger) {
      _lastChartSettingsTrigger = widget.chartSettingsTrigger;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showChartSettingsSheet();
        }
      });
    }
  }

  Future<String> _chartVisibilityPrefsKey() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('userID') ?? '0';
    final organizationId = prefs.getString('selectedOrganization') ?? '0';
    return 'crm_dashboard_chart_visibility_v1_${userId}_$organizationId';
  }

  Future<String> _chartOrderPrefsKey() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('userID') ?? '0';
    final organizationId = prefs.getString('selectedOrganization') ?? '0';
    return 'crm_dashboard_chart_order_v1_${userId}_$organizationId';
  }

  Future<void> _loadLocalChartOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _chartOrderPrefsKey();
      final raw = prefs.getString(key);
      if (raw == null || raw.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _localChartOrder = [];
        });
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        if (!mounted) return;
        setState(() {
          _localChartOrder = [];
        });
        return;
      }
      final order = decoded.whereType<String>().toList();
      if (!mounted) return;
      setState(() {
        _localChartOrder = order;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _localChartOrder = [];
      });
    }
  }

  Future<void> _saveLocalChartOrder(List<String> order) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _chartOrderPrefsKey();
    await prefs.setString(key, jsonEncode(order));
  }

  Future<void> _loadChartVisibilityPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _chartVisibilityPrefsKey();
      final raw = prefs.getString(key);
      if (raw == null || raw.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _chartVisibility = {};
        });
        return;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        if (!mounted) return;
        setState(() {
          _chartVisibility = {};
        });
        return;
      }

      final map = <String, bool>{};
      decoded.forEach((k, v) {
        if (k is String && v is bool) {
          map[k] = v;
        }
      });

      if (!mounted) return;
      setState(() {
        _chartVisibility = map;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _chartVisibility = {};
      });
    }
  }

  Future<void> _saveChartVisibilityPrefs(Map<String, bool> value) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _chartVisibilityPrefsKey();
    await prefs.setString(key, jsonEncode(value));
  }

  bool _isChartEnabled(String canonicalKey) {
    final saved = _chartVisibility[canonicalKey];
    if (saved != null) return saved;
    return !_defaultHiddenChartKeys.contains(canonicalKey);
  }

  List<_ChartVisibilitySettingEntry> _buildChartSettingsEntries() {
    // Build the canonical entry map from server/default settings
    final entryMap = <String, _ChartVisibilitySettingEntry>{};
    for (final item in _orderedChartSettings) {
      final rawKey = item.nameEn.trim();
      if (rawKey.isEmpty) continue;
      final canonicalKey = _chartCanonicalKey(rawKey);
      if (canonicalKey == null || entryMap.containsKey(canonicalKey)) continue;
      entryMap[canonicalKey] = _ChartVisibilitySettingEntry(
        key: canonicalKey,
        title: analyticsChartTitle(
          context,
          canonicalKey,
          fallback: item.name.trim().isNotEmpty
              ? item.name
              : (_fallbackChartTitles[canonicalKey] ?? canonicalKey),
        ),
      );
    }

    // Apply user-defined local order if available
    final entries = <_ChartVisibilitySettingEntry>[];
    final added = <String>{};
    if (_localChartOrder.isNotEmpty) {
      for (final key in _localChartOrder) {
        final entry = entryMap[key];
        if (entry != null && !added.contains(key)) {
          entries.add(entry);
          added.add(key);
        }
      }
    }
    // Append any entries not yet added (new charts from server)
    for (final entry in entryMap.values) {
      if (!added.contains(entry.key)) {
        entries.add(entry);
        added.add(entry.key);
      }
    }

    return entries;
  }

  Future<void> _loadDashboardSettings() async {
    try {
      final apiService = ApiService();
      final settings = await apiService.getDashboardSettingsV2();

      final titlesByKey = <String, String>{};
      final keys = <String>{};
      final orderedSettings = <DashboardSettingItem>[];

      for (final DashboardSettingItem item in settings) {
        final key = item.nameEn.trim();
        if (key.isEmpty) continue;
        keys.add(key);
        titlesByKey[key] = item.name;
        orderedSettings.add(item);
      }

      orderedSettings.sort((a, b) {
        final aPos = a.position > 0 ? a.position : 1 << 30;
        final bPos = b.position > 0 ? b.position : 1 << 30;
        if (aPos != bPos) return aPos.compareTo(bPos);
        return a.id.compareTo(b.id);
      });

      if (!mounted) return;
      final nextCanonicalKeys = _canonicalKeysOf(orderedSettings);
      if (orderedSettings.isEmpty || nextCanonicalKeys.isEmpty) {
        _finishChartSettingsWithFallback();
        return;
      }

      final currentCanonicalKeys = _canonicalKeysOf(_orderedChartSettings);
      final sameOrder =
          _sameStringList(currentCanonicalKeys, nextCanonicalKeys);
      final sameTitles = titlesByKey.length == _chartTitlesByKey.length &&
          titlesByKey.entries
              .every((entry) => _chartTitlesByKey[entry.key] == entry.value);

      if (_hasResolvedChartSettings &&
          sameOrder &&
          sameTitles &&
          _chartSettingsError == null) {
        return;
      }

      setState(() {
        _availableChartKeys
          ..clear()
          ..addAll(keys);
        _chartTitlesByKey
          ..clear()
          ..addAll(titlesByKey);
        _orderedChartSettings = orderedSettings;
        _hasResolvedChartSettings = true;
        _chartSettingsError = null;
      });
    } catch (_) {
      _finishChartSettingsWithFallback();
    }
  }

  void _finishChartSettingsWithFallback() {
    if (!mounted) return;
    if (_hasResolvedChartSettings && _orderedChartSettings.isNotEmpty) return;
    setState(() {
      _orderedChartSettings = _defaultChartSettings();
      _hasResolvedChartSettings = true;
    });
  }

  Future<void> _loadStats() async {
    try {
      final apiService = ApiService();

      final stats = await apiService.getDashboardStatisticsV2();

      setState(() {
        _totalLeads = _formatCount(stats.leads.count);
        _closedDeals = _formatCount(stats.deals.count);
        _totalRevenue = _formatMoney(stats.totalSum.count);
        _conversionRate = '${stats.conversion.count.toStringAsFixed(2)}%';
        _leadsChange = stats.leads.percent;
        _dealsChange = stats.deals.percent;
        _revenueChange = stats.totalSum.percent;
        _conversionChange = stats.conversion.percent;
        _hasLoadedStatsOnce = true;
      });
    } catch (e) {
      // Keep default values on error
    }
  }

  String _formatCount(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  String _formatMoney(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return _formatCount(value);
  }

  Future<void> _refreshData({bool reloadCharts = true}) async {
    ApiService.clearAnalyticsResponseCache();
    if (reloadCharts && mounted) {
      setState(() {
        _chartsVersion++;
        _hasLoadedStatsOnce = false;
        _revealController.reset();
      });
    }
    await Future.wait([
      _loadStats(),
      _loadDashboardSettings(),
    ]);
  }

  List<String> _canonicalKeysOf(List<DashboardSettingItem> items) {
    final keys = <String>[];
    final added = <String>{};
    for (final item in items) {
      final canonicalKey = _chartCanonicalKey(item.nameEn.trim());
      if (canonicalKey == null || added.contains(canonicalKey)) continue;
      added.add(canonicalKey);
      keys.add(canonicalKey);
    }
    return keys;
  }

  bool _sameStringList(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  String? _chartCanonicalKey(String key) {
    const aliases = <String, String>{
      'conversion': 'conversion',
      'lead_sources': 'lead_sources',
      'manager_deals': 'manager_deals',
      'speed_chart': 'speed_chart',
      'achieving_goals': 'achieving_goals',
      'achieving_tasks': 'achieving_tasks',
      'kpi_tasks': 'achieving_tasks',
      'task_kpi': 'achieving_tasks',
      'task_chart': 'achieving_tasks',
      'online_store_orders': 'online_store_orders',
      'top_selling_products': 'top_selling_products',
      'worst_selling_products': 'worst_selling_products',
      'telephony_and_events': 'telephony_and_events',
      'replies_to_messages': 'replies_to_messages',
      'message_replies': 'replies_to_messages',
      'task_statistics_by_project': 'task_statistics_by_project',
      'task_stats_by_project': 'task_statistics_by_project',
      'project_statistics': 'task_statistics_by_project',
      'targeted_advertising': 'targeted_advertising',
      'connected_accounts': 'connected_accounts',
      'advertising_effectiveness': 'advertising_effectiveness',
      'conversion_by_statuses': 'conversion_by_statuses',
      'calls_by_hour': 'calls_by_hour',
      'telephony_and_events_by_hour': 'calls_by_hour',
      'refusal_reasons': 'refusal_reasons',
      'reasons_for_refusal': 'refusal_reasons',
      'reason_for_refusal': 'refusal_reasons',
      'reason_for_refusals': 'refusal_reasons',
      'refusals': 'refusal_reasons',
      'refusal': 'refusal_reasons',
      'rejection_reasons': 'refusal_reasons',
    };
    final alias = aliases[key];
    if (alias != null) return alias;
    final normalized = key.toLowerCase();
    if (normalized.contains('refusal') || normalized.contains('reject')) {
      return 'refusal_reasons';
    }
    return null;
  }

  Widget _buildStatsSkeletonCard() {
    return const AnalyticsStatCardSkeleton();
  }

  Widget _buildChartOrderPlaceholder() {
    return const AnalyticsFullCardSkeleton();
  }

  List<Widget> _buildChartWidgets() {
    if (!_hasResolvedChartSettings) {
      return [
        for (var i = 0; i < 3; i++)
          _KeepAliveChart(
            key: ValueKey('chart_order_placeholder_$i'),
            child: _buildChartOrderPlaceholder(),
          ),
      ];
    }

    if (_chartSettingsError != null &&
        _availableChartKeys.isEmpty &&
        _orderedChartSettings.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Text(
                analyticsText(
                  context,
                  _chartSettingsError!,
                  fallback: _chartSettingsError!,
                ),
                style: TextStyle(
                  color: context.appColors.textSecondary,
                  fontSize: 14,
                  fontFamily: 'Gilroy',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loadDashboardSettings,
                child: Text(
                  analyticsText(context, 'retry', fallback: 'Retry'),
                ),
              ),
            ],
          ),
        ),
      ];
    }

    final widgets = <Widget>[];
    final addedCanonicalKeys = <String>{};

    // Build the ordered list, respecting local user order first
    final settingsCopy = List<DashboardSettingItem>.from(_orderedChartSettings);
    List<DashboardSettingItem> orderedItems;
    if (_localChartOrder.isNotEmpty) {
      // Re-sort by local order
      final indexMap = <String, int>{
        for (var i = 0; i < _localChartOrder.length; i++)
          _localChartOrder[i]: i,
      };
      settingsCopy.sort((a, b) {
        final aKey = _chartCanonicalKey(a.nameEn.trim());
        final bKey = _chartCanonicalKey(b.nameEn.trim());
        final aIdx = aKey != null ? (indexMap[aKey] ?? 9999) : 9999;
        final bIdx = bKey != null ? (indexMap[bKey] ?? 9999) : 9999;
        return aIdx.compareTo(bIdx);
      });
      orderedItems = settingsCopy;
    } else {
      orderedItems = settingsCopy;
    }

    for (final item in orderedItems) {
      final rawKey = item.nameEn.trim();
      if (rawKey.isEmpty) continue;

      final canonicalKey = _chartCanonicalKey(rawKey);
      if (canonicalKey == null || addedCanonicalKeys.contains(canonicalKey)) {
        continue;
      }
      if (!_isChartEnabled(canonicalKey)) continue;

      final title = analyticsChartTitle(
        context,
        canonicalKey,
        fallback: item.name.trim().isNotEmpty
            ? item.name
            : (_fallbackChartTitles[canonicalKey] ?? canonicalKey),
      );

      Widget? chartWidget;
      switch (canonicalKey) {
        case 'conversion':
          chartWidget = ConversionChart(
              key: ValueKey('conversion_$_chartsVersion'), title: title);
          break;
        case 'lead_sources':
          chartWidget = SourcesChart(
              key: ValueKey('sources_$_chartsVersion'), title: title);
          break;
        case 'manager_deals':
          chartWidget = ManagersChart(
              key: ValueKey('managers_$_chartsVersion'), title: title);
          break;
        case 'speed_chart':
          chartWidget =
              SpeedGauge(key: ValueKey('speed_$_chartsVersion'), title: title);
          break;
        case 'achieving_goals':
          chartWidget =
              GoalsChart(key: ValueKey('goals_$_chartsVersion'), title: title);
          break;
        case 'achieving_tasks':
          chartWidget =
              KpiChart(key: ValueKey('kpi_$_chartsVersion'), title: title);
          break;
        case 'online_store_orders':
          chartWidget = OrdersChart(
              key: ValueKey('orders_$_chartsVersion'), title: title);
          break;
        case 'top_selling_products':
          chartWidget = ProductsChart(
              key: ValueKey('products_$_chartsVersion'), title: title);
          break;
        case 'worst_selling_products':
          // Тот же дизайн, что у топа продаж. Другой endpoint и порядок API.
          chartWidget = ProductsChart(
            key: ValueKey('worst_products_$_chartsVersion'),
            title: title,
            fetchData: () => ApiService().getWorstSellingProductsChartV2(),
            sortBySoldDescending: false,
            treatZeroSoldAsEmpty: false,
            footerProductLabelKey: 'analytics_unsold_product',
            footerProductFallback: 'Непродаваемый товар',
          );
          break;
        case 'telephony_and_events':
          chartWidget = TelephonyEventsChart(
            key: ValueKey('telephony_$_chartsVersion'),
            title: title,
          );
          break;
        case 'replies_to_messages':
          chartWidget = RepliesMessagesChart(
            key: ValueKey('replies_$_chartsVersion'),
            title: title,
          );
          break;
        case 'task_statistics_by_project':
          chartWidget = TaskStatsByProjectChart(
            key: ValueKey('task_stats_$_chartsVersion'),
            title: title,
          );
          break;
        case 'targeted_advertising':
          chartWidget = TargetedAdsChart(
            key: ValueKey('targeted_ads_$_chartsVersion'),
            title: title,
          );
          break;
        case 'connected_accounts':
          chartWidget = ConnectedAccountsChart(
            key: ValueKey('connected_$_chartsVersion'),
            title: title,
          );
          break;
        case 'advertising_effectiveness':
          chartWidget = AdvertisingRoiChart(
              key: ValueKey('roi_$_chartsVersion'), title: title);
          break;
        case 'conversion_by_statuses':
          chartWidget = LeadConversionStatusesChart(
            key: ValueKey('lead_statuses_$_chartsVersion'),
            title: title,
          );
          break;
        case 'calls_by_hour':
          chartWidget = TelephonyByHourChart(
            key: ValueKey('telephony_hour_$_chartsVersion'),
            title: title,
          );
          break;
        case 'refusal_reasons':
          chartWidget = RefusalReasonsChart(
            key: ValueKey('refusal_reasons_$_chartsVersion'),
            title: title,
          );
          break;
      }

      if (chartWidget == null) continue;
      addedCanonicalKeys.add(canonicalKey);
      widgets.add(
        _KeepAliveChart(
          revealIndex: widgets.length,
          revealController: _revealController,
          child: chartWidget,
        ),
      );
    }
    _revealController.updateChartCount(widgets.length);
    if (widgets.isEmpty && _hasResolvedChartSettings) {
      _notifyFirstContentReady();
    }

    if (widgets.isNotEmpty) return widgets;

    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          analyticsText(
            context,
            'analytics_no_enabled_charts',
            fallback: 'No charts enabled',
          ),
          style: TextStyle(
            color: context.appColors.textSecondary,
            fontSize: 14,
            fontFamily: 'Gilroy',
          ),
        ),
      ),
    ];
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: AnalyticsFilterSheet(
          selectedPeriodKey: _selectedPeriodKey ?? _defaultPeriodKey,
          selectedManagers: _selectedManagerIds,
          selectedFunnels: _selectedFunnelIds,
          selectedSources: _selectedSourceIds,
          onApply: _applyAnalyticsFilters,
        ),
      ),
    );
  }

  void _showChartSettingsSheet() {
    final entries = _buildChartSettingsEntries();
    final tempVisibility = <String, bool>{
      for (final entry in entries) entry.key: _isChartEnabled(entry.key),
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            final safeBottom = MediaQuery.of(context).padding.bottom;
            final maxHeight = MediaQuery.of(context).size.height * 0.7;
            final allSelected = entries.isNotEmpty &&
                entries.every((entry) => tempVisibility[entry.key] ?? false);
            final selectAllLabel = analyticsText(
              context,
              allSelected
                  ? 'analytics_disable_all_charts'
                  : 'analytics_enable_all_charts',
              fallback: allSelected ? 'Disable all' : 'Enable all',
            );

            final colors = context.appColors;

            return Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Container(
                constraints: BoxConstraints(maxHeight: maxHeight),
                decoration: BoxDecoration(
                  color: colors.surfacePrimary.withValues(alpha: 0.94),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                  border: Border(
                    top: BorderSide(
                      color: colors.borderSubtle.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(16, 14, 16, 12 + safeBottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.appColors.borderSubtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      analyticsText(
                        context,
                        'analytics_crm_settings',
                        fallback: 'CRM settings',
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.textPrimary,
                        fontFamily: 'Gilroy',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      analyticsText(
                        context,
                        'analytics_chart_visibility_hint',
                        fallback: 'Enable or disable chart visibility',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.appColors.textSecondary,
                        fontFamily: 'Gilroy',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (entries.isNotEmpty) ...[
                      Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              setSheetState(() {
                                for (final entry in entries) {
                                  tempVisibility[entry.key] = !allSelected;
                                }
                              });
                            },
                            child: Ink(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 12),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: colors.borderSubtle,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Transform.scale(
                                    scale: 1.05,
                                    child: Switch(
                                      value: allSelected,
                                      onChanged: (value) {
                                        setSheetState(() {
                                          for (final entry in entries) {
                                            tempVisibility[entry.key] = value;
                                          }
                                        });
                                      },
                                      thumbColor:
                                          WidgetStateProperty.resolveWith(
                                        (states) {
                                          if (states.contains(
                                              WidgetState.selected)) {
                                            return Colors.white;
                                          }
                                          return colors.iconPrimary;
                                        },
                                      ),
                                      activeTrackColor:
                                          context.appColors.buttonPrimaryBg,
                                      inactiveTrackColor:
                                          context.appColors.surfacePrimary,
                                      trackOutlineColor:
                                          WidgetStateProperty.resolveWith(
                                        (states) {
                                          if (states.contains(
                                              WidgetState.selected)) {
                                            return context
                                                .appColors.buttonPrimaryBg;
                                          }
                                          return context.appColors.borderSubtle;
                                        },
                                      ),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      selectAllLabel,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: context.appColors.textPrimary,
                                        fontFamily: 'Gilroy',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: context.appColors.borderSubtle,
                            ),
                          ),
                        ],
                      ),
                    ],
                    Expanded(
                      child: entries.isEmpty
                          ? Center(
                              child: Text(
                                analyticsText(
                                  context,
                                  'analytics_no_available_charts',
                                  fallback: 'No charts available',
                                ),
                                style: TextStyle(
                                  color: context.appColors.textSecondary,
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                ),
                              ),
                            )
                          : ReorderableListView.builder(
                              clipBehavior: Clip.hardEdge,
                              itemCount: entries.length,
                              onReorderItem: (oldIndex, newIndex) {
                                setSheetState(() {
                                  final item = entries.removeAt(oldIndex);
                                  entries.insert(newIndex, item);
                                });
                              },
                              proxyDecorator: (child, index, animation) {
                                return Material(
                                  elevation: 6,
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  child: child,
                                );
                              },
                              itemBuilder: (context, index) {
                                final entry = entries[index];
                                final enabled =
                                    tempVisibility[entry.key] ?? false;
                                return Padding(
                                  key: ValueKey(entry.key),
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () {
                                      setSheetState(() {
                                        tempVisibility[entry.key] = !enabled;
                                      });
                                    },
                                    child: Ink(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceElevated,
                                        borderRadius:
                                            BorderRadius.circular(14),
                                        border: Border.all(
                                          color: colors.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Transform.scale(
                                            scale: 1.05,
                                            child: Switch(
                                              value: enabled,
                                              onChanged: (value) {
                                                setSheetState(() {
                                                  tempVisibility[
                                                      entry.key] = value;
                                                });
                                              },
                                              thumbColor:
                                                  WidgetStateProperty
                                                      .resolveWith(
                                                (states) {
                                                  if (states.contains(
                                                      WidgetState
                                                          .selected)) {
                                                    return Colors.white;
                                                  }
                                                  return colors.iconPrimary;
                                                },
                                              ),
                                              activeTrackColor: context
                                                  .appColors
                                                  .buttonPrimaryBg,
                                              inactiveTrackColor: context
                                                  .appColors.surfacePrimary,
                                              trackOutlineColor:
                                                  WidgetStateProperty
                                                      .resolveWith(
                                                (states) {
                                                  if (states.contains(
                                                      WidgetState
                                                          .selected)) {
                                                    return context.appColors
                                                        .buttonPrimaryBg;
                                                  }
                                                  return context.appColors
                                                      .borderSubtle;
                                                },
                                              ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              entry.title,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: context
                                                    .appColors.textPrimary,
                                                fontFamily: 'Gilroy',
                                              ),
                                            ),
                                          ),
                                          // Drag handle
                                          Padding(
                                            padding: const EdgeInsets.only(left: 8),
                                            child: Icon(
                                              Icons.drag_handle_rounded,
                                              color: context.appColors.textSecondary
                                                  .withValues(alpha: 0.6),
                                              size: 22,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    Divider(
                      height: 1,
                      color: context.appColors.borderSubtle,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          final saveMap = <String, bool>{
                            for (final entry in entries)
                              entry.key: tempVisibility[entry.key] ?? false,
                          };
                          final newOrder =
                              entries.map((e) => e.key).toList();
                          await Future.wait([
                            _saveChartVisibilityPrefs(saveMap),
                            _saveLocalChartOrder(newOrder),
                          ]);
                          if (!mounted) return;
                          setState(() {
                            _chartVisibility = saveMap;
                            _localChartOrder = newOrder;
                            _chartsVersion++;
                          });
                          if (Navigator.of(sheetContext).canPop()) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.appColors.buttonPrimaryBg,
                          foregroundColor: context.appColors.buttonPrimaryFg,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          analyticsText(context, 'save', fallback: 'Save'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Gilroy',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _applyAnalyticsFilters(
    String? periodKey,
    List<String> managerIds,
    List<String> funnelIds,
    List<String> sourceIds,
  ) async {
    final appliedPeriodKey = (periodKey != null && periodKey.isNotEmpty)
        ? periodKey
        : _defaultPeriodKey;
    final hasSpecificPeriod = appliedPeriodKey != _allPeriodKey;

    setState(() {
      _selectedPeriodKey = appliedPeriodKey;
      _selectedManagerIds = managerIds;
      _selectedFunnelIds = funnelIds;
      _selectedSourceIds = sourceIds;
    });

    final apiService = ApiService();
    final organizationId = await apiService.getSelectedOrganization() ?? '1';
    final selectedSalesFunnelId = funnelIds.isNotEmpty
        ? funnelIds.first
        : await apiService.getSelectedSalesFunnel();

    final payload = <String, dynamic>{
      'organization_id': organizationId,
      if (selectedSalesFunnelId != null && selectedSalesFunnelId.isNotEmpty)
        'sales_funnel_id': selectedSalesFunnelId,
      if (hasSpecificPeriod) 'period': appliedPeriodKey,
      if (managerIds.isNotEmpty) 'managers': managerIds,
      if (funnelIds.isNotEmpty) 'salesFunnels': funnelIds,
      if (sourceIds.isNotEmpty) 'sources': sourceIds,
    };

    if (kDebugMode) {
      debugPrint('🔵 AnalyticsScreen: Applying filters with payload: $payload');
    }

    ApiService.setAnalyticsFilters(payload);

    if (kDebugMode) {
      debugPrint(
          '🟢 AnalyticsScreen: Filters set globally, refreshing charts...');
    }

    await _refreshData(reloadCharts: true);
  }

  Widget _buildAnalyticsBody(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    final isTablet = screenWidth > 600;
    final isSmallPhone = screenWidth < 360;

    final horizontalPadding = isTablet ? 24.0 : (isSmallPhone ? 12.0 : 16.0);
    final gridCrossAxisCount = isTablet ? 4 : 2;
    final cardSpacing = isTablet ? 20.0 : (isSmallPhone ? 12.0 : 16.0);
    final chartSpacing = isTablet ? 20.0 : (isSmallPhone ? 12.0 : 16.0);

    return FestiveRefreshIndicator(
      color: context.appColors.buttonPrimaryBg,
      backgroundColor: context.appColors.surfacePrimary,
      onRefresh: () => _refreshData(reloadCharts: true),
      child: Builder(
        builder: (context) {
          final chartWidgets = _buildChartWidgets();
          final viewportHeight = MediaQuery.of(context).size.height;

          final showStatsSection = widget.showStatistics;
          // Порядок: планы (если есть) → KPI → графики.
          // Между KPI и графиками минимальный отступ — двигаем только графики вверх.
          const salesPlanSlot = 1;
          final statsSlot = showStatsSection ? 1 : 0;

          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: paddingAboveNav(
              context,
              base: EdgeInsets.fromLTRB(
                horizontalPadding,
                widget.showStatistics ? 0 : horizontalPadding,
                horizontalPadding,
                0,
              ),
            ),
            cacheExtent: viewportHeight * 1.2,
            itemCount: salesPlanSlot + statsSlot + chartWidgets.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const SalesPlanDashboardWidget();
              }
              final contentIndex = index - salesPlanSlot;
              if (showStatsSection && contentIndex == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cardWidth = (constraints.maxWidth -
                                (cardSpacing * (gridCrossAxisCount - 1))) /
                            gridCrossAxisCount;
                        final cardHeight = cardWidth * 0.85;

                        return GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          crossAxisCount: gridCrossAxisCount,
                          mainAxisSpacing: cardSpacing,
                          crossAxisSpacing: cardSpacing,
                          childAspectRatio: cardWidth / cardHeight,
                          children: _hasLoadedStatsOnce
                              ? [
                                  AnalyticsStatCard(
                                    title: localizations
                                            ?.translate('stat_total_leads') ??
                                        'Total leads',
                                    value: _totalLeads,
                                    change:
                                        '${_leadsChange.toStringAsFixed(2)}%',
                                    isPositive: _leadsChange >= 0,
                                    icon: Icons.people_outline,
                                    iconColor: const Color(0xff6366F1),
                                  ),
                                  AnalyticsStatCard(
                                    title: localizations
                                            ?.translate('stat_closed_deals') ??
                                        'Closed deals',
                                    value: _closedDeals,
                                    change:
                                        '${_dealsChange.toStringAsFixed(2)}%',
                                    isPositive: _dealsChange >= 0,
                                    icon: Icons.handshake_outlined,
                                    iconColor: const Color(0xff10B981),
                                  ),
                                  AnalyticsStatCard(
                                    title: localizations
                                            ?.translate('stat_total_revenue') ??
                                        'Total revenue',
                                    value: _totalRevenue,
                                    change:
                                        '${_revenueChange.toStringAsFixed(2)}%',
                                    isPositive: _revenueChange >= 0,
                                    icon: Icons.attach_money,
                                    iconColor: const Color(0xffF59E0B),
                                  ),
                                  AnalyticsStatCard(
                                    title: localizations
                                            ?.translate('stat_conversion') ??
                                        'Conversion',
                                    value: _conversionRate,
                                    change:
                                        '${_conversionChange.toStringAsFixed(2)}%',
                                    isPositive: _conversionChange >= 0,
                                    icon: Icons.trending_up,
                                    iconColor: const Color(0xffEC4899),
                                  ),
                                ]
                              : [
                                  _buildStatsSkeletonCard(),
                                  _buildStatsSkeletonCard(),
                                  _buildStatsSkeletonCard(),
                                  _buildStatsSkeletonCard(),
                                ],
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              }

              final chartIndex = contentIndex - statsSlot;
              final isLast = chartIndex == chartWidgets.length - 1;
              return Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : chartSpacing),
                child: chartWidgets[chartIndex],
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showAppBar) {
      return _buildAnalyticsBody(context);
    }

    final localizations = AppLocalizations.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    // Adaptive values based on screen width
    final isTablet = screenWidth > 600;
    final isSmallPhone = screenWidth < 360;

    final horizontalPadding = isTablet ? 24.0 : (isSmallPhone ? 12.0 : 16.0);
    return Scaffold(
      backgroundColor: context.appColors.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: context.appColors.surfacePrimary,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          localizations?.translate('appbar_analytics') ?? 'Analytics',
          style: TextStyle(
            fontSize: isSmallPhone ? 18 : 20,
            fontWeight: FontWeight.w700,
            color: context.appColors.textPrimary,
            fontFamily: 'Gilroy',
          ),
        ),
        actions: [
          Container(
            margin: EdgeInsets.only(
              right: horizontalPadding,
              top: 8,
              bottom: 8,
            ),
            child: ElevatedButton.icon(
              onPressed: _showFilterSheet,
              icon: const Icon(Icons.filter_list, size: 18),
              label: Text(
                localizations?.translate('filters') ?? 'Filters',
                style: TextStyle(
                  fontSize: isSmallPhone ? 12 : 14,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Gilroy',
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appColors.buttonPrimaryBg,
                foregroundColor: context.appColors.buttonPrimaryFg,
                elevation: 0,
                padding: EdgeInsets.symmetric(
                  horizontal: isSmallPhone ? 12 : 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: context.appColors.borderSubtle,
            height: 1,
          ),
        ),
      ),
      body: _buildAnalyticsBody(context),
    );
  }
}

class _ChartRevealController extends ChangeNotifier {
  static const int defaultBatchSize = 2;

  _ChartRevealController({this.batchSize = defaultBatchSize});

  final int batchSize;
  final Set<int> _readyIndexes = {};
  int _chartCount = 0;
  bool batchRevealed = false;

  int get _effectiveBatchSize {
    if (_chartCount <= 0) return batchSize;
    return batchSize < _chartCount ? batchSize : _chartCount;
  }

  void updateChartCount(int count) {
    if (_chartCount == count) return;
    _chartCount = count;
    _tryReveal();
  }

  void markReady(int index) {
    if (!_readyIndexes.add(index)) return;
    _tryReveal();
  }

  void reset() {
    _readyIndexes.clear();
    batchRevealed = false;
    notifyListeners();
  }

  bool shouldShow(int index) {
    if (batchRevealed) return true;
    if (index >= _effectiveBatchSize) return true;
    return _readyIndexes.contains(index);
  }

  void _tryReveal() {
    if (batchRevealed) return;
    if (_readyIndexes.isEmpty) return;
    batchRevealed = true;
    notifyListeners();
  }
}

class _KeepAliveChart extends StatefulWidget {
  final Widget child;
  final int? revealIndex;
  final _ChartRevealController? revealController;

  const _KeepAliveChart({
    super.key,
    required this.child,
    this.revealIndex,
    this.revealController,
  });

  @override
  State<_KeepAliveChart> createState() => _KeepAliveChartState();
}

class _KeepAliveChartState extends State<_KeepAliveChart>
    with AutomaticKeepAliveClientMixin<_KeepAliveChart> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = widget.revealController;
    final index = widget.revealIndex;
    if (controller == null || index == null) {
      return widget.child;
    }

    return NotificationListener<ChartReadyNotification>(
      onNotification: (_) {
        controller.markReady(index);
        return true;
      },
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final showContent = controller.shouldShow(index);
          return Stack(
            children: [
              widget.child,
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: showContent,
                  child: AnimatedOpacity(
                    opacity: showContent ? 0 : 1,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                    child: const AnalyticsFullCardSkeleton(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChartVisibilitySettingEntry {
  final String key;
  final String title;

  const _ChartVisibilitySettingEntry({
    required this.key,
    required this.title,
  });
}
