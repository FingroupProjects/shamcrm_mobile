import 'dart:async';
import 'dart:ui';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/page_2/goods/goods_details/goods_details_screen.dart';
import 'package:crm_task_manager/page_2/order/order_details/order_details_screen.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details_screen.dart';
import 'package:crm_task_manager/screens/global_search/global_search_service.dart';
import 'package:crm_task_manager/screens/global_search/liquid_glass.dart';
import 'package:crm_task_manager/screens/global_search/phone_lead_flow.dart';
import 'package:crm_task_manager/screens/global_search/search_commands.dart';
import 'package:crm_task_manager/screens/global_search/search_text.dart';
import 'package:crm_task_manager/screens/global_search/search_usage.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/task/task_details/task_details_screen.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Глобальный поиск в духе Spotlight: размытый фон, одно поле над
/// клавиатурой и единый список результатов прямо над ним.
/// Команда возвращается через `Navigator.pop` — её выполняет HomeScreen.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  static Route<ShakeAction> route() {
    return PageRouteBuilder<ShakeAction>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => const GlobalSearchScreen(),
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return AnimatedBuilder(
          animation: curved,
          builder: (context, page) {
            final t = curved.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 30 * t, sigmaY: 30 * t),
                  child: ColoredBox(
                    color: context.appColors.backgroundPrimary
                        .withValues(alpha: 0.4 * t),
                  ),
                ),
                Opacity(opacity: t, child: page),
              ],
            );
          },
          child: child,
        );
      },
    );
  }

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _Result {
  const _Result({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  static const _debounce = Duration(milliseconds: 300);
  static const _maxCommands = 5;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final GlobalSearchService _service = GlobalSearchService(ApiService());

  Timer? _debounceTimer;
  int _generation = 0;
  List<String> _permissions = const [];
  SearchUsage? _usage;

  String _query = '';
  List<CommandMatch> _commands = const [];
  final Map<SearchEntityType, List<SearchHit>> _hits = {};
  final Set<SearchEntityType> _loading = {};

  @override
  void initState() {
    super.initState();
    SearchUsage.load().then((usage) {
      if (mounted) _usage = usage;
    });
    ApiService().getPermissions().then((permissions) {
      if (!mounted) return;
      setState(() => _permissions = permissions);
      if (_query.isNotEmpty) _onChanged(_controller.text);
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<SearchEntityType> get _searchableTypes => [
        if (_permissions.contains('lead.read')) SearchEntityType.lead,
        if (_permissions.contains('deal.read')) SearchEntityType.deal,
        if (_permissions.contains('task.read')) SearchEntityType.task,
        if (_permissions.contains('order.read')) SearchEntityType.order,
        if (_permissions.contains('product.read')) SearchEntityType.product,
      ];

  String _t(String key) => AppLocalizations.of(context)!.translate(key);

  void _onChanged(String value) {
    _debounceTimer?.cancel();
    final query = value.trim();
    final generation = ++_generation;
    setState(() {
      _query = query;
      // Команды считаются локально — показываем сразу, без задержки.
      _commands = query.isEmpty
          ? const []
          : SearchCommands.match(
              query,
              _permissions,
              _t,
              boost: (action) => _usage?.boostFor(action.id) ?? 0,
            )
              .take(_maxCommands)
              .toList();
      _hits.clear();
      _loading
        ..clear()
        ..addAll(query.length >= 2 ? _searchableTypes : const []);
    });
    if (query.length < 2) return;
    _debounceTimer = Timer(_debounce, () {
      for (final type in _searchableTypes) {
        _service.search(type, query).then((hits) {
          if (!mounted || generation != _generation) return;
          setState(() {
            _hits[type] = hits;
            _loading.remove(type);
          });
        });
      }
    });
  }

  void _close() => Navigator.pop(context);

  void _runCommand(ShakeAction action) {
    HapticFeedback.selectionClick();
    _usage?.record(action.id);
    Navigator.pop(context, action);
  }

  void _openHit(SearchHit hit) {
    HapticFeedback.selectionClick();
    _focusNode.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _detailsFor(hit)),
    );
  }

  Widget _detailsFor(SearchHit hit) {
    final id = hit.id.toString();
    switch (hit.type) {
      case SearchEntityType.lead:
        return LeadDetailsScreen(
          leadId: id,
          leadName: hit.title,
          leadStatus: hit.status,
          statusId: hit.statusId,
        );
      case SearchEntityType.deal:
        return DealDetailsScreen(
          dealId: id,
          dealName: hit.title,
          sum: hit.sum ?? '',
          dealStatus: hit.status,
          statusId: hit.statusId,
        );
      case SearchEntityType.task:
        return TaskDetailsScreen(
          taskId: id,
          taskName: hit.title,
          taskStatus: hit.status,
          statusId: hit.statusId,
          taskNumber: hit.number,
          customFields: const [],
        );
      case SearchEntityType.order:
        final order = hit.order!;
        return OrderDetailsScreen(
          orderId: order.id,
          order: order,
          categoryName: '',
          organizationId: order.organizationId,
        );
      case SearchEntityType.product:
        return GoodsDetailsScreen(id: hit.id);
    }
  }

  List<_Result> _results() {
    final colors = context.appColors;
    return [
      for (final match in _commands)
        _Result(
          icon: match.action.icon,
          accent: colors.buttonPrimaryBg,
          title: _commandTitle(match.action),
          subtitle: _t(match.action.category!.titleKey),
          onTap: () => _runCommand(match.action),
        ),
      for (final type in SearchEntityType.values)
        for (final hit in _hits[type] ?? const <SearchHit>[])
          _Result(
            icon: _iconFor(type),
            accent: _accentFor(type),
            title: hit.title,
            subtitle: [_t(_typeKeyFor(type)), if (hit.subtitle != null) hit.subtitle!]
                .join(' · '),
            onTap: () => _openHit(hit),
          ),
      // Только после поиска лидов: сначала видно, нет ли уже такого номера.
      if (_canCreateLeadByPhone)
        _Result(
          icon: Icons.person_add_alt_1_rounded,
          accent: colors.buttonPrimaryBg,
          title: _t('global_search_create_lead_phone')
              .replaceAll('{phone}', _query),
          subtitle: _t('appbar_leads'),
          onTap: _createLeadWithPhone,
        ),
    ];
  }

  bool get _canCreateLeadByPhone =>
      _permissions.contains('lead.create') &&
      (SearchText.phoneDigits(_query)?.length ?? 0) >= 7 &&
      !_loading.contains(SearchEntityType.lead);

  Future<void> _createLeadWithPhone() async {
    HapticFeedback.selectionClick();
    _focusNode.unfocus();
    await PhoneLeadFlow.start(context, _service, _query);
  }

  void _submit(String _) {
    final results = _results();
    if (results.isNotEmpty) results.first.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final results = _query.isEmpty ? const <_Result>[] : _results();
    final nothingFound =
        _query.length >= 2 && results.isEmpty && _loading.isEmpty;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 300) _close();
        },
        child: SafeArea(
          bottom: !keyboardOpen,
          child: Column(
            children: [
              Expanded(
                child: results.isNotEmpty
                    ? _ResultsList(results: results, query: _query)
                    : nothingFound
                        ? _NothingFound(text: _t('global_search_empty_title'))
                        : const SizedBox.expand(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: GestureDetector(
                  onTap: _focusNode.requestFocus,
                  child: _SearchField(
                  controller: _controller,
                  focusNode: _focusNode,
                  hint: _t('global_search_title'),
                  loading: _loading.isNotEmpty,
                  onChanged: _onChanged,
                  onSubmitted: _submit,
                  onClear: () {
                    _controller.clear();
                    _onChanged('');
                  },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _commandTitle(ShakeAction action) {
    final title = _t(action.titleKey);
    if (action.titleKey != 'shake_action_open_section') return title;
    return '$title «${_t(action.category!.titleKey)}»';
  }

  static String _typeKeyFor(SearchEntityType type) => switch (type) {
        SearchEntityType.lead => 'global_search_type_lead',
        SearchEntityType.deal => 'global_search_type_deal',
        SearchEntityType.task => 'global_search_type_task',
        SearchEntityType.order => 'global_search_type_order',
        SearchEntityType.product => 'global_search_type_product',
      };

  static IconData _iconFor(SearchEntityType type) => switch (type) {
        SearchEntityType.lead => Icons.person_rounded,
        SearchEntityType.deal => Icons.handshake_rounded,
        SearchEntityType.task => Icons.check_rounded,
        SearchEntityType.order => Icons.shopping_bag_rounded,
        SearchEntityType.product => Icons.inventory_2_rounded,
      };

  Color _accentFor(SearchEntityType type) => switch (type) {
        SearchEntityType.lead => context.appColors.info,
        SearchEntityType.deal => context.appColors.success,
        SearchEntityType.task => context.appColors.buttonPrimaryBg,
        SearchEntityType.order => context.appColors.warning,
        SearchEntityType.product => context.appColors.textSecondary,
      };
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.loading,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final bool loading;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hasText = controller.text.isNotEmpty;

    return LiquidGlass(
      radius: 24,
      tint: 1.6,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(Icons.search_rounded, size: 21, color: colors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                style: context.appTextStyles.bodyLg.copyWith(
                  color: colors.textPrimary,
                ),
                cursorColor: colors.buttonPrimaryBg,
                // Рамки темы приложения тут не нужны: поле — сама капсула.
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  hintText: hint,
                  hintStyle: context.appTextStyles.bodyLg.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: CupertinoActivityIndicator(radius: 8),
              ),
            if (hasText)
              GestureDetector(
                onTap: onClear,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.cancel,
                    size: 18,
                    color: colors.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
              )
            else
              const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}

class _ResultsList extends StatelessWidget {
  const _ResultsList({required this.results, required this.query});

  final List<_Result> results;
  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // reverse: лучший результат ближе всего к полю и к большому пальцу.
    return ListView(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      children: [
        for (var i = 0; i < results.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 0.5,
              indent: 64,
              endIndent: 12,
              color: colors.textSecondary.withValues(alpha: 0.15),
            ),
          _ResultRow(result: results[i], query: query),
        ],
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.result, required this.query});

  final _Result result;
  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final titleStyle = context.appTextStyles.bodyLg.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w500,
    );

    return InkWell(
      onTap: result.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(result.accent, Colors.white, 0.18)!,
                    result.accent,
                  ],
                ),
              ),
              child: Icon(result.icon, size: 22, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlighted(result.title, query, titleStyle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    result.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.bodySm.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static TextSpan _highlighted(String text, String query, TextStyle style) {
    final needle = query.trim().toLowerCase();
    final index = needle.isEmpty ? -1 : text.toLowerCase().indexOf(needle);
    if (index < 0) return TextSpan(text: text, style: style);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, index)),
        TextSpan(
          text: text.substring(index, index + needle.length),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: text.substring(index + needle.length)),
      ],
    );
  }
}

class _NothingFound extends StatelessWidget {
  const _NothingFound({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          text,
          style: context.appTextStyles.bodyMd.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
