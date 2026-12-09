import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'dart:async';
import 'dart:convert';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/manager_list/manager_bloc.dart';
import 'package:crm_task_manager/bloc/sales_funnel/sales_funnel_bloc.dart';
import 'package:crm_task_manager/bloc/sales_funnel/sales_funnel_event.dart';
import 'package:crm_task_manager/bloc/sales_funnel/sales_funnel_state.dart';
import 'package:crm_task_manager/utils/list_place_memory.dart';
import 'package:crm_task_manager/utils/nav_list_padding.dart';
import 'package:crm_task_manager/utils/recent_search_store.dart';
import 'package:crm_task_manager/utils/section_scroll_bus.dart';
import 'package:crm_task_manager/utils/section_tab_memory.dart';
import 'package:crm_task_manager/widgets/list_filter_chips.dart';
import 'package:crm_task_manager/custom_widget/animation.dart';
import 'package:crm_task_manager/custom_widget/custom_app_bar.dart';
import 'package:crm_task_manager/core/theme/background/app_background_overlay.dart';
import 'package:crm_task_manager/core/theme/background/app_background_preset.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/lead/city_model.dart';
import 'package:crm_task_manager/models/deal/deal_model.dart';
import 'package:crm_task_manager/models/deal/deal_name_list.dart';
import 'package:crm_task_manager/models/lead/lead_multi_model.dart';
import 'package:crm_task_manager/models/lead/manager_model.dart';
import 'package:crm_task_manager/models/lead/region_model.dart';
import 'package:crm_task_manager/models/sales_funnel/sales_funnel_model.dart';
import 'package:crm_task_manager/models/lead/source_list_model.dart';
import 'package:crm_task_manager/models/user/user_data_response.dart';
import 'package:crm_task_manager/screens/deal/deal_cache.dart';
import 'package:crm_task_manager/screens/deal/deal_status_delete.dart';
import 'package:crm_task_manager/screens/deal/deal_status_edit.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_card.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_add_screen.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_column.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_status_add.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';
import 'package:crm_task_manager/widgets/hold_to_read_text.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/profile/profile_screen.dart';
import 'package:crm_task_manager/services/app_logout_service.dart';
import 'package:crm_task_manager/utils/TutorialStyleWidget.dart';
import 'package:crm_task_manager/services/user_realtime_socket.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:crm_task_manager/bloc/deal/deal_bloc.dart';
import 'package:crm_task_manager/bloc/deal/deal_event.dart';
import 'package:crm_task_manager/bloc/deal/deal_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class DealScreen extends StatefulWidget {
  final int? initialStatusId;

  DealScreen({this.initialStatusId});

  @override
  _DealScreenState createState() => _DealScreenState();
}

class _DealScreenState extends State<DealScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  late ScrollController _tabScrollController;
  late ScrollController _listScrollController;
  List<Map<String, dynamic>> _tabTitles = [];
  int _currentTabIndex = 0;
  int? _rememberedStatusId;
  int? _memoryFunnelId;
  bool _appliedTabMemory = false;
  List<GlobalKey> _tabKeys = [];
  bool _isSearching = false;
  bool _isManager = false;

  final TextEditingController _searchController = TextEditingController();
  List<String> _recentSearches = [];
  Timer? _recentSearchTimer;
  bool _dealPlaceRestored = false;
  bool _canCreateDealStatus = false;
  bool _canUpdateDealStatus = false;
  bool _canDeleteDealStatus = false;
  final ApiService _apiService = ApiService();
  bool navigateToEnd = false;
  bool navigateAfterDelete = false;
  int? _deletedIndex;
  List<int>? _selectedManagerIds;
  int? _selectedManagerId;
  late final DealBloc _dealBloc;

  bool _showCustomTabBar = true;
  bool _isFilterLoading = false;
  bool _shouldShowLoader = false;
  bool _skipNextTabListener =
      false; // КРИТИЧНО: Флаг для пропуска TabListener при фильтрации
  int? _skipNextTabListenerIndex;
  String _lastSearchQuery = "";
  int _dealColumnsVersion = 0;
  int? _pendingStatusNavigationId;

  List<ManagerData> _selectedManagers = [];
  List<RegionData> _selectedRegions = [];
  RegionData? _selectedState;
  List<CityData> _selectedCities = [];
  List<UserData> _selectedExecutors = [];
  List<SourceData> _selectedSources = [];
  List<LeadData> _selectedLeads = [];
  List<int> _selectedLeadStatusIds = [];
  List<int> _selectedReasonForRefusalIds = [];
  int? _selectedStatuses;
  DateTime? _fromDate;
  DateTime? _toDate;
  int? _daysWithoutActivity;
  bool? _hasTasks = false;
  bool _withoutNotices = false;
  bool _overdueNotices = false;
  List<Map<String, dynamic>> _selectedDirectoryValues = [];
  Map<String, List<String>>? _selectedDealCustomFieldFilters;

  List<ManagerData> _initialselectedManagers = [];
  List<RegionData> _initialselectedRegions = [];
  RegionData? _initialSelectedState;
  List<CityData> _initialSelectedCities = [];
  List<UserData> _initialSelectedExecutors = [];
  List<SourceData> _initialSelectedSources = [];
  List<LeadData> _initialselectedLeads = [];
  List<int> _initialLeadStatusIds = [];
  List<int> _initialReasonForRefusalIds = [];
  int? _initialSelStatus;
  DateTime? _intialFromDate;
  DateTime? _intialToDate;
  bool? _initialHasTasks;
  bool _initialWithoutNotices = false;
  bool _initialOverdueNotices = false;
  int? _initialDaysWithoutActivity;
  List<Map<String, dynamic>> _initialDirectoryValues = [];
  List<DealNameData> _initialSelectedDealNames = [];
  List<DealNameData> _selectedDealNames = [];
  final GlobalKey keySearchIcon = GlobalKey();
  final GlobalKey keyMenuIcon = GlobalKey();

  List<TargetFocus> targets = [];
  bool _isTutorialShown = false;
  bool _isDealScreenTutorialCompleted = false;
  Map<String, dynamic>? tutorialProgress;
  SalesFunnel? _selectedFunnel;
  final List<StreamSubscription<dynamic>> _dealSocketSubscriptions = [];

  @override
  void initState() {
    super.initState();
    debugPrint('🔧 DealScreen: initState started');

    // ← КРИТИЧНО: Инициализируем пустой TabController
    _tabController = TabController(length: 0, vsync: this);
    SectionTabMemory.resetTick.addListener(_forgetStandingTab);
    SectionScrollBus.instance.tick.addListener(_onSectionScrollToTop);

    _dealBloc = context.read<DealBloc>();
    context.read<GetAllManagerBloc>().add(GetAllManagerEv());
    context.read<SalesFunnelBloc>().add(FetchSalesFunnels());

    _tabScrollController = ScrollController();
    _listScrollController = ScrollController();
    _listScrollController.addListener(_onScroll);
    unawaited(_loadRecentSearches());
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreDealPlace());
    // НЕ загружаем состояние фильтров - каждый раз начинаем с чистого листа
    _checkPermissions();

    _apiService.getSelectedDealSalesFunnel().then((funnelId) {
      debugPrint('🔍 DealScreen: Loaded saved funnelId: $funnelId');
      if (funnelId != null && mounted) {
        context.read<SalesFunnelBloc>().add(SelectSalesFunnel(
              SalesFunnel(
                id: int.parse(funnelId),
                name: '',
                organizationId: 1,
                isActive: true,
                createdAt: '',
                updatedAt: '',
              ),
            ));
      }
    });

    context.read<SalesFunnelBloc>().stream.listen((state) {
      if (state is SalesFunnelLoaded && mounted) {
        setState(() {
          _selectedFunnel = state.selectedFunnel ?? state.funnels.firstOrNull;
        });
        _loadDealTabMemory();

        // Просто загружаем статусы, listener будет создан в BlocListener
        _dealBloc.add(FetchDealStatuses(
            salesFunnelId: _selectedFunnel?.id, forceRefresh: true));
      }
    });

    _setupDealSocket();
  }

  Future<void> _onRefresh(int currentStatusId) async {
    try {
      await DealCache.clearEverything();
      ApiService.clearAnalyticsResponseCache();

      if (mounted) {
        setState(() {
          _dealColumnsVersion++;
          _pendingStatusNavigationId = currentStatusId;
          _isSearching = false;
          _lastSearchQuery = '';
          _searchController.clear();
          _showCustomTabBar = true;
          _isFilterLoading = false;
          _shouldShowLoader = false;

          _selectedManagers.clear();
          _selectedRegions.clear();
          _selectedSources.clear();
          _selectedLeads.clear();
          _selectedLeadStatusIds = [];
          _selectedReasonForRefusalIds = [];
          _selectedStatuses = null;
          _fromDate = null;
          _toDate = null;
          _hasTasks = false;
          _withoutNotices = false;
          _overdueNotices = false;
          _daysWithoutActivity = null;
          _selectedDirectoryValues.clear();
          _selectedDealNames.clear();
          _selectedDealCustomFieldFilters = null;

          _initialselectedManagers.clear();
          _initialselectedRegions.clear();
          _initialSelectedSources.clear();
          _initialselectedLeads.clear();
          _initialLeadStatusIds = [];
          _initialReasonForRefusalIds = [];
          _initialSelStatus = null;
          _intialFromDate = null;
          _intialToDate = null;
          _initialHasTasks = false;
          _initialWithoutNotices = false;
          _initialOverdueNotices = false;
          _initialDaysWithoutActivity = null;
          _initialDirectoryValues.clear();
          _initialSelectedDealNames.clear();

          _tabTitles.clear();
          _tabKeys.clear();
          _currentTabIndex = 0;

          if (_tabController.length > 0) {
            _tabController.dispose();
          }
          _tabController = TabController(length: 0, vsync: this);
        });
      }

      final dealBloc = BlocProvider.of<DealBloc>(context);
      await dealBloc.clearAllCountsAndCache();
      dealBloc.add(FetchDealStatuses(
          salesFunnelId: _selectedFunnel?.id, forceRefresh: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Ошибка при обновлении данных: ${e.toString()}',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Повторить',
              textColor: Colors.white,
              onPressed: () => _onRefresh(currentStatusId),
            ),
          ),
        );

        final dealBloc = BlocProvider.of<DealBloc>(context);
        dealBloc.add(FetchDealStatuses(
            salesFunnelId: _selectedFunnel?.id, forceRefresh: false));
      }
    }
  }

  Widget _buildTitleWidget(BuildContext context) {
    return BlocBuilder<SalesFunnelBloc, SalesFunnelState>(
      builder: (context, state) {
        String title = AppLocalizations.of(context)!.translate('appbar_deals');
        SalesFunnel? selectedFunnel;

        if (state is SalesFunnelLoaded) {
          selectedFunnel = state.selectedFunnel ?? state.funnels.firstOrNull;
          _selectedFunnel = selectedFunnel;
          if (selectedFunnel != null) {
            title = selectedFunnel.name;
          }
        }
        // Если Loading или Error — просто оставляем "Сделки", без паники

        return Row(
          children: [
            if (state is SalesFunnelLoaded && state.funnels.length > 1)
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final RenderBox button =
                        context.findRenderObject() as RenderBox;
                    final RenderBox overlay = Navigator.of(context)
                        .overlay!
                        .context
                        .findRenderObject() as RenderBox;
                    final RelativeRect position = RelativeRect.fromRect(
                      Rect.fromPoints(
                        button.localToGlobal(Offset.zero, ancestor: overlay),
                        button.localToGlobal(
                            button.size.bottomRight(Offset.zero),
                            ancestor: overlay),
                      ),
                      Offset.zero & overlay.size,
                    );

                    final selected = await showMenu<SalesFunnel>(
                      context: context,
                      position: position,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                      color: context.appColors.surfacePrimary,
                      elevation: 10,
                      items: state.funnels
                          .map((f) => PopupMenuItem<SalesFunnel>(
                                value: f,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        f.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.appTextStyles.bodyLg
                                            .copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: context.appColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (_selectedFunnel?.id == f.id)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                        color:
                                            context.appColors.buttonPrimaryBg,
                                      ),
                                  ],
                                ),
                              ))
                          .toList(),
                    );

                    if (selected != null) {
                      try {
                        await _apiService.saveSelectedDealSalesFunnel(
                            selected.id.toString());
                        await DealCache.clearAllDeals();
                        await DealCache.clearCache();
                        _resetFilters();

                        setState(() {
                          _selectedFunnel = selected;
                          _isSearching = false;
                          _searchController.clear();
                          _lastSearchQuery = '';
                        });
                        _loadDealTabMemory();

                        context
                            .read<SalesFunnelBloc>()
                            .add(SelectSalesFunnel(selected));
                        setState(() {
                          _tabTitles.clear();
                          _tabController =
                              TabController(length: 0, vsync: this);
                        });
                        _dealBloc.add(FetchDealStatuses(
                            salesFunnelId: selected.id, forceRefresh: true));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Ошибка при смене воронки'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4.0, vertical: 4.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.expand_more,
                          color: context.appColors.buttonPrimaryBg,
                          size: 24,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: HoldToReadText(
                            text: title,
                            style: TextStyle(
                              fontSize: 20,
                              fontFamily: 'Gilroy',
                              fontWeight: FontWeight.w600,
                              color: context.appColors.buttonPrimaryBg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: HoldToReadText(
                  text: title,
                  style: TextStyle(
                    fontSize: 20,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w600,
                    color: context.appColors.buttonPrimaryBg,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _loadFilterState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _selectedManagers =
          (jsonDecode(prefs.getString('deal_selected_managers') ?? '[]')
                  as List)
              .map((m) => ManagerData.fromJson(m))
              .toList();
      _selectedLeads =
          (jsonDecode(prefs.getString('deal_selected_leads') ?? '[]') as List)
              .map((l) => LeadData.fromJson(l))
              .toList();
      _selectedSources =
          (jsonDecode(prefs.getString('deal_selected_sources') ?? '[]') as List)
              .map((source) => SourceData.fromJson(source))
              .toList();
      _selectedLeadStatusIds =
          (jsonDecode(prefs.getString('deal_selected_lead_statuses') ?? '[]')
                  as List)
              .map((id) => int.tryParse(id.toString()) ?? 0)
              .where((id) => id != 0)
              .toList();
      _selectedStatuses = prefs.getInt('deal_selected_statuses');

      // Безопасный парсинг дат
      final fromDateStr = prefs.getString('deal_from_date');
      _fromDate = (fromDateStr != null &&
              fromDateStr.isNotEmpty &&
              fromDateStr != 'null')
          ? DateTime.tryParse(fromDateStr)
          : null;

      final toDateStr = prefs.getString('deal_to_date');
      _toDate =
          (toDateStr != null && toDateStr.isNotEmpty && toDateStr != 'null')
              ? DateTime.tryParse(toDateStr)
              : null;

      _daysWithoutActivity = prefs.getInt('deal_days_without_activity');
      _hasTasks = prefs.getBool('deal_has_tasks') ?? false;
      _withoutNotices = prefs.getBool('deal_without_notices') ?? false;
      _overdueNotices = prefs.getBool('deal_overdue_notices') ?? false;
      _selectedDirectoryValues =
          (jsonDecode(prefs.getString('deal_selected_directory_values') ?? '[]')
                  as List)
              .map((d) => Map<String, dynamic>.from(d))
              .toList();
      _selectedDealNames =
          (jsonDecode(prefs.getString('deal_selected_names') ?? '[]') as List)
              .map((name) => DealNameData(id: 0, title: name))
              .toList();
      _initialselectedManagers = List.from(_selectedManagers);
      _initialselectedRegions = List.from(_selectedRegions);
      _initialSelectedState = _selectedState;
      _initialSelectedCities = List.from(_selectedCities);
      _initialSelectedExecutors = List.from(_selectedExecutors);
      _initialSelectedSources = List.from(_selectedSources);
      _initialselectedLeads = List.from(_selectedLeads);
      _initialLeadStatusIds = List.from(_selectedLeadStatusIds);
      _initialSelStatus = _selectedStatuses;
      _intialFromDate = _fromDate;
      _intialToDate = _toDate;
      _initialHasTasks = _hasTasks;
      _initialWithoutNotices = _withoutNotices;
      _initialOverdueNotices = _overdueNotices;
      _initialDaysWithoutActivity = _daysWithoutActivity;
      _initialDirectoryValues = List.from(_selectedDirectoryValues);
      _initialSelectedDealNames = List.from(_selectedDealNames);
    });
  }

  Future<void> _saveFilterState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('deal_selected_managers',
        jsonEncode(_selectedManagers.map((m) => m.toJson()).toList()));
    await prefs.setString('deal_selected_sources',
        jsonEncode(_selectedSources.map((source) => source.toJson()).toList()));
    await prefs.setString('deal_selected_leads',
        jsonEncode(_selectedLeads.map((l) => l.toJson()).toList()));
    await prefs.setString(
        'deal_selected_lead_statuses', jsonEncode(_selectedLeadStatusIds));
    await prefs.setInt('deal_selected_statuses', _selectedStatuses ?? 0);
    await prefs.setString('deal_from_date', _fromDate?.toIso8601String() ?? '');
    await prefs.setString('deal_to_date', _toDate?.toIso8601String() ?? '');
    await prefs.setInt('deal_days_without_activity', _daysWithoutActivity ?? 0);
    await prefs.setBool('deal_has_tasks', _hasTasks ?? false);
    await prefs.setBool('deal_without_notices', _withoutNotices);
    await prefs.setBool('deal_overdue_notices', _overdueNotices);
    await prefs.setString(
        'deal_selected_directory_values', jsonEncode(_selectedDirectoryValues));
    await prefs.setString(
        'deal_selected_names',
        jsonEncode(
            _selectedDealNames.map((dealName) => dealName.title).toList()));
  }

  // Метод для проверки наличия активных фильтров
  bool _hasActiveFilters() {
    return _selectedManagers.isNotEmpty ||
        _selectedRegions.isNotEmpty ||
        _selectedState != null ||
        _selectedCities.isNotEmpty ||
        _selectedExecutors.isNotEmpty ||
        _selectedSources.isNotEmpty ||
        _selectedLeads.isNotEmpty ||
        _selectedLeadStatusIds.isNotEmpty ||
        _selectedReasonForRefusalIds.isNotEmpty ||
        _selectedStatuses != null ||
        _fromDate != null ||
        _toDate != null ||
        _hasTasks == true ||
        _withoutNotices ||
        _overdueNotices ||
        _daysWithoutActivity != null ||
        _selectedDirectoryValues.isNotEmpty ||
        _selectedDealNames.isNotEmpty ||
        (_selectedDealCustomFieldFilters != null &&
            _selectedDealCustomFieldFilters!.isNotEmpty);
  }

  int _activeFilterCount() {
    var count = 0;
    if (_selectedManagers.isNotEmpty) count++;
    if (_selectedRegions.isNotEmpty) count++;
    if (_selectedState != null) count++;
    if (_selectedCities.isNotEmpty) count++;
    if (_selectedExecutors.isNotEmpty) count++;
    if (_selectedSources.isNotEmpty) count++;
    if (_selectedLeads.isNotEmpty) count++;
    if (_selectedLeadStatusIds.isNotEmpty) count++;
    if (_selectedReasonForRefusalIds.isNotEmpty) count++;
    if (_selectedStatuses != null) count++;
    if (_fromDate != null) count++;
    if (_toDate != null) count++;
    if (_hasTasks == true) count++;
    if (_withoutNotices) count++;
    if (_overdueNotices) count++;
    if (_daysWithoutActivity != null) count++;
    if (_selectedDirectoryValues.isNotEmpty) count++;
    if (_selectedDealNames.isNotEmpty) count++;
    if (_selectedDealCustomFieldFilters != null &&
        _selectedDealCustomFieldFilters!.isNotEmpty) {
      count++;
    }
    return count;
  }

  Future<void> _loadRecentSearches() async {
    final items = await RecentSearchStore.read('deals');
    if (!mounted) return;
    setState(() => _recentSearches = items);
  }

  void _rememberSearch(String query) {
    _recentSearchTimer?.cancel();
    _recentSearchTimer = Timer(const Duration(milliseconds: 700), () async {
      await RecentSearchStore.remember('deals', query);
      await _loadRecentSearches();
    });
  }

  void _restoreDealPlace() {
    if (_dealPlaceRestored || !_listScrollController.hasClients) return;
    final offset = ListPlaceMemory.read('deals');
    if (offset == null || offset <= 0) {
      _dealPlaceRestored = true;
      return;
    }
    final max = _listScrollController.position.maxScrollExtent;
    if (max <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreDealPlace());
      return;
    }
    _listScrollController.jumpTo(offset.clamp(0, max));
    _dealPlaceRestored = true;
  }

  void _onScroll() {
    if (_listScrollController.hasClients) {
      ListPlaceMemory.save('deals', _listScrollController.offset);
    }
    if (!_listScrollController.hasClients) return;
    if (_listScrollController.position.maxScrollExtent <= 0) return;

    final position = _listScrollController.position;
    final reachedPaginationThreshold =
        position.pixels >= (position.maxScrollExtent - 200);

    if (reachedPaginationThreshold) {
      final dealBloc = BlocProvider.of<DealBloc>(context);
      if (dealBloc.state is DealDataLoaded) {
        final state = dealBloc.state as DealDataLoaded;
        if (!dealBloc.allDealsFetched &&
            !state.isLoadingMore &&
            !dealBloc.isFetching &&
            _tabTitles.isNotEmpty &&
            _currentTabIndex < _tabTitles.length) {
          final currentStatusId = _tabTitles[_currentTabIndex]['id'];
          dealBloc.add(FetchMoreDeals(currentStatusId, state.currentPage));
        }
      }
    }
  }

  void _ensureFilteredPaginationCanContinue(DealDataLoaded state) {
    if (!mounted || !_listScrollController.hasClients) return;
    if (state.deals.isEmpty ||
        state.isLoadingMore ||
        _dealBloc.allDealsFetched ||
        _dealBloc.isFetching) {
      return;
    }
    if (_tabTitles.isEmpty || _currentTabIndex >= _tabTitles.length) return;
    if (_listScrollController.position.maxScrollExtent > 0) return;

    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentState = _dealBloc.state;
      if (currentState is! DealDataLoaded) return;
      if (currentState.isLoadingMore ||
          _dealBloc.allDealsFetched ||
          _dealBloc.isFetching) {
        return;
      }
      _dealBloc.add(FetchMoreDeals(currentStatusId, currentState.currentPage));
    });
  }

  Future<void> _setupDealSocket() async {
    // Общий presence-user. Открытие сделок не создаёт новое Pusher-соединение.
    final subscription = await UserRealtimeSocket.instance.listen(
      'deal.created',
      (event) async {
        await _handleDealCreatedSocketEvent(event.data);
      },
    );
    if (!mounted) {
      await subscription?.cancel();
      return;
    }
    if (subscription != null) {
      _dealSocketSubscriptions.add(subscription);
    }
  }

  Future<void> _handleDealCreatedSocketEvent(dynamic rawData) async {
    try {
      final payload = _decodeSocketPayload(rawData);
      final dealJson = payload['deal'];

      if (dealJson is! Map<String, dynamic>) {
        debugPrint('DealScreen: invalid deal.created payload: $rawData');
        return;
      }

      final dealStatusRaw = dealJson['deal_status'];
      final dealStatusId = dealStatusRaw is Map<String, dynamic>
          ? int.tryParse(dealStatusRaw['id']?.toString() ?? '') ?? 0
          : int.tryParse(dealJson['deal_status_id']?.toString() ?? '') ?? 0;

      if (dealStatusId == 0 || !mounted) {
        return;
      }

      final activeStatusId = _tabTitles.isNotEmpty &&
              _currentTabIndex >= 0 &&
              _currentTabIndex < _tabTitles.length
          ? _tabTitles[_currentTabIndex]['id'] as int?
          : null;

      _dealBloc.add(
        DealCreatedFromSocket(
          deal: Deal.fromJson(dealJson, dealStatusId),
          activeStatusId: activeStatusId,
          hasActiveFilters: _hasActiveFilters(),
        ),
      );
    } catch (e) {
      debugPrint('DealScreen: failed to process deal.created: $e');
    }
  }

  Map<String, dynamic> _decodeSocketPayload(dynamic rawData) {
    dynamic decoded = rawData;

    if (decoded is String) {
      decoded = json.decode(decoded);
    }

    if (decoded is Map && decoded['data'] is String) {
      decoded = json.decode(decoded['data'] as String);
    }

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }

    throw const FormatException('Unsupported socket payload');
  }

  void _onSectionScrollToTop() {
    if (!mounted) return;
    animateScrollToTop(_listScrollController);
    _dealBloc.add(FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
  }

  @override
  void dispose() {
    SectionTabMemory.resetTick.removeListener(_forgetStandingTab);
    SectionScrollBus.instance.tick.removeListener(_onSectionScrollToTop);
    for (final subscription in _dealSocketSubscriptions) {
      subscription.cancel();
    }
    _recentSearchTimer?.cancel();
    _listScrollController.removeListener(_onScroll);
    _listScrollController.dispose();
    _tabScrollController.dispose();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _initTutorialTargets() {
    targets.clear();
    targets.addAll([
      createTarget(
        identify: "DealSearchIcon",
        keyTarget: keySearchIcon,
        title: AppLocalizations.of(context)!
            .translate('tutorial_task_screen_search_title'),
        description: AppLocalizations.of(context)!
            .translate('tutorial_deal_screen_search_description'),
        align: ContentAlign.bottom,
        context: context,
        contentPosition: ContentPosition.above,
      ),
      createTarget(
        identify: "DealMenuIcon",
        keyTarget: keyMenuIcon,
        title: AppLocalizations.of(context)!
            .translate('tutorial_task_screen_menu_title'),
        description: AppLocalizations.of(context)!
            .translate('tutorial_deal_screen_menu_description'),
        align: ContentAlign.bottom,
        context: context,
        contentPosition: ContentPosition.above,
      ),
    ]);
  }

  Future<void> _checkPermissions() async {
    final canCreate = await _apiService.hasPermission('dealStatus.create');
    final canUpdate = await _apiService.hasPermission('dealStatus.update');
    final canDelete = await _apiService.hasPermission('dealStatus.delete');
    setState(() {
      _canCreateDealStatus = canCreate;
      _canUpdateDealStatus = canUpdate;
      _canDeleteDealStatus = canDelete;
    });

    try {
      final progress = await _apiService.getTutorialProgress();
      if (progress is Map<String, dynamic> &&
          progress['result'] is Map<String, dynamic>) {
        setState(() {
          tutorialProgress = progress['result'];
        });
      } else {
        setState(() {
          tutorialProgress = null;
        });
      }

      SharedPreferences prefs = await SharedPreferences.getInstance();
      bool isTutorialShown =
          prefs.getBool('isTutorialShownDealSearchIconAppBar') ?? false;
      setState(() {
        _isTutorialShown = isTutorialShown;
      });

      if (tutorialProgress != null &&
          tutorialProgress!['deals']?['index'] == false &&
          !_isTutorialShown &&
          mounted) {
        _initTutorialTargets();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            //showTutorial();
          }
        });
      } else {
        ////debugPrint('DealScreen: Tutorial not shown. Reasons:');
        ////debugPrint('tutorialProgress: $tutorialProgress');
        ////debugPrint('deals/index: ${tutorialProgress?['deals']?['index']}');
        ////debugPrint('isTutorialShown: $_isTutorialShown');
      }
    } catch (e) {
      ////debugPrint('DealScreen: Error fetching tutorial progress: $e');
    }
  }

  void showTutorial() async {
    if (_isTutorialShown) {
      ////debugPrint('DealScreen: Tutorial already shown, skipping');
      return;
    }

    SharedPreferences prefs = await SharedPreferences.getInstance();
    await Future.delayed(const Duration(milliseconds: 500));

    TutorialCoachMark(
      targets: targets,
      textSkip: AppLocalizations.of(context)!.translate('skip'),
      textStyleSkip: TextStyle(
        color: Colors.white,
        fontFamily: 'Gilroy',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        shadows: [
          Shadow(offset: Offset(-1.5, -1.5), color: Colors.black),
          Shadow(offset: Offset(1.5, -1.5), color: Colors.black),
          Shadow(offset: Offset(1.5, 1.5), color: Colors.black),
          Shadow(offset: Offset(-1.5, 1.5), color: Colors.black),
        ],
      ),
      colorShadow: Color(0xff1E2E52),
      onSkip: () {
        ////debugPrint('DealScreen: Tutorial skipped');
        prefs.setBool('isTutorialShownDealSearchIconAppBar', true);
        setState(() {
          _isTutorialShown = true;
          _isDealScreenTutorialCompleted = true;
        });
        return true;
      },
      onFinish: () {
        ////debugPrint('DealScreen: Tutorial finished');
        prefs.setBool('isTutorialShownDealSearchIconAppBar', true);
        setState(() {
          _isTutorialShown = true;
          _isDealScreenTutorialCompleted = true;
        });
      },
    ).show(context: context);
  }

  Future<void> _searchDeals(String query, int currentStatusId) async {
    if (mounted) {
      setState(() {
        _isFilterLoading = true;
        _shouldShowLoader = true;
      });
    }

    await DealCache.clearDealsForStatus(currentStatusId);

    _dealBloc.add(FetchDeals(
      currentStatusId,
      query: query,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadIds: _selectedLeads.isNotEmpty
          ? _selectedLeads.map((lead) => lead.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      statusIds: _selectedStatuses,
      fromDate: _fromDate,
      toDate: _toDate,
      daysWithoutActivity: _daysWithoutActivity,
      hasTasks: _hasTasks,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      directoryValues:
          _selectedDirectoryValues.isNotEmpty ? _selectedDirectoryValues : null,
      names: _selectedDealNames.isNotEmpty
          ? _selectedDealNames.map((dealName) => dealName.title).toList()
          : null,
      salesFunnelId: _selectedFunnel?.id,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));
  }

  void _resetFilters() {
    if (mounted) {
      setState(() {
        _showCustomTabBar = true;
        _isSearching = false;
        _selectedManagers = [];
        _selectedRegions = [];
        _selectedState = null;
        _selectedCities = [];
        _selectedExecutors = [];
        _selectedSources = [];
        _selectedLeads = [];
        _selectedLeadStatusIds = [];
        _selectedReasonForRefusalIds = [];
        _selectedStatuses = null;
        _fromDate = null;
        _toDate = null;
        _hasTasks = false;
        _withoutNotices = false;
        _overdueNotices = false;
        _daysWithoutActivity = null;
        _selectedDirectoryValues = [];
        _selectedDealNames = [];
        _selectedDealCustomFieldFilters = null;
        _initialselectedManagers = [];
        _initialselectedRegions = [];
        _initialSelectedState = null;
        _initialSelectedCities = [];
        _initialSelectedExecutors = [];
        _initialSelectedSources = [];
        _initialselectedLeads = [];
        _initialLeadStatusIds = [];
        _initialReasonForRefusalIds = [];
        _initialSelStatus = null;
        _intialFromDate = null;
        _intialToDate = null;
        _lastSearchQuery = '';
        _searchController.clear();
        _initialHasTasks = false;
        _initialWithoutNotices = false;
        _initialOverdueNotices = false;
        _initialDaysWithoutActivity = null;
        _initialDirectoryValues = [];
        _initialSelectedDealNames = [];
      });
    }

    final dealBloc = BlocProvider.of<DealBloc>(context);
    dealBloc.add(FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
  }

  Future<void> _handleManagerSelected(Map managers) async {
    debugPrint('DealScreen: _handleManagerSelected - START WITH NEW LOGIC');
    debugPrint('DealScreen: _handleManagerSelected - raw managers=$managers');
    debugPrint(
        'DealScreen: _handleManagerSelected - current funnel=${_selectedFunnel?.id}');
    final int? currentStatusIdBeforeFilter =
        _tabTitles.isNotEmpty && _currentTabIndex < _tabTitles.length
            ? _tabTitles[_currentTabIndex]['id'] as int
            : null;
    debugPrint(
        'DealScreen: _handleManagerSelected - currentStatusIdBeforeFilter=$currentStatusIdBeforeFilter');

    if (mounted) {
      setState(() {
        _isFilterLoading = true;
        _shouldShowLoader = true;
        _showCustomTabBar = true;
        _skipNextTabListener =
            true; // ← КРИТИЧНО: Пропускаем следующий TabListener!
        _skipNextTabListenerIndex = _currentTabIndex;
        _isSearching = false;
        _searchController.clear();
        _lastSearchQuery = '';

        _selectedManagers = managers['managers'] ?? [];
        _selectedRegions = managers['regions'] ?? [];
        _selectedState = managers['state'] as RegionData?;
        _selectedCities = (managers['cities'] as List?)?.cast<CityData>() ?? [];
        _selectedExecutors =
            (managers['executors'] as List?)?.cast<UserData>() ?? [];
        _selectedSources = List<SourceData>.from(
          managers['sources'] ?? const <SourceData>[],
        );
        _selectedLeads = managers['leads'] ?? [];
        _selectedLeadStatusIds = (managers['leadStatuses'] as List?)
                ?.map((id) => int.tryParse(id.toString()) ?? 0)
                .where((id) => id != 0)
                .toList() ??
            [];
        _selectedReasonForRefusalIds =
            (managers['reason_for_refusal_ids'] as List?)
                    ?.map((id) => int.tryParse(id.toString()) ?? 0)
                    .where((id) => id != 0)
                    .toList() ??
                [];
        _selectedStatuses = managers['statuses'];
        _fromDate = managers['fromDate'];
        _toDate = managers['toDate'];
        _hasTasks = managers['hasTask'];
        _withoutNotices = managers['withoutNotices'] == true;
        _overdueNotices = managers['overdueNotices'] == true;
        _daysWithoutActivity = managers['daysWithoutActivity'];
        _selectedDealNames = (managers['names'] as List?)
                ?.map((name) => DealNameData(id: 0, title: name))
                .toList() ??
            [];
        _selectedDirectoryValues = (managers['directory_values'] as List?)
                ?.map((item) => {
                      'directory_id': item['directory_id'],
                      'entry_id': item['entry_id'],
                    })
                .toList() ??
            [];
        final Map<String, dynamic>? rawCustom =
            managers['custom_field_filters'] as Map<String, dynamic>?;
        _selectedDealCustomFieldFilters = rawCustom?.map((k, v) =>
            MapEntry(k, (v as List).map((e) => e.toString()).toList()));

        // Сохраняем initial значения
        _initialselectedManagers = managers['managers'] ?? [];
        _initialselectedRegions = managers['regions'] ?? [];
        _initialSelectedState = _selectedState;
        _initialSelectedCities = List<CityData>.from(_selectedCities);
        _initialSelectedExecutors = List<UserData>.from(_selectedExecutors);
        _initialSelectedSources = List<SourceData>.from(_selectedSources);
        _initialselectedLeads = managers['leads'] ?? [];
        _initialLeadStatusIds = List<int>.from(_selectedLeadStatusIds);
        _initialReasonForRefusalIds =
            List<int>.from(_selectedReasonForRefusalIds);
        _initialSelStatus = managers['statuses'];
        _intialFromDate = managers['fromDate'];
        _intialToDate = managers['toDate'];
        _initialHasTasks = managers['hasTask'];
        _initialWithoutNotices = _withoutNotices;
        _initialOverdueNotices = _overdueNotices;
        _initialDaysWithoutActivity = managers['daysWithoutActivity'];
        _initialDirectoryValues = List.from(_selectedDirectoryValues);
        _initialSelectedDealNames = List.from(_selectedDealNames);
      });
    }

    debugPrint(
        'DealScreen: _handleManagerSelected - clearing DealBloc cache and ApiService cache before filtering');
    await _dealBloc.clearAllCountsAndCache();
    await _apiService.clearDealStatusesPersistentCache(
      salesFunnelId: _selectedFunnel?.id,
    );
    ApiService.clearAnalyticsResponseCache();
    debugPrint(
        'DealScreen: _handleManagerSelected - cache cleared, dispatching filtered statuses request');

    await Future.delayed(Duration(milliseconds: 50));

    debugPrint(
        'DealScreen: _handleManagerSelected - normalized filters: managers=${_selectedManagers.map((e) => e.id).toList()}, regions=${_selectedRegions.map((e) => e.id).toList()}, regionId=${_selectedState?.id}, cities=${_selectedCities.map((e) => e.id).toList()}, executors=${_selectedExecutors.map((e) => e.id).toList()}, sources=${_selectedSources.map((e) => e.id).toList()}, leads=${_selectedLeads.map((e) => e.id).toList()}, leadStatuses=$_selectedLeadStatusIds, reasonForRefusalIds=$_selectedReasonForRefusalIds, statusId=$_selectedStatuses, funnel=${_selectedFunnel?.id}');

    _dealBloc.add(FetchDealStatusesWithFilters(
      preferredStatusId: currentStatusIdBeforeFilter,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadIds: _selectedLeads.isNotEmpty
          ? _selectedLeads.map((lead) => lead.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      statusIds: _selectedStatuses,
      fromDate: _fromDate,
      toDate: _toDate,
      hasTasks: _hasTasks,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      daysWithoutActivity: _daysWithoutActivity,
      directoryValues:
          _selectedDirectoryValues.isNotEmpty ? _selectedDirectoryValues : null,
      names: _selectedDealNames.isNotEmpty
          ? _selectedDealNames.map((dealName) => dealName.title).toList()
          : null,
      salesFunnelId: _selectedFunnel?.id,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));

    debugPrint(
        'DealScreen: _handleManagerSelected - Dispatched FetchDealStatusesWithFilters');
  }

  Future _handleStatusSelected(int? selectedStatusId) async {
    setState(() {
      _showCustomTabBar = false;
      _selectedStatuses = selectedStatusId;
      _initialSelStatus = selectedStatusId;
    });

    if (_tabTitles.isEmpty || _currentTabIndex >= _tabTitles.length) return;

    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
    _dealBloc.add(FetchDeals(
      currentStatusId,
      statusIds: _selectedStatuses,
      query: _lastSearchQuery.isNotEmpty ? _lastSearchQuery : null,
      salesFunnelId: _selectedFunnel?.id,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));
  }

  Future _handleDateSelected(DateTime? fromDate, DateTime? toDate) async {
    setState(() {
      _showCustomTabBar = false;
      _fromDate = fromDate;
      _toDate = toDate;
      _intialFromDate = fromDate;
      _intialToDate = toDate;
    });

    if (_tabTitles.isEmpty || _currentTabIndex >= _tabTitles.length) return;

    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
    _dealBloc.add(FetchDeals(
      currentStatusId,
      fromDate: _fromDate,
      toDate: _toDate,
      query: _lastSearchQuery.isNotEmpty ? _lastSearchQuery : null,
      salesFunnelId: _selectedFunnel?.id,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));
  }

  Future _handleStatusAndDateSelected(
      int? selectedStatus, DateTime? fromDate, DateTime? toDate) async {
    setState(() {
      _showCustomTabBar = false;
      _selectedStatuses = selectedStatus;
      _fromDate = fromDate;
      _toDate = toDate;
      _initialSelStatus = selectedStatus;
      _intialFromDate = fromDate;
      _intialToDate = toDate;
    });

    if (_tabTitles.isEmpty || _currentTabIndex >= _tabTitles.length) return;

    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
    _dealBloc.add(FetchDeals(
      currentStatusId,
      statusIds: _selectedStatuses,
      fromDate: _fromDate,
      toDate: _toDate,
      query: _lastSearchQuery.isNotEmpty ? _lastSearchQuery : null,
      salesFunnelId: _selectedFunnel?.id,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));
  }

  void _refreshDealsAfterStatusChange({
    int? currentStatusId,
    int? newStatusId,
  }) {
    final fallbackStatusId =
        _tabTitles.isNotEmpty && _currentTabIndex < _tabTitles.length
            ? _tabTitles[_currentTabIndex]['id'] as int
            : null;
    final targetStatusId = newStatusId ?? currentStatusId ?? fallbackStatusId;
    if (targetStatusId == null) return;

    _dealBloc.add(
      FetchDealStatuses(
        salesFunnelId: _selectedFunnel?.id,
        forceRefresh: true,
      ),
    );

    _dealBloc.add(FetchDeals(
      targetStatusId,
      query: _lastSearchQuery.isNotEmpty ? _lastSearchQuery : null,
      managerIds: _selectedManagers.isNotEmpty
          ? _selectedManagers.map((manager) => manager.id).toList()
          : null,
      regionsIds: _selectedRegions.isNotEmpty
          ? _selectedRegions.map((region) => region.id).toList()
          : null,
      regionId: _selectedState?.id,
      cityIds: _selectedCities.isNotEmpty
          ? _selectedCities.map((city) => city.id).toList()
          : null,
      executorIds: _selectedExecutors.isNotEmpty
          ? _selectedExecutors.map((user) => user.id).toList()
          : null,
      sources: _selectedSources.isNotEmpty
          ? _selectedSources.map((source) => source.id).toList()
          : null,
      leadIds: _selectedLeads.isNotEmpty
          ? _selectedLeads.map((lead) => lead.id).toList()
          : null,
      leadStatuses:
          _selectedLeadStatusIds.isNotEmpty ? _selectedLeadStatusIds : null,
      reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
          ? _selectedReasonForRefusalIds
          : null,
      statusIds: _selectedStatuses ?? targetStatusId,
      fromDate: _fromDate,
      toDate: _toDate,
      daysWithoutActivity: _daysWithoutActivity,
      hasTasks: _hasTasks,
      withoutNotices: _withoutNotices,
      overdueNotices: _overdueNotices,
      directoryValues:
          _selectedDirectoryValues.isNotEmpty ? _selectedDirectoryValues : null,
      names: _selectedDealNames.isNotEmpty
          ? _selectedDealNames.map((dealName) => dealName.title).toList()
          : null,
      salesFunnelId: _selectedFunnel?.id,
      customFieldFilters: _selectedDealCustomFieldFilters,
    ));
  }

  void _onSearch(String query) {
    _lastSearchQuery = query;
    _rememberSearch(query);
    if (_tabTitles.isEmpty || _currentTabIndex >= _tabTitles.length) return;
    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
    _searchDeals(query, currentStatusId);
  }

  FocusNode focusNode = FocusNode();
  TextEditingController textEditingController = TextEditingController();
  ValueChanged<String>? onChangedSearchInput;

  bool isClickAvatarIcon = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    ////debugPrint('DealScreen: Building widget tree');
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _dealBloc),
        BlocProvider.value(value: context.read<SalesFunnelBloc>()),
      ],
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          forceMaterialTransparency: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          flexibleSpace: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  context.appColors.backgroundPrimary.withValues(alpha: 0.36),
                  context.appColors.backgroundPrimary.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          title: CustomAppBar(
            SearchIconKey: keySearchIcon,
            menuIconKey: keyMenuIcon,
            title: '',
            titleWidget: isClickAvatarIcon
                ? Text(
                    localizations!.translate('appbar_settings'),
                    style: TextStyle(
                      fontSize: 20,
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w600,
                      color: context.appColors.textPrimary,
                    ),
                  )
                : _buildTitleWidget(context),
            onClickProfileAvatar: () {
              setState(() {
                isClickAvatarIcon = !isClickAvatarIcon;
              });
            },
            onChangedSearchInput: (String value) {
              if (value.isNotEmpty) {
                setState(() {
                  _isSearching = true;
                });
              }
              _onSearch(value);
            },
            onManagersDealSelected: _handleManagerSelected,
            onStatusDealSelected: _handleStatusSelected,
            onDateRangeDealSelected: _handleDateSelected,
            onStatusAndDateRangeDealSelected: _handleStatusAndDateSelected,
            initialManagersDeal: _initialselectedManagers,
            initialRegionsDeal: _initialselectedRegions,
            initialStateDeal: _initialSelectedState,
            initialCitiesDeal: _initialSelectedCities,
            initialExecutorsDeal: _initialSelectedExecutors,
            initialSourcesDeal: _initialSelectedSources,
            initialLeadsDeal: _initialselectedLeads,
            initialManagerDealStatuses: _initialSelStatus,
            initialManagerDealFromDate: _intialFromDate,
            initialManagerDealToDate: _intialToDate,
            initialManagerDealDaysWithoutActivity: _initialDaysWithoutActivity,
            initialManagerDealHasTasks: _initialHasTasks,
            initialManagerDealWithoutNotices: _initialWithoutNotices,
            initialManagerDealOverdueNotices: _initialOverdueNotices,
            initialLeadStatusesDeal: _initialLeadStatusIds,
            initialReasonForRefusalIdsDeal: _initialReasonForRefusalIds,
            initialDirectoryValuesDeal: _initialDirectoryValues,
            initialDealNames: _initialSelectedDealNames
                .map((dealName) => dealName.title)
                .toList(), // Передаем начальные имена
            onDealResetFilters: _resetFilters,
            textEditingController: _searchController,
            focusNode: focusNode,
            showMenuIcon: _showCustomTabBar,
            showFilterIconOnSelectDeal: !_showCustomTabBar,
            hasActiveDealFilters: _hasActiveFilters(),
            activeFilterCount: _activeFilterCount(),
            showFilterTaskIcon: false,
            showFilterIcon: false,
            showFilterIconDeal: true,
            showEvent: true,
            showMyTaskIcon: true,
            showCallCenter: true,
            showAdvertising: true,
            clearButtonClick: (value) {
              if (value == false) {
                _recentSearchTimer?.cancel();
                setState(() {
                  _isSearching = false;
                  _searchController.clear();
                  _lastSearchQuery = '';
                });
                if (_searchController.text.isEmpty) {
                  if (_selectedManagers.isEmpty &&
                      _selectedRegions.isEmpty &&
                      _selectedState == null &&
                      _selectedCities.isEmpty &&
                      _selectedExecutors.isEmpty &&
                      _selectedSources.isEmpty &&
                      _selectedReasonForRefusalIds.isEmpty &&
                      _selectedStatuses == null &&
                      _fromDate == null &&
                      _toDate == null &&
                      _selectedLeads.isEmpty &&
                      _selectedLeadStatusIds.isEmpty &&
                      _hasTasks == false &&
                      _withoutNotices == false &&
                      _overdueNotices == false &&
                      _daysWithoutActivity == null &&
                      _selectedDealNames.isEmpty) {
                    ////debugPrint("DealScreen: IF SEARCH EMPTY AND NO FILTERS");
                    setState(() {
                      _showCustomTabBar = true;
                    });
                    _dealBloc.add(
                        FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
                  } else {
                    if (_tabTitles.isEmpty ||
                        _currentTabIndex >= _tabTitles.length) return;
                    final currentStatusId = _tabTitles[_currentTabIndex]['id'];
                    _dealBloc.add(FetchDeals(
                      currentStatusId,
                      managerIds: _selectedManagers.isNotEmpty
                          ? _selectedManagers
                              .map((manager) => manager.id)
                              .toList()
                          : null,
                      regionsIds: _selectedRegions.isNotEmpty
                          ? _selectedRegions.map((region) => region.id).toList()
                          : null,
                      regionId: _selectedState?.id,
                      cityIds: _selectedCities.isNotEmpty
                          ? _selectedCities.map((city) => city.id).toList()
                          : null,
                      executorIds: _selectedExecutors.isNotEmpty
                          ? _selectedExecutors.map((user) => user.id).toList()
                          : null,
                      sources: _selectedSources.isNotEmpty
                          ? _selectedSources.map((source) => source.id).toList()
                          : null,
                      statusIds: _selectedStatuses,
                      fromDate: _fromDate,
                      toDate: _toDate,
                      daysWithoutActivity: _daysWithoutActivity,
                      hasTasks: _hasTasks,
                      withoutNotices: _withoutNotices,
                      overdueNotices: _overdueNotices,
                      leadIds: _selectedLeads.isNotEmpty
                          ? _selectedLeads.map((lead) => lead.id).toList()
                          : null,
                      leadStatuses: _selectedLeadStatusIds.isNotEmpty
                          ? _selectedLeadStatusIds
                          : null,
                      reasonForRefusalIds:
                          _selectedReasonForRefusalIds.isNotEmpty
                              ? _selectedReasonForRefusalIds
                              : null,
                      salesFunnelId: _selectedFunnel?.id,
                    ));
                  }
                } else if (_selectedManagerIds != null &&
                    _selectedManagerIds!.isNotEmpty) {
                  if (_tabTitles.isEmpty ||
                      _currentTabIndex >= _tabTitles.length) return;
                  final currentStatusId = _tabTitles[_currentTabIndex]['id'];
                  _dealBloc.add(FetchDeals(
                    currentStatusId,
                    managerIds: _selectedManagerIds,
                    query: _searchController.text.isNotEmpty
                        ? _searchController.text
                        : null,
                    salesFunnelId: _selectedFunnel?.id,
                    sources: _selectedSources.isNotEmpty
                        ? _selectedSources.map((source) => source.id).toList()
                        : null,
                    leadStatuses: _selectedLeadStatusIds.isNotEmpty
                        ? _selectedLeadStatusIds
                        : null,
                    reasonForRefusalIds: _selectedReasonForRefusalIds.isNotEmpty
                        ? _selectedReasonForRefusalIds
                        : null,
                    withoutNotices: _withoutNotices,
                    overdueNotices: _overdueNotices,
                    customFieldFilters: _selectedDealCustomFieldFilters,
                  ));
                }
              }
            },
            clearButtonClickFiltr: (value) {},
          ),
        ),
        body: isClickAvatarIcon
            ? ProfileScreen()
            : Stack(
                fit: StackFit.expand,
                children: [
                  const AppBackgroundOverlay(
                    preset: AppBackgroundPreset.aurora,
                  ),
                  Column(
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).padding.top +
                            kToolbarHeight +
                            4,
                      ),
                      ListFilterChips(
                        hasFilters: _hasActiveFilters(),
                        onClearFilters: _resetFilters,
                        recentQueries: _isSearching ? _recentSearches : const [],
                        onPickQuery: (query) {
                          _searchController.text = query;
                          _onSearch(query);
                        },
                      ),
                      if (!_isSearching && _showCustomTabBar)
                        _buildCustomTabBar(),
                      Expanded(
                        child: _isSearching || _hasActiveFilters()
                            ? _buildManagerView()
                            : _buildTabBarView(),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget searchWidget(List<Deal> deals) {
    final currentStatusId =
        _tabTitles.isNotEmpty && _currentTabIndex < _tabTitles.length
            ? _tabTitles[_currentTabIndex]['id']
            : 0;

    if (_isFilterLoading || _shouldShowLoader) {
      return const Center(
        child: PlayStoreImageLoading(
          size: 80.0,
          duration: Duration(milliseconds: 1000),
        ),
      );
    }

    if (_isSearching && deals.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      return HelpfulEmptyState(
        icon: Icons.search_off_rounded,
        title: l10n.translate('empty_search_title'),
        subtitle: l10n.translate('empty_search_subtitle'),
      );
    } else if (_isManager && deals.isEmpty) {
      return HelpfulEmptyState(
        icon: Icons.person_search_rounded,
        title: 'У выбранного менеджера нет сделок',
      );
    } else if (deals.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      final statusId = _tabTitles.isNotEmpty
          ? _tabTitles[_tabController.index]['id'] as int
          : null;
      return HelpfulEmptyState(
        icon: Icons.handshake_outlined,
        title: l10n.translate('empty_deals_title'),
        subtitle: l10n.translate('empty_deals_subtitle'),
        actionLabel: statusId != null ? l10n.translate('empty_deals_action') : null,
        onAction: statusId != null
            ? () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DealAddScreen(statusId: statusId),
                  ),
                );
              }
            : null,
      );
    }

    return FestiveRefreshIndicator(
      onRefresh: () => _onRefresh(currentStatusId),
      color: context.appColors.buttonPrimaryBg,
      backgroundColor: context.appColors.surfacePrimary,
      child: ListView.builder(
        controller: _listScrollController,
        padding: paddingAboveNav(
          context,
          base: const EdgeInsets.fromLTRB(0, 6, 0, 72),
        ),
        itemCount: deals.length,
        itemBuilder: (context, index) {
          final deal = deals[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DealCard(
              deal: deal,
              title: deal.dealStatus?.title ?? "",
              statusId: deal.statusId,
              onStatusUpdated: (_, newStatusId) {
                _refreshDealsAfterStatusChange(
                  currentStatusId: deal.statusId,
                  newStatusId: newStatusId,
                );
              },
              onStatusId: (_, newStatusId) {
                final index = _tabTitles
                    .indexWhere((status) => status['id'] == newStatusId);
                if (index != -1) {
                  _tabController.animateTo(index);
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildManagerView() {
    return BlocListener<DealBloc, DealState>(
      listener: (context, state) {
        debugPrint(
            'DealScreen: _buildManagerView listener - state: ${state.runtimeType}');
        // Сбрасываем флаги когда данные загружены или произошла ошибка
        if ((state is DealDataLoaded || state is DealError) &&
            mounted &&
            (_isFilterLoading || _shouldShowLoader)) {
          debugPrint('DealScreen: _buildManagerView - Resetting loader flags');
          setState(() {
            _isFilterLoading = false;
            _shouldShowLoader = false;
          });
        }

        if (state is DealDataLoaded) {
          _ensureFilteredPaginationCanContinue(state);
        }
      },
      child: BlocBuilder<DealBloc, DealState>(
        builder: (context, state) {
          // Безопасное получение currentStatusId
          final currentStatusId =
              _tabTitles.isNotEmpty && _tabController.index < _tabTitles.length
                  ? _tabTitles[_tabController.index]['id']
                  : 0;

          // Показываем лоадер только если флаги активны ИЛИ состояние - DealLoading
          if (_shouldShowLoader || _isFilterLoading || state is DealLoading) {
            return HelpfulEmptyState.loading();
          }

          if (state is DealDataLoaded) {
            final List<Deal> deals = state.deals;
            final bool showPaginationLoader =
                state.isLoadingMore && deals.isNotEmpty;

            // Безопасное получение statusId
            final statusId = _tabTitles.isNotEmpty &&
                    _tabController.index < _tabTitles.length
                ? _tabTitles[_tabController.index]['id']
                : (deals.isNotEmpty ? deals.first.statusId : 0);

            final filteredDeals =
                deals.where((deal) => deal.statusId == statusId).toList();
            final dealBloc = context.read<DealBloc>();
            if (filteredDeals.isEmpty &&
                !HelpfulEmptyState.isReadyForStatus(
                  isFetching: dealBloc.isFetching,
                  completedStatusId: dealBloc.lastCompletedFetchStatusId,
                  statusId: statusId,
                )) {
              return HelpfulEmptyState.loading();
            }

            if (filteredDeals.isEmpty) {
              final l10n = AppLocalizations.of(context)!;
              return HelpfulEmptyState.refreshable(
                context: context,
                onRefresh: () => _onRefresh(currentStatusId),
                child: HelpfulEmptyState(
                  icon: _selectedManagers.isNotEmpty
                      ? Icons.person_search_rounded
                      : Icons.search_off_rounded,
                  title: _selectedManagers.isNotEmpty
                      ? l10n.translate('no_manager_in_deal')
                      : l10n.translate('empty_search_title'),
                  subtitle: _selectedManagers.isNotEmpty
                      ? null
                      : l10n.translate('empty_search_subtitle'),
                ),
              );
            }

            return FestiveRefreshIndicator(
              onRefresh: () => _onRefresh(currentStatusId),
              color: context.appColors.buttonPrimaryBg,
              backgroundColor: context.appColors.surfacePrimary,
              child: ListView.builder(
                controller: _listScrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: paddingAboveNav(
          context,
          base: const EdgeInsets.fromLTRB(0, 6, 0, 72),
        ),
                itemCount:
                    filteredDeals.length + (showPaginationLoader ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= filteredDeals.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: PlayStoreImageLoading(
                          size: 56.0,
                          duration: Duration(milliseconds: 1000),
                        ),
                      ),
                    );
                  }

                  final deal = filteredDeals[index];
                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: DealCard(
                      deal: deal,
                      title: deal.dealStatus?.title ?? "",
                      statusId: deal.statusId,
                      onStatusUpdated: (_, newStatusId) {
                        _refreshDealsAfterStatusChange(
                          currentStatusId: deal.statusId,
                          newStatusId: newStatusId,
                        );
                      },
                      onStatusId: (_, newStatusId) {
                        final index = _tabTitles.indexWhere(
                            (status) => status['id'] == newStatusId);
                        if (index != -1) {
                          _tabController.animateTo(index);
                        }
                      },
                    ),
                  );
                },
              ),
            );
          }

          // Если состояние DealError - показываем ошибку
          if (state is DealError) {
            return Center(
              child: Text(
                state.message,
                style: const TextStyle(
                  fontSize: 18,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: Colors.red,
                ),
              ),
            );
          }

          return const SizedBox();
        },
      ),
    );
  }

  Widget _buildCustomTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.appColors.surfacePrimary.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: context.appColors.borderSubtle.withValues(alpha: 0.48),
        ),
        boxShadow: [
          BoxShadow(
            color: context.appColors.shadow.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        controller: _tabScrollController,
        child: Row(
          children: [
            ...List.generate(_tabTitles.length, (index) {
              if (_tabKeys.length <= index) {
                _tabKeys.add(GlobalKey());
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _buildTabButton(index),
              );
            }),
            if (_canCreateDealStatus)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _addNewTab,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.appColors.surfacePrimary,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: context.appColors.borderSubtle
                              .withValues(alpha: 0.52),
                        ),
                      ),
                      child: Image.asset(
                        'assets/icons/tabBar/add_black.png',
                        width: 20,
                        height: 20,
                        color: context.appColors.iconPrimary,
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

  void _addNewTab() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => CreateStatusDialog(),
    );

    if (result == true) {
      _dealBloc.add(FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
      setState(() {
        navigateToEnd = true;
      });
    }
  }

  void _showStatusOptions(BuildContext context, int index) {
    final RenderBox renderBox =
        _tabKeys[index].currentContext!.findRenderObject() as RenderBox;
    final Offset position = renderBox.localToGlobal(Offset.zero);

    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy + renderBox.size.height,
        position.dx + renderBox.size.width,
        position.dy + renderBox.size.height * 2,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      elevation: 4,
      color: context.appColors.surfacePrimary,
      items: [
        if (_canUpdateDealStatus)
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: Icon(Icons.edit, color: context.appColors.iconSecondary),
              title: Text(
                'Изменить',
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: context.appColors.textPrimary,
                ),
              ),
            ),
          ),
        if (_canDeleteDealStatus)
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading:
                  Icon(Icons.delete, color: context.appColors.iconSecondary),
              title: Text(
                'Удалить',
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: context.appColors.textPrimary,
                ),
              ),
            ),
          ),
      ],
    ).then((value) {
      if (value == 'edit') {
        _showEditDealStatusDialog(index);
      } else if (value == 'delete') {
        _showDeleteDialog(index);
      }
    });
  }

  Widget _buildTabButton(int index) {
    bool isActive = _tabController.index == index;
    final statusId = _tabTitles[index]['id'] as int;

    return BlocBuilder<DealBloc, DealState>(
      builder: (context, state) {
        final blocCounts = context.read<DealBloc>().dealCountsSnapshot;
        int dealCount = blocCounts[statusId] ??
            (_tabTitles[index]['deals_count'] as int?) ??
            0;

        if (state is DealLoaded) {
          dealCount = state.dealCounts[statusId] ??
              (state.dealStatuses
                      .firstWhere(
                        (status) => status.id == statusId,
                        orElse: () => DealStatus(
                          id: 0,
                          title: '',
                          color: '#000000',
                          dealsCount: 0,
                          isSuccess: false,
                          isFailure: false,
                          isUnassembled: false,
                          showOnMainPage: false,
                        ),
                      )
                      .dealsCount ??
                  0);
        } else if (state is DealDataLoaded) {
          dealCount = state.dealCounts[statusId] ?? dealCount;
        }

        DealCache.setPersistentDealCount(statusId, dealCount);
        return _buildTabButtonUI(index, isActive, dealCount);
      },
    );
  }

  // Вспомогательный метод для построения UI кнопки табы
  Widget _buildTabButtonUI(int index, bool isActive, int dealCount) {
    final title = (_tabTitles[index]['title'] as String?)?.trim() ?? '';
    return GestureDetector(
      key: _tabKeys[index],
      onTap: () {
        if (_tabController.index != index) {
          setState(() {
            _isFilterLoading = true;
            _shouldShowLoader = true;
          });
        }
        _tabController.animateTo(index);
      },
      onLongPress: () {
        _showStatusOptions(context, index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: isActive
              ? context.appColors.buttonPrimaryBg
              : context.appColors.surfacePrimary,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isActive
                ? context.appColors.buttonPrimaryBg
                : context.appColors.borderSubtle.withValues(alpha: 0.58),
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: context.appColors.buttonPrimaryBg
                        .withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                title.isEmpty ? 'Статус' : title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isActive
                      ? context.appColors.buttonPrimaryFg
                      : context.appColors.textPrimary,
                  fontSize: 14,
                  fontFamily: 'Gilroy',
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isActive
                    ? context.appColors.buttonPrimaryFg.withValues(alpha: 0.18)
                    : context.appColors.buttonPrimaryBg.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isActive
                      ? context.appColors.buttonPrimaryFg
                          .withValues(alpha: 0.85)
                      : context.appColors.textInverse.withValues(alpha: 0.22),
                  width: 1,
                ),
              ),
              child: Text(
                dealCount.toString(),
                style: TextStyle(
                  color: isActive
                      ? context.appColors.buttonPrimaryFg
                      : context.appColors.textPrimary,
                  fontSize: 12,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadDealTabMemory() async {
    final funnelId = _selectedFunnel?.id ?? 0;
    final epoch = SectionTabMemory.epoch;
    _memoryFunnelId = funnelId;
    final raw = await SectionTabMemory.read('deals_$funnelId');
    if (!mounted || _memoryFunnelId != funnelId) return;
    if (epoch != SectionTabMemory.epoch) return;
    _appliedTabMemory = false;
    _rememberedStatusId = int.tryParse(raw ?? '');
    _applyDealTabMemory();
  }

  /// Выход и Reload возвращают первую колонку.
  void _forgetStandingTab() {
    _rememberedStatusId = null;
    _appliedTabMemory = true;
    _currentTabIndex = 0;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tabController.length == 0) return;
      if (_tabController.index == 0) return;
      _tabController.index = 0;
    });
  }

  void _applyDealTabMemory() {
    if (_appliedTabMemory || _rememberedStatusId == null) return;
    if (widget.initialStatusId != null) {
      _appliedTabMemory = true;
      return;
    }
    if (_tabController.length == 0 || _tabTitles.isEmpty) return;
    final index = _tabTitles.indexWhere(
      (status) => status['id'] == _rememberedStatusId,
    );
    if (index < 0) return;
    _appliedTabMemory = true;
    if (_tabController.index == index) {
      _currentTabIndex = index;
      return;
    }
    _tabController.index = index;
    _currentTabIndex = index;
  }

  void _showEditDealStatusDialog(int index) {
    final dealStatus = _tabTitles[index];
    ////debugPrint("DealScreen: Showing edit dialog for status: $dealStatus");
    showDialog(
      context: context,
      builder: (context) => EditDealStatusScreen(
        dealStatusId: dealStatus['id'],
      ),
    ).then((_) {
      _dealBloc.add(FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
    });
  }

  void _showDeleteDialog(int index) async {
    final dealStatusId = _tabTitles[index]['id'];
    ////debugPrint("DealScreen: Showing delete dialog for status: $dealStatusId");

    final result = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return DeleteDealStatusDialog(dealStatusId: dealStatusId);
      },
    );

    if (result != null && result) {
      setState(() {
        _deletedIndex = _currentTabIndex;
        navigateAfterDelete = true;
        _tabTitles.removeAt(index);
        _tabKeys.removeAt(index);
        _tabController = TabController(length: _tabTitles.length, vsync: this);
        _currentTabIndex = 0;
        _isSearching = false;
        _searchController.clear();
        ////debugPrint("DealScreen: After delete: TabTitles: $_tabTitles");
      });

      if (_tabTitles.isEmpty) {
        await DealCache.clearAllDeals();
        await DealCache.clearCache();
      }

      _dealBloc.add(FetchDealStatuses(salesFunnelId: _selectedFunnel?.id));
    }
  }

  Widget _buildTabBarView() {
    return BlocListener<DealBloc, DealState>(
      listener: (context, state) async {
        debugPrint(
            'DealScreen: _buildTabBarView listener - state: ${state.runtimeType}');

        // Сбрасываем флаги загрузки когда получены данные
        if (state is DealDataLoaded || state is DealError) {
          if (mounted && _isFilterLoading) {
            debugPrint('DealScreen: _buildTabBarView - Resetting loader flags');
            setState(() {
              _isFilterLoading = false;
              _shouldShowLoader = false;
              _skipNextTabListener = false;
              _skipNextTabListenerIndex = null;
            });
          }
        }

        if (state is DealLoaded) {
          await DealCache.cacheDealStatuses(state.dealStatuses
              .map((status) => {
                    'id': status.id,
                    'title': status.title,
                    'deals_count': status.dealsCount,
                    'is_unassembled': status.isUnassembled,
                  })
              .toList());

          if (mounted) {
            setState(() {
              // Обновляем табы с новыми данными
              _tabTitles = state.dealStatuses
                  .map((status) => {
                        'id': status.id,
                        'title': status.title,
                        'deals_count': status.dealsCount,
                      })
                  .toList();
              _tabKeys = List.generate(_tabTitles.length, (_) => GlobalKey());

              if (_tabTitles.isNotEmpty) {
                // Проверяем, нужно ли создавать новый контроллер
                bool needNewController =
                    _tabController.length != _tabTitles.length;
                final pendingIndex = _pendingStatusNavigationId != null
                    ? _tabTitles.indexWhere(
                        (status) => status['id'] == _pendingStatusNavigationId,
                      )
                    : -1;

                if (needNewController) {
                  // Dispose старого контроллера если он существует
                  if (_tabController.length > 0) {
                    _tabController.dispose();
                  }

                  // Создаем новый контроллер
                  _tabController =
                      TabController(length: _tabTitles.length, vsync: this);

                  // ← КРИТИЧНО: Добавляем listener ТОЛЬКО при создании нового контроллера!
                  _tabController.addListener(() {
                    if (!_tabController.indexIsChanging) {
                      // ← КРИТИЧНО: Проверяем флаг пропуска!
                      if (_skipNextTabListener &&
                          _skipNextTabListenerIndex == _tabController.index) {
                        debugPrint(
                            'DealScreen: TabController listener - SKIPPED (filter just applied)');
                        setState(() {
                          _skipNextTabListener = false;
                          _skipNextTabListenerIndex = null;
                          _currentTabIndex = _tabController.index;
                        });
                        return; // ← ВЫХОДИМ БЕЗ ЗАПРОСА!
                      }

                      debugPrint(
                          'DealScreen: TabController listener triggered, new index: ${_tabController.index}');
                      setState(() {
                        _currentTabIndex = _tabController.index;
                        _isFilterLoading = true;
                        _shouldShowLoader = true;
                      });
                      final currentStatusId =
                          _tabTitles[_currentTabIndex]['id'];
                      SectionTabMemory.save(
                        'deals_${_selectedFunnel?.id ?? 0}',
                        '$currentStatusId',
                      );
                      if (_tabScrollController.hasClients) {
                        _scrollToActiveTab();
                      }

                      bool hasActiveFilters = _hasActiveFilters();

                      _dealBloc.add(FetchDeals(
                        currentStatusId,
                        salesFunnelId: _selectedFunnel?.id,
                        query: _lastSearchQuery.isNotEmpty
                            ? _lastSearchQuery
                            : null,
                        managerIds:
                            hasActiveFilters && _selectedManagers.isNotEmpty
                                ? _selectedManagers
                                    .map((manager) => manager.id)
                                    .toList()
                                : null,
                        regionsIds:
                            hasActiveFilters && _selectedRegions.isNotEmpty
                                ? _selectedRegions
                                    .map((region) => region.id)
                                    .toList()
                                : null,
                        regionId: hasActiveFilters ? _selectedState?.id : null,
                        cityIds: hasActiveFilters && _selectedCities.isNotEmpty
                            ? _selectedCities.map((city) => city.id).toList()
                            : null,
                        executorIds: hasActiveFilters &&
                                _selectedExecutors.isNotEmpty
                            ? _selectedExecutors.map((user) => user.id).toList()
                            : null,
                        sources: hasActiveFilters && _selectedSources.isNotEmpty
                            ? _selectedSources
                                .map((source) => source.id)
                                .toList()
                            : null,
                        leadIds: hasActiveFilters && _selectedLeads.isNotEmpty
                            ? _selectedLeads.map((lead) => lead.id).toList()
                            : null,
                        leadStatuses: hasActiveFilters &&
                                _selectedLeadStatusIds.isNotEmpty
                            ? _selectedLeadStatusIds
                            : null,
                        reasonForRefusalIds: hasActiveFilters &&
                                _selectedReasonForRefusalIds.isNotEmpty
                            ? _selectedReasonForRefusalIds
                            : null,
                        statusIds: hasActiveFilters ? currentStatusId : null,
                        fromDate: hasActiveFilters ? _fromDate : null,
                        toDate: hasActiveFilters ? _toDate : null,
                        hasTasks: hasActiveFilters ? _hasTasks : null,
                        withoutNotices:
                            hasActiveFilters ? _withoutNotices : null,
                        overdueNotices:
                            hasActiveFilters ? _overdueNotices : null,
                        daysWithoutActivity:
                            hasActiveFilters ? _daysWithoutActivity : null,
                        directoryValues: hasActiveFilters &&
                                _selectedDirectoryValues.isNotEmpty
                            ? _selectedDirectoryValues
                            : null,
                        names: hasActiveFilters && _selectedDealNames.isNotEmpty
                            ? _selectedDealNames
                                .map((dealName) => dealName.title)
                                .toList()
                            : null,
                        customFieldFilters: hasActiveFilters
                            ? _selectedDealCustomFieldFilters
                            : null,
                      ));

                      debugPrint(
                          'DealScreen: FetchDeals dispatched for statusId: $currentStatusId');
                    }
                  }); // ← Закрываем listener здесь, только для нового контроллера!
                }

                // Установка правильного индекса
                if (pendingIndex != -1) {
                  _tabController.index = pendingIndex;
                  _currentTabIndex = pendingIndex;
                  _pendingStatusNavigationId = null;
                  _appliedTabMemory = true;
                } else if (needNewController) {
                  if (_currentTabIndex < _tabTitles.length &&
                      _currentTabIndex >= 0) {
                    _tabController.index = _currentTabIndex;
                  } else {
                    _tabController.index = 0;
                    _currentTabIndex = 0;
                  }
                } else {
                  int initialIndex = state.dealStatuses.indexWhere(
                      (status) => status.id == widget.initialStatusId);
                  if (initialIndex != -1 && initialIndex != _currentTabIndex) {
                    _tabController.index = initialIndex;
                    _currentTabIndex = initialIndex;
                  } else if (_tabTitles.isNotEmpty) {
                    int safeIndex = _currentTabIndex < _tabTitles.length
                        ? _currentTabIndex
                        : 0;
                    _tabController.index = safeIndex;
                    _currentTabIndex = safeIndex;
                  }
                }

                _applyDealTabMemory();

                // Табы только что пересозданы, их ключи получат context
                // лишь после отрисовки. Иначе после refresh лента остаётся
                // в начале и активный статус не виден.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _scrollToActiveTab();
                });

                if (_skipNextTabListener) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _skipNextTabListener) {
                      setState(() {
                        _skipNextTabListener = false;
                        _skipNextTabListenerIndex = null;
                      });
                    }
                  });
                }

                // Обрабатываем специальные навигации
                if (navigateToEnd) {
                  navigateToEnd = false;
                  Future.delayed(Duration(milliseconds: 100), () {
                    if (mounted && _tabTitles.isNotEmpty) {
                      _tabController.animateTo(_tabTitles.length - 1);
                    }
                  });
                }

                if (navigateAfterDelete && _tabTitles.isNotEmpty) {
                  navigateAfterDelete = false;
                  if (_deletedIndex != null) {
                    int newIndex = _deletedIndex! >= _tabTitles.length
                        ? _tabTitles.length - 1
                        : _deletedIndex!;
                    newIndex = newIndex < 0 ? 0 : newIndex;
                    Future.delayed(Duration(milliseconds: 100), () {
                      if (mounted) {
                        _tabController.animateTo(newIndex);
                        _currentTabIndex = newIndex;
                      }
                    });
                  }
                }

                if (_tabTitles.isNotEmpty && !_hasActiveFilters()) {
                  final activeStatusId = _tabTitles[_currentTabIndex]['id'];
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || _hasActiveFilters()) return;
                    debugPrint(
                        'DealScreen: Initial FetchDeals dispatched for statusId: $activeStatusId');
                    _dealBloc.add(FetchDeals(
                      activeStatusId,
                      salesFunnelId: _selectedFunnel?.id,
                    ));
                  });
                }
              } else {
                // Если табы пустые, создаем пустой контроллер
                if (_tabController.length > 0) {
                  _tabController.dispose();
                }
                _tabController = TabController(length: 0, vsync: this);
                _currentTabIndex = 0;
              }
            });
          }
        } else if (state is DealError) {
          if (state.message.contains(
            AppLocalizations.of(context)!.translate('unauthorized_access'),
          )) {
            await AppLogoutService.logoutAndReset(
              context: context,
              restartApp: false,
            );
          } else {
            // ✅ УБРАНО: Не показываем непереведенный SnackBar с кнопкой "Повторить"
            // Переведенные сообщения показываются в других местах
            if (kDebugMode) {
              debugPrint('DealScreen: Error state - ${state.message}');
            }
          }
        }
      },
      child: BlocBuilder<DealBloc, DealState>(
        builder: (context, state) {
          if (state is DealLoading && _tabTitles.isEmpty) {
            return const Center(
              child: PlayStoreImageLoading(
                size: 80.0,
                duration: Duration(milliseconds: 1000),
              ),
            );
          }
          if (_tabTitles.isEmpty) {
            return Center(
              child: Text(
                AppLocalizations.of(context)!.translate('no_deal_status'),
                style: TextStyle(
                  fontSize: 18,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: context.appColors.textSecondary,
                ),
              ),
            );
          }
          return TabBarView(
            controller: _tabController,
            physics: const AlwaysScrollableScrollPhysics(),
            children: _tabTitles.map((status) {
              return FestiveRefreshIndicator(
                onRefresh: () => _onRefresh(status['id']),
                color: context.appColors.buttonPrimaryBg,
                backgroundColor: context.appColors.surfacePrimary,
                child: DealColumn(
                  key: ValueKey(
                    'deal_column_${status['id']}_$_dealColumnsVersion',
                  ),
                  isDealScreenTutorialCompleted: _isDealScreenTutorialCompleted,
                  statusId: status['id'],
                  title: status['title'],
                  salesFunnelId: _selectedFunnel?.id,
                  refreshVersion: _dealColumnsVersion,
                  onStatusId: (oldStatusId, newStatusId) {
                    if (mounted) {
                      setState(() {
                        _dealColumnsVersion++;
                        _pendingStatusNavigationId = newStatusId;
                      });
                    }

                    _dealBloc.add(
                      FetchDealStatuses(
                        salesFunnelId: _selectedFunnel?.id,
                        forceRefresh: true,
                      ),
                    );

                    final index =
                        _tabTitles.indexWhere((s) => s['id'] == newStatusId);
                    if (index != -1) {
                      _currentTabIndex = index;
                      _tabController.animateTo(index);

                      // Проверяем, есть ли уже данные для этого статуса
                      final currentDealBloc = context.read<DealBloc>();
                      if (currentDealBloc.state is DealDataLoaded) {
                        final currentState =
                            currentDealBloc.state as DealDataLoaded;
                        final hasDealsForStatus = currentState.deals
                            .any((deal) => deal.statusId == newStatusId);

                        // Загружаем только если нет данных для этого статуса
                        if (!hasDealsForStatus) {
                          currentDealBloc.add(FetchDeals(
                            newStatusId,
                            salesFunnelId: _selectedFunnel?.id,
                            query: _lastSearchQuery.isNotEmpty
                                ? _lastSearchQuery
                                : null,
                            managerIds: _selectedManagers.isNotEmpty
                                ? _selectedManagers
                                    .map((manager) => manager.id)
                                    .toList()
                                : null,
                            regionsIds: _selectedRegions.isNotEmpty
                                ? _selectedRegions
                                    .map((region) => region.id)
                                    .toList()
                                : null,
                            regionId: _selectedState?.id,
                            cityIds: _selectedCities.isNotEmpty
                                ? _selectedCities
                                    .map((city) => city.id)
                                    .toList()
                                : null,
                            executorIds: _selectedExecutors.isNotEmpty
                                ? _selectedExecutors
                                    .map((user) => user.id)
                                    .toList()
                                : null,
                            sources: _selectedSources.isNotEmpty
                                ? _selectedSources
                                    .map((source) => source.id)
                                    .toList()
                                : null,
                            leadIds: _selectedLeads.isNotEmpty
                                ? _selectedLeads.map((lead) => lead.id).toList()
                                : null,
                            leadStatuses: _selectedLeadStatusIds.isNotEmpty
                                ? _selectedLeadStatusIds
                                : null,
                            reasonForRefusalIds:
                                _selectedReasonForRefusalIds.isNotEmpty
                                    ? _selectedReasonForRefusalIds
                                    : null,
                            statusIds: _selectedStatuses,
                            fromDate: _fromDate,
                            toDate: _toDate,
                            hasTasks: _hasTasks,
                            withoutNotices: _withoutNotices,
                            overdueNotices: _overdueNotices,
                            daysWithoutActivity: _daysWithoutActivity,
                            directoryValues: _selectedDirectoryValues,
                            names: _selectedDealNames.isNotEmpty
                                ? _selectedDealNames
                                    .map((dealName) => dealName.title)
                                    .toList()
                                : null,
                            customFieldFilters: _selectedDealCustomFieldFilters,
                          ));
                        }
                      } else {
                        // Если нет состояния DealDataLoaded, загружаем данные
                        currentDealBloc.add(FetchDeals(
                          newStatusId,
                          salesFunnelId: _selectedFunnel?.id,
                          query: _lastSearchQuery.isNotEmpty
                              ? _lastSearchQuery
                              : null,
                          managerIds: _selectedManagers.isNotEmpty
                              ? _selectedManagers
                                  .map((manager) => manager.id)
                                  .toList()
                              : null,
                          regionsIds: _selectedRegions.isNotEmpty
                              ? _selectedRegions
                                  .map((region) => region.id)
                                  .toList()
                              : null,
                          regionId: _selectedState?.id,
                          cityIds: _selectedCities.isNotEmpty
                              ? _selectedCities.map((city) => city.id).toList()
                              : null,
                          executorIds: _selectedExecutors.isNotEmpty
                              ? _selectedExecutors
                                  .map((user) => user.id)
                                  .toList()
                              : null,
                          sources: _selectedSources.isNotEmpty
                              ? _selectedSources
                                  .map((source) => source.id)
                                  .toList()
                              : null,
                          leadIds: _selectedLeads.isNotEmpty
                              ? _selectedLeads.map((lead) => lead.id).toList()
                              : null,
                          leadStatuses: _selectedLeadStatusIds.isNotEmpty
                              ? _selectedLeadStatusIds
                              : null,
                          reasonForRefusalIds:
                              _selectedReasonForRefusalIds.isNotEmpty
                                  ? _selectedReasonForRefusalIds
                                  : null,
                          statusIds: _selectedStatuses,
                          fromDate: _fromDate,
                          toDate: _toDate,
                          hasTasks: _hasTasks,
                          withoutNotices: _withoutNotices,
                          overdueNotices: _overdueNotices,
                          daysWithoutActivity: _daysWithoutActivity,
                          directoryValues: _selectedDirectoryValues.isNotEmpty
                              ? _selectedDirectoryValues
                              : null,
                          names: _selectedDealNames.isNotEmpty
                              ? _selectedDealNames
                                  .map((dealName) => dealName.title)
                                  .toList()
                              : null,
                          customFieldFilters: _selectedDealCustomFieldFilters,
                        ));
                      }
                    }
                  },
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  void _scrollToActiveTab() {
    if (_tabKeys.isEmpty ||
        _currentTabIndex < 0 ||
        _currentTabIndex >= _tabKeys.length) {
      return;
    }
    final keyContext = _tabKeys[_currentTabIndex].currentContext;
    if (keyContext != null && _tabScrollController.hasClients) {
      final box = keyContext.findRenderObject() as RenderBox;
      final position =
          box.localToGlobal(Offset.zero, ancestor: context.findRenderObject());
      final tabWidth = box.size.width;
      final screenWidth = MediaQuery.of(context).size.width;

      if (position.dx < 0 || (position.dx + tabWidth) > screenWidth) {
        final maxOffset = _tabScrollController.position.maxScrollExtent;
        final targetOffset = (_tabScrollController.offset +
                position.dx -
                (screenWidth / 2) +
                (tabWidth / 2))
            .clamp(0.0, maxOffset);
        if (targetOffset != _tabScrollController.offset) {
          _tabScrollController.animateTo(
            targetOffset,
            duration: Duration(milliseconds: 100),
            curve: Curves.linear,
          );
        }
      }
    }
  }
}
