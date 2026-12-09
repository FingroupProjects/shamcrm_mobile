import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'dart:async';

import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/core/theme/theme_extensions.dart';
import 'package:crm_task_manager/custom_widget/app_bar_shell.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/filter/common/multi_reason_for_refusal_list.dart';
import 'package:crm_task_manager/custom_widget/filter/lead/multi_manager_list.dart';
import 'package:crm_task_manager/custom_widget/filter/lead/multi_source_list.dart';
import 'package:crm_task_manager/models/lead/manager_model.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';
import 'package:crm_task_manager/page_2/order/order_details/order_details_screen.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/models/lead/reason_for_refusal_model.dart';
import 'package:crm_task_manager/models/lead/source_list_model.dart';
import 'package:crm_task_manager/widgets/filter_count_badge.dart';
import 'package:crm_task_manager/screens/analytics/models/refusal_reasons_model.dart';
import 'package:crm_task_manager/screens/analytics/utils/analytics_localization.dart';
import 'package:crm_task_manager/screens/analytics/utils/responsive_helper.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class RefusalReasonsDetailsScreen extends StatefulWidget {
  const RefusalReasonsDetailsScreen({
    super.key,
    required this.title,
    required this.type,
  });

  final String title;
  final RefusalEntityType type;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required RefusalEntityType type,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RefusalReasonsDetailsScreen(
          title: title,
          type: type,
        ),
      ),
    );
  }

  @override
  State<RefusalReasonsDetailsScreen> createState() =>
      _RefusalReasonsDetailsScreenState();
}

enum _RefusalPeriod { currentYear, lastYear, month, week, today }

class _RefusalTableFilter {
  DateTime? refusalFrom;
  DateTime? refusalTo;
  DateTime? createdFrom;
  DateTime? createdTo;
  List<int> sourceIds = [];
  List<int> managerIds = [];
  int? stageId;
  List<int> reasonIds = [];
  bool withoutReason = false;

  bool get hasExtra {
    return createdFrom != null ||
        createdTo != null ||
        sourceIds.isNotEmpty ||
        managerIds.isNotEmpty ||
        stageId != null ||
        reasonIds.isNotEmpty ||
        withoutReason ||
        refusalFrom != null ||
        refusalTo != null;
  }

  _RefusalTableFilter copy() {
    return _RefusalTableFilter()
      ..refusalFrom = refusalFrom
      ..refusalTo = refusalTo
      ..createdFrom = createdFrom
      ..createdTo = createdTo
      ..sourceIds = List<int>.from(sourceIds)
      ..managerIds = List<int>.from(managerIds)
      ..stageId = stageId
      ..reasonIds = List<int>.from(reasonIds)
      ..withoutReason = withoutReason;
  }
}

class _NamedOption {
  const _NamedOption({required this.id, required this.label});

  final int id;
  final String label;

  @override
  bool operator ==(Object other) => other is _NamedOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class _RefusalReasonsDetailsScreenState
    extends State<RefusalReasonsDetailsScreen> {
  static const _pageSize = 20;

  /// Ширина колонки «Причина отказа».
  static const double _reasonWidth = 140;

  /// Ширины остальных колонок.
  static const _columns = <double>[
    170, // Лиды / Название
    148, // Этап до отказа
    156, // Менеджер
    124, // Источник
    176, // Комментарий
    112, // Дата создания
    112, // Дата отказа
    112, // Дней до отказа
  ];

  static const double _headerHeight = 44;
  static const double _rowHeight = 60;

  static const List<Color> _reasonPalette = [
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

  static final DateFormat _apiDate = DateFormat('yyyy-MM-dd HH:mm:ss');
  static final DateFormat _displayDate = DateFormat('dd.MM.yyyy HH:mm');

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _isSearching = false;
  final ScrollController _verticalController = ScrollController();
  final ScrollController _headerController = ScrollController();
  final ScrollController _bodyController = ScrollController();
  Timer? _searchDebounce;
  bool _syncingScroll = false;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _requestGeneration = 0;
  String? _error;
  String _search = '';
  List<RefusalDetailItem> _items = [];
  RefusalDetailsPagination? _pagination;

  late RefusalEntityType _type;
  _RefusalPeriod? _period;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  _RefusalTableFilter _filter = _RefusalTableFilter();
  String _sortBy = 'refusal_at';
  String _sortDir = 'desc';

  @override
  void initState() {
    super.initState();
    _type = widget.type;
    _applyDashboardPeriod();
    _verticalController.addListener(_onScroll);
    _headerController
        .addListener(() => _syncScroll(_headerController, _bodyController));
    _bodyController
        .addListener(() => _syncScroll(_bodyController, _headerController));
    _loadData(reset: true);
  }

  void _applyDashboardPeriod() {
    final now = DateTime.now();
    final current = ApiService().currentRefusalDateRange(now: now);
    for (final period in _RefusalPeriod.values) {
      if (period == _RefusalPeriod.month) continue;
      final range = _rangeFor(period, now: now);
      if (_sameDay(range.from, current.from) &&
          _sameDay(range.to, current.to)) {
        _period = period;
        return;
      }
    }
    if (current.from != null && current.to != null) {
      _filter.refusalFrom = current.from;
      _filter.refusalTo = current.to;
    } else {
      _period = _RefusalPeriod.currentYear;
    }
  }

  bool _sameDay(DateTime? left, DateTime? right) {
    if (left == null || right == null) return left == right;
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  RefusalDateRange _rangeFor(_RefusalPeriod period, {DateTime? now}) {
    final current = now ?? DateTime.now();
    switch (period) {
      case _RefusalPeriod.currentYear:
        return RefusalDashboardQuery.rangeForPeriod('current_year',
            now: current);
      case _RefusalPeriod.lastYear:
        return RefusalDashboardQuery.rangeForPeriod('last_year', now: current);
      case _RefusalPeriod.week:
        return RefusalDashboardQuery.rangeForPeriod('week', now: current);
      case _RefusalPeriod.today:
        final today = DateTime(current.year, current.month, current.day);
        return RefusalDateRange(from: today, to: today);
      case _RefusalPeriod.month:
        final start = DateTime(_month.year, _month.month);
        final end = DateTime(_month.year, _month.month + 1, 0);
        final today = DateTime(current.year, current.month, current.day);
        return RefusalDateRange(
          from: start,
          to: end.isAfter(today) &&
                  _month.year == today.year &&
                  _month.month == today.month
              ? today
              : end,
        );
    }
  }

  ({DateTime? from, DateTime? to}) get _refusalRange {
    if (_filter.refusalFrom != null || _filter.refusalTo != null) {
      return (from: _filter.refusalFrom, to: _filter.refusalTo);
    }
    if (_period == null) return (from: null, to: null);
    final range = _rangeFor(_period!);
    return (from: range.from, to: range.to);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _verticalController
      ..removeListener(_onScroll)
      ..dispose();
    _headerController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _syncScroll(ScrollController from, ScrollController to) {
    if (_syncingScroll || !from.hasClients || !to.hasClients) return;
    if ((from.offset - to.offset).abs() < 0.5) return;
    _syncingScroll = true;
    to.jumpTo(from.offset.clamp(0, to.position.maxScrollExtent));
    _syncingScroll = false;
  }

  void _onScroll() {
    if (!_verticalController.hasClients || _isLoading || _isLoadingMore) return;
    final position = _verticalController.position;
    if (position.pixels < position.maxScrollExtent - 280) return;
    final pagination = _pagination;
    if (pagination == null || !pagination.hasMore) return;
    _loadData(reset: false);
  }

  Future<void> _loadData({required bool reset}) async {
    if (!reset && _isLoadingMore) return;
    final requestGeneration = reset ? ++_requestGeneration : _requestGeneration;
    final nextPage = reset ? 1 : (_pagination?.currentPage ?? 0) + 1;
    final refusal = _refusalRange;
    setState(() {
      if (reset) {
        _isLoading = true;
        _error = null;
      } else {
        _isLoadingMore = true;
      }
    });

    try {
      final response = await ApiService().getDashboardRefusalDetails(
        type: _type.apiValue,
        page: nextPage,
        perPage: _pageSize,
        search: _search,
        refusalFrom: refusal.from,
        refusalTo: refusal.to,
        createdFrom: _filter.createdFrom,
        createdTo: _filter.createdTo,
        sourceIds: _filter.sourceIds.map((id) => '$id').toList(),
        managerIds: _filter.managerIds.map((id) => '$id').toList(),
        stageId: _filter.stageId?.toString(),
        reasonIds: _filter.reasonIds.map((id) => '$id').toList(),
        withoutReason: _filter.withoutReason,
        sortBy: _sortBy,
        sortDir: _sortDir,
      );
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() {
        _items = reset ? response.items : [..._items, ...response.items];
        _pagination = response.pagination;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      final next = value.trim();
      if (next == _search) return;
      _search = next;
      _loadData(reset: true);
    });
  }

  void _toggleSort(String column) {
    setState(() {
      if (_sortBy == column) {
        _sortDir = _sortDir == 'desc' ? 'asc' : 'desc';
      } else {
        _sortBy = column;
        _sortDir = 'desc';
      }
    });
    _loadData(reset: true);
  }

  int get _activeFilterCount {
    var count = 0;
    if (_period != null && _period != _RefusalPeriod.currentYear) count++;
    if (_filter.refusalFrom != null || _filter.refusalTo != null) count++;
    if (_filter.createdFrom != null || _filter.createdTo != null) count++;
    if (_filter.sourceIds.isNotEmpty) count++;
    if (_filter.managerIds.isNotEmpty) count++;
    if (_filter.stageId != null) count++;
    if (_filter.reasonIds.isNotEmpty) count++;
    if (_filter.withoutReason) count++;
    return count;
  }

  Future<void> _openFilters() async {
    final applied = await Navigator.of(context).push<_RefusalFilterResult>(
      MaterialPageRoute(
        builder: (context) => _RefusalFilterScreen(
          type: _type,
          initial: _filter.copy(),
          period: _period,
          month: _month,
        ),
      ),
    );
    if (applied == null || !mounted) return;
    setState(() {
      _filter = applied.filter;
      _period = applied.period;
      _month = applied.month;
    });
    await _loadData(reset: true);
  }

  String _formatDate(String raw) {
    if (raw.trim().isEmpty) return '—';
    final parsed = _apiDate.tryParse(raw) ?? DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return _displayDate.format(parsed);
  }

  String _textOrDash(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? '—' : trimmed;
  }

  String get _reasonHeader => analyticsText(context, 'analytics_refusal_reason',
      fallback: 'Причина отказа');

  /// Заголовки прокручиваемых колонок и ключ сортировки (null — без сортировки).
  List<({String title, String? sortKey})> _headers() {
    return [
      (
        title: _nameLabel,
        sortKey: null,
      ),
      (
        title: analyticsText(context, 'analytics_refusal_stage',
            fallback: 'Этап до отказа'),
        sortKey: null,
      ),
      (
        title: analyticsText(context, 'manager', fallback: 'Менеджер'),
        sortKey: null
      ),
      (
        title: analyticsText(context, 'source', fallback: 'Источник'),
        sortKey: null
      ),
      (
        title: analyticsText(context, 'analytics_refusal_comment',
            fallback: 'Комментарий'),
        sortKey: null,
      ),
      (
        title: analyticsText(context, 'analytics_created_date',
            fallback: 'Дата создания'),
        sortKey: 'created_at',
      ),
      (
        title: analyticsText(context, 'analytics_refusal_date',
            fallback: 'Дата отказа'),
        sortKey: 'refusal_at',
      ),
      (
        title: analyticsText(context, 'analytics_days_until_refusal',
            fallback: 'Дней до отказа'),
        sortKey: 'days_for_refusal',
      ),
    ];
  }

  /// Для лидов колонка называется «Лиды», для сделок и заказов — «Название».
  String get _nameLabel => _type == RefusalEntityType.lead
      ? analyticsText(context, 'leads', fallback: 'Лиды')
      : analyticsText(context, 'analytics_refusal_name', fallback: 'Название');

  RefusalEntityType _typeOf(RefusalDetailItem item) {
    for (final type in RefusalEntityType.values) {
      if (type.apiValue == item.type.trim()) return type;
    }
    return _type;
  }

  /// Открывает карточку лида, сделки или заказа.
  Future<void> _openCard(RefusalDetailItem item) async {
    if (item.id <= 0) return;
    final Widget screen;
    switch (_typeOf(item)) {
      case RefusalEntityType.lead:
        screen = LeadDetailsScreen(
          leadId: '${item.id}',
          leadName: item.displayName,
          leadStatus: item.stage,
          statusId: 1,
        );
      case RefusalEntityType.deal:
        screen = DealDetailsScreen(
          dealId: '${item.id}',
          dealName: item.displayName,
          sum: item.sum?.toString() ?? '',
          dealStatus: item.stage,
          statusId: 1,
        );
      case RefusalEntityType.order:
        screen = OrderDetailsScreen(
          orderId: item.id,
          order: Order(
            id: item.id,
            phone: '',
            orderNumber: '',
            delivery: false,
            lead: OrderLead(
                id: 0, name: item.clientName, phone: '', channels: []),
            orderStatus: OrderStatusName(id: 0, name: item.stage),
            goods: [],
          ),
          categoryName: '',
        );
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  String _daysText(int? days) {
    if (days == null) return '—';
    return analyticsText(
      context,
      'analytics_days_to_refusal',
      fallback: '{days} дн.',
    ).replaceAll('{days}', '$days');
  }

  Color _reasonColor(RefusalDetailItem item) {
    final key = item.reasonId ?? item.reason.trim().hashCode;
    return _reasonPalette[key.abs() % _reasonPalette.length];
  }

  /// Зелёный — быстро отказались, жёлтый — средне, красный — долго тянули.
  Color _daysColor(AppThemeColors colors, int days) {
    if (days <= 3) return colors.success;
    if (days <= 14) return colors.warning;
    return colors.error;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts[0].characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  ({String date, String time})? _splitDate(String raw) {
    if (raw.trim().isEmpty) return null;
    final parsed = _apiDate.tryParse(raw) ?? DateTime.tryParse(raw);
    if (parsed == null) return (date: raw, time: '');
    return (
      date: DateFormat('dd.MM.yyyy').format(parsed),
      time: DateFormat('HH:mm').format(parsed),
    );
  }

  Widget _buildTable(AppThemeColors colors, ResponsiveHelper responsive) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(color: colors.buttonPrimaryBg),
      );
    }
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 40, color: colors.iconSecondary),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _loadData(reset: true),
              child:
                  Text(analyticsText(context, 'retry', fallback: 'Повторить')),
            ),
          ],
        ),
      );
    }

    final headers = _headers();
    final horizontal = responsive.horizontalPadding;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfacePrimary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.borderSubtle),
                boxShadow: [
                  BoxShadow(
                    color: colors.shadowColor.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Column(
                  children: [
                    _buildHeaderRow(colors, headers),
                    Expanded(
                      child: _items.isEmpty
                          ? _buildEmpty(colors)
                          : FestiveRefreshIndicator(
                              color: colors.buttonPrimaryBg,
                              onRefresh: () => _loadData(reset: true),
                              child: SingleChildScrollView(
                                controller: _verticalController,
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: _buildBody(colors),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(AppThemeColors colors) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.inbox_rounded, color: colors.iconSecondary),
          ),
          const SizedBox(height: 10),
          Text(
            analyticsText(context, 'no_data', fallback: 'Нет данных'),
            style: TextStyle(
              color: colors.textSecondary,
              fontFamily: 'Golos',
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderRow(
    AppThemeColors colors,
    List<({String title, String? sortKey})> headers,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: SingleChildScrollView(
        controller: _headerController,
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          children: [
            _headerCell(
              colors,
              title: _reasonHeader,
              width: _reasonWidth,
              sortKey: null,
            ),
            for (var i = 0; i < headers.length; i++)
              _headerCell(
                colors,
                title: headers[i].title,
                width: _columns[i],
                sortKey: headers[i].sortKey,
              ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(
    AppThemeColors colors, {
    required String title,
    required double width,
    required String? sortKey,
  }) {
    final active = sortKey != null && sortKey == _sortBy;
    return InkWell(
      onTap: sortKey == null ? null : () => _toggleSort(sortKey),
      child: Container(
        width: width,
        height: _headerHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: active ? colors.buttonPrimaryBg : colors.textSecondary,
                ),
              ),
            ),
            if (sortKey != null) ...[
              const SizedBox(width: 4),
              Icon(
                !active
                    ? Icons.unfold_more_rounded
                    : _sortDir == 'desc'
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                size: 16,
                color: active ? colors.buttonPrimaryBg : colors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _rowColor(AppThemeColors colors, int index) => index.isOdd
      ? Color.alphaBlend(
          colors.surfaceElevated.withValues(alpha: 0.45),
          colors.surfacePrimary,
        )
      : colors.surfacePrimary;

  Widget _buildBody(AppThemeColors colors) {
    final tableWidth = _columns.fold<double>(_reasonWidth, (sum, w) => sum + w);
    return Column(
      children: [
        SingleChildScrollView(
          controller: _bodyController,
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                for (var i = 0; i < _items.length; i++)
                  _rowShell(
                    colors,
                    index: i,
                    child: Row(
                      children: [
                        _reasonCell(colors, _items[i]),
                        ..._scrollCells(colors, _items[i]),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_isLoadingMore)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.buttonPrimaryBg,
              ),
            ),
          ),
      ],
    );
  }

  Widget _rowShell(
    AppThemeColors colors, {
    required int index,
    required Widget child,
  }) {
    final isLast = index == _items.length - 1;
    return Material(
      color: _rowColor(colors, index),
      child: InkWell(
        onTap: () => _showItemDetails(_items[index]),
        child: Container(
          height: _rowHeight,
          decoration: BoxDecoration(
            border: isLast
                ? null
                : Border(
                    bottom: BorderSide(
                      color: colors.borderSubtle.withValues(alpha: 0.6),
                      width: 0.6,
                    ),
                  ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _reasonCell(AppThemeColors colors, RefusalDetailItem item) {
    final hasReason = item.reason.trim().isNotEmpty;
    final dotColor = hasReason ? _reasonColor(item) : colors.textMuted;
    return SizedBox(
      width: _reasonWidth,
      child: Row(
        children: [
          Container(width: 3, height: _rowHeight, color: dotColor),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                hasReason
                    ? item.reason.trim()
                    : analyticsText(context, 'analytics_without_reason',
                        fallback: 'Без причины'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 12.5,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  fontStyle: hasReason ? FontStyle.normal : FontStyle.italic,
                  color: hasReason ? colors.textPrimary : colors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell({required double width, required Widget child}) {
    return Container(
      width: width,
      height: _rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }

  Widget _dash(AppThemeColors colors) => Text(
        '—',
        style: TextStyle(color: colors.textMuted, fontFamily: 'Golos'),
      );

  List<Widget> _scrollCells(AppThemeColors colors, RefusalDetailItem item) {
    final name = item.name.trim();
    final client = item.clientName.trim();
    final title = item.displayName;
    final subtitle =
        name.isNotEmpty && client.isNotEmpty && client != name ? client : '';

    return [
      // Лиды / Название — нажатие открывает карточку
      _cell(
        width: _columns[0],
        child: title.isEmpty
            ? _dash(colors)
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openCard(item),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: subtitle.isEmpty ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Golos',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.buttonPrimaryBg,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
      ),
      // Этап
      _cell(
        width: _columns[1],
        child: item.stage.trim().isEmpty
            ? _dash(colors)
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.buttonPrimaryBg.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colors.buttonPrimaryBg.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  item.stage.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Golos',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
      ),
      // Менеджер
      _cell(
        width: _columns[2],
        child: item.manager.trim().isEmpty
            ? _dash(colors)
            : Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor:
                        colors.buttonPrimaryBg.withValues(alpha: 0.14),
                    child: Text(
                      _initials(item.manager),
                      style: TextStyle(
                        fontFamily: 'Golos',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: colors.buttonPrimaryBg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.manager.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Golos',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
      ),
      // Источник
      _cell(
        width: _columns[3],
        child: item.source.trim().isEmpty
            ? _dash(colors)
            : Text(
                item.source.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 12,
                  color: colors.textPrimary,
                ),
              ),
      ),
      // Комментарий
      _cell(
        width: _columns[4],
        child: item.comment.trim().isEmpty
            ? _dash(colors)
            : Row(
                children: [
                  Icon(Icons.chat_bubble_outline_rounded,
                      size: 13, color: colors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.comment.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Golos',
                        fontSize: 12,
                        height: 1.25,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
      ),
      _cell(width: _columns[5], child: _dateCell(colors, item.createdAt)),
      _cell(width: _columns[6], child: _dateCell(colors, item.refusalAt)),
      _cell(width: _columns[7], child: _daysBadge(colors, item.daysForRefusal)),
    ];
  }

  Widget _dateCell(AppThemeColors colors, String raw) {
    final parts = _splitDate(raw);
    if (parts == null) return _dash(colors);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          parts.date,
          style: TextStyle(
            fontFamily: 'Golos',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        if (parts.time.isNotEmpty)
          Text(
            parts.time,
            style: TextStyle(
              fontFamily: 'Golos',
              fontSize: 11,
              color: colors.textMuted,
            ),
          ),
      ],
    );
  }

  Widget _daysBadge(AppThemeColors colors, int? days) {
    if (days == null) return _dash(colors);
    final color = _daysColor(colors, days);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            _daysText(days),
            style: TextStyle(
              fontFamily: 'Golos',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  void _showItemDetails(RefusalDetailItem item) {
    final colors = context.appColors;
    final hasReason = item.reason.trim().isNotEmpty;
    final accent = hasReason ? _reasonColor(item) : colors.textMuted;
    final canOpen = item.id > 0;
    final rows = <(IconData, String, String, bool)>[
      (
        Icons.person_outline_rounded,
        _nameLabel,
        _textOrDash(item.displayName),
        canOpen && item.displayName.isNotEmpty,
      ),
      if (item.name.trim().isNotEmpty &&
          item.clientName.trim().isNotEmpty &&
          item.clientName.trim() != item.name.trim())
        (
          Icons.badge_outlined,
          analyticsText(context, 'client', fallback: 'Клиент'),
          item.clientName.trim(),
          canOpen,
        ),
      (
        Icons.flag_outlined,
        analyticsText(context, 'analytics_refusal_stage',
            fallback: 'Этап до отказа'),
        _textOrDash(item.stage),
        false,
      ),
      (
        Icons.support_agent_rounded,
        analyticsText(context, 'manager', fallback: 'Менеджер'),
        _textOrDash(item.manager),
        false,
      ),
      (
        Icons.campaign_outlined,
        analyticsText(context, 'source', fallback: 'Источник'),
        _textOrDash(item.source),
        false,
      ),
      (
        Icons.event_outlined,
        analyticsText(context, 'analytics_created_date',
            fallback: 'Дата создания'),
        _formatDate(item.createdAt),
        false,
      ),
      (
        Icons.event_busy_outlined,
        analyticsText(context, 'analytics_refusal_date',
            fallback: 'Дата отказа'),
        _formatDate(item.refusalAt),
        false,
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfacePrimary,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.borderSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.block_rounded, color: accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _reasonHeader,
                                style: TextStyle(
                                  fontFamily: 'Golos',
                                  fontSize: 11,
                                  color: colors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hasReason
                                    ? item.reason.trim()
                                    : analyticsText(
                                        context,
                                        'analytics_without_reason',
                                        fallback: 'Без причины',
                                      ),
                                style: TextStyle(
                                  fontFamily: 'Golos',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (item.daysForRefusal != null) ...[
                          const SizedBox(width: 8),
                          _daysBadge(colors, item.daysForRefusal),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < rows.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                border: i == rows.length - 1
                                    ? null
                                    : Border(
                                        bottom: BorderSide(
                                          color: colors.borderSubtle
                                              .withValues(alpha: 0.6),
                                          width: 0.6,
                                        ),
                                      ),
                              ),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: !rows[i].$4
                                    ? null
                                    : () {
                                        Navigator.of(sheetContext).pop();
                                        _openCard(item);
                                      },
                                child: Row(
                                  children: [
                                    Icon(rows[i].$1,
                                        size: 18, color: colors.iconSecondary),
                                    const SizedBox(width: 10),
                                    Text(
                                      rows[i].$2,
                                      style: TextStyle(
                                        fontFamily: 'Golos',
                                        fontSize: 13,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        rows[i].$3,
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontFamily: 'Golos',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: rows[i].$4
                                              ? colors.buttonPrimaryBg
                                              : colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (rows[i].$4) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: colors.buttonPrimaryBg,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (item.comment.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        analyticsText(context, 'analytics_refusal_comment',
                            fallback: 'Комментарий'),
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border(
                            left: BorderSide(color: accent, width: 3),
                          ),
                        ),
                        child: Text(
                          item.comment.trim(),
                          style: TextStyle(
                            fontFamily: 'Golos',
                            fontSize: 14,
                            height: 1.4,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final responsive = ResponsiveHelper(context);

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        forceMaterialTransparency: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        automaticallyImplyLeading: false,
        title: _buildAppBar(colors, responsive),
      ),
      body: Column(
        children: [
          _buildTypeSwitch(colors),
          Expanded(child: _buildTable(colors, responsive)),
        ],
      ),
    );
  }

  void _toggleSearch() {
    setState(() => _isSearching = !_isSearching);
    if (_isSearching) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) FocusScope.of(context).requestFocus(_searchFocus);
      });
      return;
    }
    FocusScope.of(context).unfocus();
    final hadQuery = _search.isNotEmpty || _searchController.text.isNotEmpty;
    _searchController.clear();
    _searchDebounce?.cancel();
    if (hadQuery) {
      _search = '';
      _loadData(reset: true);
    }
  }

  /// Шапка в стиле разделов (Лиды и т. д.): назад — заголовок/поиск — действия.
  Widget _buildAppBar(AppThemeColors colors, ResponsiveHelper responsive) {
    return AppBarShell(
      leading: AppBarShell.capsule(
        context,
        width: AppBarShell.orbSize,
        padding: EdgeInsets.zero,
        child: IconButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: colors.iconPrimary,
          ),
        ),
      ),
      center: AppBarShell.capsule(
        context,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: _isSearching
            ? Align(
                alignment: Alignment.centerLeft,
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  cursorColor: colors.buttonPrimaryBg,
                  style: context.appTextStyles.bodyLg.copyWith(
                    color: colors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: analyticsText(
                      context,
                      'analytics_refusal_search_hint',
                      fallback: 'Название или комментарий',
                    ),
                    hintStyle: context.appTextStyles.bodyMd.copyWith(
                      color: colors.fieldHint,
                    ),
                    isDense: true,
                    filled: false,
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              )
            : Row(
                children: [
                  Flexible(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appTextStyles.titleLg.copyWith(
                        color: colors.textPrimary,
                        fontSize: responsive.isSmallPhone ? 16 : null,
                      ),
                    ),
                  ),
                ],
              ),
      ),
      trailing: AppBarShell.capsule(
        context,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: analyticsText(context, 'search', fallback: 'Поиск'),
              visualDensity: VisualDensity.compact,
              onPressed: _toggleSearch,
              icon: _isSearching
                  ? Icon(Icons.close, color: colors.iconPrimary)
                  : Image.asset(
                      'assets/icons/AppBar/search.png',
                      width: 24,
                      height: 24,
                      color: colors.iconPrimary,
                    ),
            ),
            IconButton(
              tooltip: analyticsText(context, 'filter', fallback: 'Фильтр'),
              visualDensity: VisualDensity.compact,
              onPressed: _openFilters,
              icon: FilterCountBadge(
                count: _activeFilterCount,
                color: colors.buttonPrimaryBg,
                child: Image.asset(
                  'assets/icons/AppBar/filter.png',
                  width: 24,
                  height: 24,
                  color: _activeFilterCount > 0
                      ? colors.buttonPrimaryBg
                      : colors.iconPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSwitch(AppThemeColors colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Container(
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
                  onTap: () {
                    if (_type == type) return;
                    setState(() {
                      _type = type;
                      _filter.stageId = null;
                      _filter.reasonIds = [];
                    });
                    _loadData(reset: true);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: type == _type
                          ? colors.buttonPrimaryBg
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      switch (type) {
                        RefusalEntityType.lead =>
                          analyticsText(context, 'leads', fallback: 'Лиды'),
                        RefusalEntityType.deal =>
                          analyticsText(context, 'deals', fallback: 'Сделки'),
                        RefusalEntityType.order => analyticsText(
                            context,
                            'appbar_orders',
                            fallback: 'Заказы',
                          ),
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Golos',
                        color: type == _type
                            ? colors.buttonPrimaryFg
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RefusalFilterResult {
  const _RefusalFilterResult({
    required this.filter,
    required this.period,
    required this.month,
  });

  final _RefusalTableFilter filter;
  final _RefusalPeriod? period;
  final DateTime month;
}

class _RefusalFilterScreen extends StatefulWidget {
  const _RefusalFilterScreen({
    required this.type,
    required this.initial,
    required this.period,
    required this.month,
  });

  final RefusalEntityType type;
  final _RefusalTableFilter initial;
  final _RefusalPeriod? period;
  final DateTime month;

  @override
  State<_RefusalFilterScreen> createState() => _RefusalFilterScreenState();
}

class _RefusalFilterScreenState extends State<_RefusalFilterScreen> {
  late final _RefusalTableFilter _draft;
  late _RefusalPeriod? _period;
  late DateTime _month;
  List<_NamedOption> _stages = [];
  bool _stagesLoading = true;
  int _fieldVersion = 0;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _period = widget.period;
    _month = widget.month;
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    try {
      final stages = await _loadStages(ApiService());
      if (!mounted) return;
      setState(() {
        _stages = stages;
        _stagesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _stagesLoading = false);
    }
  }

  Future<List<_NamedOption>> _loadStages(ApiService api) async {
    switch (widget.type) {
      case RefusalEntityType.lead:
        final statuses = await api.getLeadStatuses();
        return statuses
            .map((item) => _NamedOption(id: item.id, label: item.title))
            .toList();
      case RefusalEntityType.deal:
        final statuses = await api.getDealStatuses();
        return statuses
            .map((item) => _NamedOption(id: item.id, label: item.title))
            .toList();
      case RefusalEntityType.order:
        final statuses = await api.getOrderStatuses();
        return statuses
            .map((item) => _NamedOption(id: item.id, label: item.name))
            .toList();
    }
  }

  Future<void> _pickRange({required bool refusal}) async {
    final initialStart = refusal ? _draft.refusalFrom : _draft.createdFrom;
    final initialEnd = refusal ? _draft.refusalTo : _draft.createdTo;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      initialDateRange: initialStart != null && initialEnd != null
          ? DateTimeRange(start: initialStart, end: initialEnd)
          : null,
      builder: _datePickerTheme,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (refusal) {
        _draft.refusalFrom = picked.start;
        _draft.refusalTo = picked.end;
        _period = null;
      } else {
        _draft.createdFrom = picked.start;
        _draft.createdTo = picked.end;
      }
    });
  }

  String _dateLabel(DateTime? from, DateTime? to) {
    if (from == null || to == null) {
      return analyticsText(
        context,
        'select_date_range',
        fallback: 'Выберите диапазон дат',
      );
    }
    String part(DateTime date) =>
        '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    return '${part(from)} - ${part(to)}';
  }

  void _reset() {
    final now = DateTime.now();
    setState(() {
      _fieldVersion++;
      _period = _RefusalPeriod.currentYear;
      _month = DateTime(now.year, now.month);
      _draft
        ..refusalFrom = null
        ..refusalTo = null
        ..createdFrom = null
        ..createdTo = null
        ..sourceIds = []
        ..managerIds = []
        ..stageId = null
        ..reasonIds = []
        ..withoutReason = false;
    });
  }

  void _apply() {
    Navigator.pop(
      context,
      _RefusalFilterResult(
        filter: _draft,
        period: _period,
        month: _month,
      ),
    );
  }

  void _selectPeriod(_RefusalPeriod period) {
    setState(() {
      _period = period;
      _draft.refusalFrom = null;
      _draft.refusalTo = null;
    });
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: _datePickerTheme,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _month = DateTime(picked.year, picked.month);
      _period = _RefusalPeriod.month;
      _draft.refusalFrom = null;
      _draft.refusalTo = null;
    });
  }

  String _periodLabel(_RefusalPeriod period) {
    switch (period) {
      case _RefusalPeriod.currentYear:
        return analyticsText(
          context,
          'period_current_year',
          fallback: 'Текущий год',
        );
      case _RefusalPeriod.lastYear:
        return analyticsText(
          context,
          'period_last_year',
          fallback: 'Прошлый год',
        );
      case _RefusalPeriod.week:
        return analyticsText(context, 'week', fallback: 'Неделя');
      case _RefusalPeriod.today:
        return analyticsText(context, 'today', fallback: 'Сегодня');
      case _RefusalPeriod.month:
        return '${analyticsMonthFull(context, _month.month)} ${_month.year}';
    }
  }

  _RefusalPeriod? _periodForLabel(String label) {
    for (final period in _RefusalPeriod.values) {
      if (_periodLabel(period) == label) return period;
    }
    return null;
  }

  ButtonStyle _actionButtonStyle() {
    return TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      backgroundColor:
          context.appColors.buttonSecondaryBg.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide(color: context.appColors.buttonPrimaryBg, width: 0.5),
    );
  }

  Widget _datePickerTheme(BuildContext context, Widget? child) {
    final colors = context.appColors;
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: colors.surfacePrimary,
        canvasColor: colors.surfacePrimary,
        colorScheme: ColorScheme.dark(
          primary: colors.buttonPrimaryBg,
          onPrimary: colors.buttonPrimaryFg,
          surface: colors.surfacePrimary,
          onSurface: colors.textPrimary,
          secondary: colors.buttonSecondaryBg.withValues(alpha: 0.16),
          onSecondary: colors.textPrimary,
        ),
        dialogTheme: DialogThemeData(backgroundColor: colors.surfacePrimary),
        appBarTheme: AppBarTheme(
          backgroundColor: colors.surfacePrimary,
          foregroundColor: colors.textPrimary,
          surfaceTintColor: colors.surfacePrimary,
          elevation: 0,
        ),
        dividerColor: colors.borderSubtle,
        textTheme: ThemeData.dark().textTheme.apply(
              bodyColor: colors.textPrimary,
              displayColor: colors.textPrimary,
            ),
        datePickerTheme: DatePickerThemeData(
          backgroundColor: colors.surfacePrimary,
          surfaceTintColor: colors.surfacePrimary,
          headerBackgroundColor: colors.surfacePrimary,
          headerForegroundColor: colors.textPrimary,
          weekdayStyle: TextStyle(
            color: colors.textPrimary,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w500,
          ),
          dayStyle: TextStyle(
            color: colors.textPrimary,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w500,
          ),
          yearStyle: TextStyle(
            color: colors.textPrimary,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w500,
          ),
          rangePickerHeaderForegroundColor: colors.textPrimary,
          rangePickerBackgroundColor: colors.surfacePrimary,
          rangeSelectionBackgroundColor:
              colors.buttonPrimaryBg.withValues(alpha: 0.18),
          rangeSelectionOverlayColor: WidgetStatePropertyAll(
            colors.buttonPrimaryBg.withValues(alpha: 0.10),
          ),
          todayForegroundColor: WidgetStatePropertyAll(colors.buttonPrimaryBg),
          todayBackgroundColor: WidgetStatePropertyAll(
            colors.buttonPrimaryBg.withValues(alpha: 0.12),
          ),
          dayForegroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colors.buttonPrimaryFg;
            }
            return colors.textPrimary;
          }),
          dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colors.buttonPrimaryBg;
            }
            return null;
          }),
          cancelButtonStyle: TextButton.styleFrom(
            foregroundColor: colors.textSecondary,
          ),
          confirmButtonStyle: TextButton.styleFrom(
            foregroundColor: colors.buttonPrimaryBg,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: colors.buttonPrimaryBg,
          ),
        ),
      ),
      child: ColoredBox(
        color: colors.surfacePrimary,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final periods = [
      _RefusalPeriod.currentYear,
      _RefusalPeriod.lastYear,
      _RefusalPeriod.month,
      _RefusalPeriod.week,
      _RefusalPeriod.today,
    ];
    final periodLabels = periods.map(_periodLabel).toList();
    final selectedPeriod = _period == null ? null : _periodLabel(_period!);
    _NamedOption? selectedStage;
    for (final stage in _stages) {
      if (stage.id == _draft.stageId) {
        selectedStage = stage;
        break;
      }
    }
    return Scaffold(
      backgroundColor: colors.backgroundSecondary,
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: colors.surfacePrimary,
        forceMaterialTransparency: true,
        elevation: 1,
        title: Text(
          analyticsText(context, 'filter', fallback: 'Фильтр'),
          style: context.appTextStyles.titleLg.copyWith(
            color: colors.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _reset,
            style: _actionButtonStyle(),
            child: Text(
              analyticsText(context, 'reset', fallback: 'Сбросить'),
              style: context.appTextStyles.labelLg.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.buttonPrimaryBg,
              ),
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: _apply,
            style: _actionButtonStyle(),
            child: Text(
              analyticsText(context, 'apply', fallback: 'Применить'),
              style: context.appTextStyles.labelLg.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.buttonPrimaryBg,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          _card(
            child: _dateField(
              analyticsText(
                context,
                'analytics_refusal_date',
                fallback: 'Дата отказа',
              ),
              _dateLabel(_draft.refusalFrom, _draft.refusalTo),
              () => _pickRange(refusal: true),
            ),
          ),
          _card(
            child: _dateField(
              analyticsText(
                context,
                'analytics_created_date',
                fallback: 'Дата создания',
              ),
              _dateLabel(_draft.createdFrom, _draft.createdTo),
              () => _pickRange(refusal: false),
            ),
          ),
          _card(
            child: _dropdownField(
              key: ValueKey('period-$selectedPeriod-$_month'),
              label: analyticsText(
                context,
                'analytics_period',
                fallback: 'Период',
              ),
              hint: analyticsText(
                context,
                'analytics_period',
                fallback: 'Период',
              ),
              items: periodLabels,
              selected: selectedPeriod,
              onChanged: (label) {
                if (label == null) return;
                final period = _periodForLabel(label);
                if (period == null) return;
                if (period == _RefusalPeriod.month) {
                  _pickMonth();
                  return;
                }
                _selectPeriod(period);
              },
            ),
          ),
          _card(
            child: ManagerMultiSelectWidget(
              key: ValueKey('managers-$_fieldVersion'),
              selectedManagers: _draft.managerIds.map((id) => '$id').toList(),
              onSelectManagers: (List<ManagerData> managers) {
                setState(() {
                  _draft.managerIds = managers.map((item) => item.id).toList();
                });
              },
            ),
          ),
          _card(
            child: SourcesMultiSelectWidget(
              key: ValueKey('sources-$_fieldVersion'),
              selectedSources: _draft.sourceIds.map((id) => '$id').toList(),
              onSelectSources: (List<SourceData> sources) {
                setState(() {
                  _draft.sourceIds = sources.map((item) => item.id).toList();
                });
              },
            ),
          ),
          _card(
            child: _stagesLoading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _dropdownField(
                    key: ValueKey('stage-${_draft.stageId}'),
                    label: analyticsText(
                      context,
                      'analytics_refusal_stage',
                      fallback: 'Этап до отказа',
                    ),
                    hint: analyticsText(
                      context,
                      'select_value',
                      fallback: 'Выберите значение',
                    ),
                    items: _stages,
                    selected: selectedStage,
                    itemLabel: (item) => item.label,
                    onChanged: (item) {
                      setState(() => _draft.stageId = item?.id);
                    },
                  ),
          ),
          _card(
            child: Opacity(
              opacity: _draft.withoutReason ? 0.3 : 1,
              child: IgnorePointer(
                ignoring: _draft.withoutReason,
                child: ReasonForRefusalMultiSelectWidget(
                  key: ValueKey(
                    'reasons-$_fieldVersion-${widget.type.apiValue}',
                  ),
                  type: widget.type.apiValue,
                  selectedReasonIds: _draft.reasonIds,
                  onSelectReasons: (List<ReasonForRefusalData> reasons) {
                    setState(() {
                      _draft.reasonIds =
                          reasons.map((item) => item.id).toList();
                      if (reasons.isNotEmpty) _draft.withoutReason = false;
                    });
                  },
                ),
              ),
            ),
          ),
          _card(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: Text(
                analyticsText(
                  context,
                  'analytics_only_without_reason',
                  fallback: 'Только без причины отказа',
                ),
                style: context.appTextStyles.bodyLg.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              value: _draft.withoutReason,
              onChanged: (value) {
                setState(() {
                  _draft.withoutReason = value;
                  if (value) {
                    _draft.reasonIds = [];
                    _fieldVersion++;
                  }
                });
              },
              activeThumbColor: colors.buttonPrimaryFg,
              inactiveTrackColor: colors.textMuted.withValues(alpha: 0.5),
              activeTrackColor: colors.buttonPrimaryBg,
              inactiveThumbColor: colors.buttonPrimaryFg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: context.appColors.surfacePrimary,
        shadowColor: context.appColors.shadowColor,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(8),
          child: child,
        ),
      ),
    );
  }

  Widget _dateField(String title, String value, VoidCallback onTap) {
    final textStyle = context.appTextStyles.bodyLg.copyWith(
      fontWeight: FontWeight.w400,
      color: context.appColors.textPrimary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textStyle),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.appColors.fieldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: context.appTextStyles.bodyMd.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                ),
                Icon(
                  Icons.calendar_today,
                  color: context.appColors.iconSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdownField<T>({
    Key? key,
    required String label,
    required String hint,
    required List<T> items,
    required T? selected,
    required ValueChanged<T?> onChanged,
    String Function(T item)? itemLabel,
  }) {
    final textStyle = context.appTextStyles.bodyLg.copyWith(
      fontWeight: FontWeight.w500,
      color: context.appColors.textPrimary,
    );
    final hintStyle = textStyle.copyWith(
      fontSize: 14,
      color: context.appColors.textSecondary,
    );
    String textOf(T item) => itemLabel?.call(item) ?? item.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textStyle.copyWith(fontWeight: FontWeight.w400),
        ),
        const SizedBox(height: 8),
        CustomDropdown<T>.search(
          key: key,
          items: items,
          initialItem: selected,
          hintText: hint,
          searchHintText: analyticsText(context, 'search', fallback: 'Поиск'),
          noResultFoundText: analyticsText(
            context,
            'nothing_found',
            fallback: 'Ничего не найдено',
          ),
          overlayHeight: 400,
          decoration: AppFieldStyle.dropdownDecoration(context),
          listItemBuilder: (context, item, isSelected, onItemSelect) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                textOf(item),
                style: textStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          },
          headerBuilder: (context, item, enabled) {
            return Text(
              textOf(item),
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },
          hintBuilder: (context, hintValue, enabled) {
            return Text(hint, style: hintStyle);
          },
          onChanged: onChanged,
        ),
      ],
    );
  }
}
