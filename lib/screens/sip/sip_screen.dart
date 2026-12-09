import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' hide TextDirection;
import 'dart:ui' as ui show TextDirection;

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/sales_funnel/sales_funnel_bloc.dart';
import 'package:crm_task_manager/bloc/sales_funnel/sales_funnel_event.dart';
import 'package:crm_task_manager/custom_widget/custom_button.dart';
import 'package:crm_task_manager/custom_widget/custom_tasks_tabBar.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:crm_task_manager/utils/phone_seed.dart';
import 'package:crm_task_manager/core/theme/app_theme_controller.dart';
import 'package:crm_task_manager/core/theme/background/app_background_overlay.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:provider/provider.dart';
import 'package:crm_task_manager/models/lead/leadById_model.dart';
import 'package:crm_task_manager/models/lead/lead_model.dart';
import 'package:crm_task_manager/models/page_2/call_center_model.dart';
import 'package:crm_task_manager/models/sales_funnel/sales_funnel_model.dart';
import 'package:crm_task_manager/page_2/call_center/call_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/lead/lead_cache.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_add_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_edit_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/widgets/liquid_pin_key.dart';
import 'package:crm_task_manager/widgets/pin_adaptive_contrast.dart';
import 'package:crm_task_manager/utils/utf16_sanitizer.dart';

import 'sip_service.dart';
import 'sip_state.dart';

part 'models/sip_contact_models.dart';
part 'logic/sip_screen_call_state.dart';
part 'logic/sip_screen_contacts.dart';
part 'logic/sip_screen_dialer.dart';
part 'logic/sip_screen_search.dart';
part 'widgets/sip_call_views.dart';
part 'widgets/sip_glass_widgets.dart';
part 'widgets/sip_history_screen.dart';
part 'widgets/sip_contacts_views.dart';
part 'widgets/sip_journal_search_views.dart';
part 'widgets/sip_main_views.dart';
part 'widgets/sip_settings_sheet.dart';

enum SipScreenInitialTab {
  dial,
  journal,
  contacts,
  search,
}

class SipScreen extends StatefulWidget {
  const SipScreen({
    super.key,
    this.initialTab = SipScreenInitialTab.dial,
    this.autoCallNumber,
    this.autoCallDisplayName,
  });

  final SipScreenInitialTab initialTab;

  /// When set (e.g. call from lead details), dial after the screen is visible.
  /// Starting the INVITE before SipScreen opens races with the mini-overlay/PIN
  /// redirect and can drop the call.
  final String? autoCallNumber;
  final String? autoCallDisplayName;

  @override
  State<SipScreen> createState() => _SipScreenState();
}

class _SipScreenState extends State<SipScreen>
    with SingleTickerProviderStateMixin {
  static final SipService _sipService = SipService();
  static const String _sipPinRequiredAfterCallKey =
      'sip_pin_required_after_call_v1';
  static const String _iosForceQuitWarningPromptedKey =
      'sip_ios_force_quit_warning_prompted_v1';

  SipService get _sipRuntime => _sipService;
  final ApiService _apiService = ApiService();

  final TextEditingController _serverController = TextEditingController();
  final TextEditingController _loginController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _sipIdController = TextEditingController();
  final TextEditingController _journalSearchController =
      TextEditingController();
  final TextEditingController _searchViewController = TextEditingController();
  final TextEditingController _portController = TextEditingController();
  final FocusNode _dialFocusNode = FocusNode();
  final ScrollController _contactsListController = ScrollController();
  final ScrollController _journalListController = ScrollController();

  SipTransportUi _selectedTransport = SipTransportUi.ws;

  int _bottomTabIndex = 0;
  late final AnimationController _pulseController;
  Timer? _callDurationTimer;
  bool _autoCallScheduled = false;
  bool _leadAutoCallPending = false;
  DateTime? _hangupEnabledAfter;
  SipCallUiStatus? _lastObservedCallStatus;
  String? _lastShownSipNoticeKey;
  SipRegistrationUiStatus? _lastObservedRegistrationStatus;
  String? _lastShownRegistrationNoticeKey;
  DateTime? _connectedAt;
  Duration _connectedDuration = Duration.zero;
  bool _contactsEnabled = false;
  bool _contactsLoaded = false;
  bool _isContactsLoading = false;
  bool _contactsPermissionDenied = false;
  List<_SipContactSuggestion> _displayContacts = const [];
  int _contactsTotalCount = 0;
  List<_SipIndexedContact> _indexedContacts = const [];
  List<_SipContactSuggestion> _contactSuggestions = const [];
  List<_SipInlineSuggestion> _dialSuggestions = const [];
  int _dialSuggestionTotalCount = 0;
  bool _showInCallKeypad = false;
  String _inCallDigits = '';
  double _incomingAnswerDrag = 0;
  Timer? _contactSearchDebounce;
  Timer? _serverDialSearchDebounce;
  Timer? _draftSaveDebounce;
  Timer? _journalSearchDebounce;
  bool _suspendDraftAutosave = false;
  bool _isDialPanelCollapsed = false;
  bool _isDialActionsSheetVisible = false;
  bool _dialShouldSelectAllOnToolbar = true;
  EditableTextState? _dialEditableTextState;
  String? _lastDialSelectionKey;
  Timer? _dialToolbarDebounce;
  String _lastDialTextForSuggestions = '';
  final ValueNotifier<int> _dialSuggestionsTick = ValueNotifier(0);
  final Map<int, Offset> _dialPointers = <int, Offset>{};
  double? _dialThreeFingerStartSpan;
  bool _dialThreeFingerFired = false;
  bool _isCreatingCallbackReminder = false;
  String _contactsViewQuery = '';
  _SipContactsTabSource _contactsTabSource = _SipContactsTabSource.contacts;
  String _searchViewQuery = '';
  double? _liquidNavDragIndex;
  bool _isLiquidNavPressed = false;
  bool _leadSearchEnabled = false;
  bool _isLeadCountLoading = false;
  int _leadTotalCount = 0;
  bool _isRefreshingContactsTabState = false;
  bool _allowRoutePop = false;
  bool _backNavigationInProgress = false;
  bool _isLeadSearchLoading = false;
  List<Lead> _searchLeadResults = const [];
  bool _isContactsLeadLoading = false;
  bool _isContactsLeadLoadingMore = false;
  List<Lead> _contactsLeadResults = const [];
  int _contactsLeadCurrentPage = 0;
  bool _contactsLeadHasMore = true;
  Timer? _leadSearchDebounce;
  Timer? _unifiedSearchDebounce;
  Timer? _contactsLeadSearchDebounce;
  Timer? _contactsIndexOverlayTimer;
  Timer? _journalDateRailOverlayTimer;
  int _unifiedSearchRequestId = 0;
  int _contactsLeadRequestId = 0;
  int _dialSuggestionRequestId = 0;
  _SipSearchSource _searchSource = _SipSearchSource.calls;
  List<SipCallLogEntry> _unifiedCallResults = const [];
  bool _isUnifiedCallSearchLoading = false;
  bool _isUnifiedCallSearchLoadingMore = false;
  int _unifiedCallSearchPage = 0;
  bool _unifiedCallSearchHasMore = true;
  bool _isUnifiedLeadSearchLoadingMore = false;
  int _unifiedLeadSearchPage = 0;
  bool _unifiedLeadSearchHasMore = true;
  String? _expandedCallLogId;
  String _journalSearchQuery = '';
  String? _contactsIndexOverlayLetter;
  double? _contactsIndexOverlayTop;
  String? _journalDateRailLabel;
  double? _journalDateRailTop;
  final PinAdaptiveContrastController _adaptiveContrast =
      PinAdaptiveContrastController();

  static const List<Map<String, String>> _dialPadItems = [
    {'key': '1', 'letters': ''},
    {'key': '2', 'letters': 'АБВГ\nABC'},
    {'key': '3', 'letters': 'ДЕЖЗ\nDEF'},
    {'key': '4', 'letters': 'ИЙКЛ\nGHI'},
    {'key': '5', 'letters': 'МНОП\nJKL'},
    {'key': '6', 'letters': 'РСТУ\nMNO'},
    {'key': '7', 'letters': 'ФХЦЧ\nPQRS'},
    {'key': '8', 'letters': 'ШЩЪЫ\nTUV'},
    {'key': '9', 'letters': 'ЬЭЮЯ\nWXYZ'},
    {'key': '*', 'letters': ''},
    {'key': '0', 'letters': '+'},
    {'key': '#', 'letters': ''},
  ];

  void _updateView(VoidCallback action) {
    if (!mounted) return;
    setState(action);
  }

  void _expandDialPanel() {
    if (!_isDialPanelCollapsed) return;
    _updateView(() {
      _isDialPanelCollapsed = false;
    });
  }

  bool _shouldShowSipStatusBanner(SipUiState state) {
    if (state.callStatus == SipCallUiStatus.incoming) {
      return true;
    }
    if (state.registrationStatus == SipRegistrationUiStatus.registered) {
      return false;
    }
    return _sipService.wantsSipConnection;
  }

  Future<void> _handleBackNavigation() async {
    if (_backNavigationInProgress || !mounted) return;
    _backNavigationInProgress = true;
    try {
      final isActiveCall = _isActiveCallState(_sipService.state.callStatus) ||
          _leadAutoCallPending;
      if (isActiveCall) {
        await _minimizeActiveCallAndReturnToCrm();
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final requiresPin = prefs.getBool(_sipPinRequiredAfterCallKey) ?? false;
      final isColdCallRoute =
          ModalRoute.of(context)?.settings.name == '/sip_call_only';
      if (requiresPin || isColdCallRoute) {
        await prefs.remove(_sipPinRequiredAfterCallKey);
        _sipService.forcePinPrompt();
        if (!mounted) return;
        await Navigator.of(context).pushNamedAndRemoveUntil(
          '/pin_screen',
          (route) => false,
        );
        return;
      }

      if (!mounted) return;
      _popSipScreenRoute();
    } finally {
      _backNavigationInProgress = false;
    }
  }

  Future<void> _minimizeActiveCallAndReturnToCrm() async {
    _sipService.setCallUiMinimizedByUser(true);
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final requiresPin = prefs.getBool(_sipPinRequiredAfterCallKey) ?? false;
    final isColdCallRoute =
        ModalRoute.of(context)?.settings.name == '/sip_call_only';

    if (requiresPin || isColdCallRoute) {
      _sipService.forcePinPrompt();
      if (!mounted) return;
      await Navigator.of(context).pushNamedAndRemoveUntil(
        '/pin_screen',
        (route) => false,
      );
      return;
    }

    final route = ModalRoute.of(context);
    final isRootCallRoute = route == null ||
        route.isFirst ||
        route.settings.name == '/sip_call_only';
    if (isRootCallRoute) {
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
      return;
    }

    _popSipScreenRoute();
  }

  Future<void> _checkAndRedirectToPinIfCallEnded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final requiresPin = prefs.getBool(_sipPinRequiredAfterCallKey) ?? false;
      final isColdCallRoute =
          ModalRoute.of(context)?.settings.name == '/sip_call_only';
      if (!requiresPin && !isColdCallRoute) return;

      final isActive = _isActiveCallState(_sipService.state.callStatus) ||
          _leadAutoCallPending;
      if (isActive) return;

      await prefs.remove(_sipPinRequiredAfterCallKey);
      _sipService.forcePinPrompt();
      if (!mounted) return;

      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;

      await Navigator.of(context).pushNamedAndRemoveUntil(
        '/pin_screen',
        (route) => false,
      );
    } catch (_) {}
  }

  void _popSipScreenRoute() {
    setState(() => _allowRoutePop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    });
  }

  bool get _hasContactsTab => true;

  void _ensureValidBottomTabIndex() {
    if (_hasContactsTab || _bottomTabIndex != 2) return;
    _bottomTabIndex = 1;
  }

  int _resolveTabViewIndex(Key? key) {
    return switch (key) {
      const ValueKey('dial') => 0,
      const ValueKey('journal') ||
      const ValueKey('journal_loading') ||
      const ValueKey('journal_empty') =>
        1,
      const ValueKey('contacts') => 2,
      const ValueKey('search') => 3,
      _ => _bottomTabIndex,
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _adaptiveContrast.syncWithContext(
      context,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _bottomTabIndex = switch (widget.initialTab) {
      SipScreenInitialTab.dial => 0,
      SipScreenInitialTab.journal => 1,
      SipScreenInitialTab.contacts => 2,
      SipScreenInitialTab.search => 3,
    };
    _sipService.setSipScreenVisible(true);
    _serverController.addListener(_handleDraftChanged);
    _loginController.addListener(_handleDraftChanged);
    _passwordController.addListener(_handleDraftChanged);
    _portController.addListener(_handleDraftChanged);
    _sipIdController.addListener(_handleDialChanged);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    final autoNumber = widget.autoCallNumber?.trim() ?? '';
    if (autoNumber.isNotEmpty) {
      // Show the call UI immediately — never flash the dial pad for lead dials.
      _leadAutoCallPending = true;
      _hangupEnabledAfter =
          DateTime.now().add(const Duration(milliseconds: 2000));
    }
    if (!AppThemeController.instance.isInitialized) {
      unawaited(AppThemeController.instance.initialize().then((_) {
        if (mounted) setState(() {});
      }));
    }
    _initializeSip();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkAndRedirectToPinIfCallEnded();
      }
    });
  }

  Future<void> _startAutoCallIfNeeded() async {
    final number = widget.autoCallNumber?.trim() ?? '';
    if (number.isEmpty || _autoCallScheduled || !mounted) return;
    _autoCallScheduled = true;
    if (_sipService.state.registrationStatus !=
        SipRegistrationUiStatus.registered) {
      if (mounted) {
        setState(() => _leadAutoCallPending = false);
      }
      return;
    }
    final status = _sipService.state.callStatus;
    if (status == SipCallUiStatus.calling ||
        status == SipCallUiStatus.ringing ||
        status == SipCallUiStatus.inCall ||
        status == SipCallUiStatus.incoming) {
      if (mounted) {
        setState(() => _leadAutoCallPending = false);
      }
      return;
    }
    // Let the bottom-sheet tap finish before the hangup control exists.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _hangupEnabledAfter =
        DateTime.now().add(const Duration(milliseconds: 1500));
    await _sipService.makeCallTo(
      number,
      displayName: widget.autoCallDisplayName,
    );
    if (mounted && _isActiveCallState(_sipService.state.callStatus)) {
      setState(() => _leadAutoCallPending = false);
    }
  }

  Future<void> _requestHangup() async {
    final armedAfter = _hangupEnabledAfter;
    if (armedAfter != null && DateTime.now().isBefore(armedAfter)) {
      debugPrint(
        'SipScreen hangup ignored -> opening gesture guard active',
      );
      return;
    }
    await _sipService.hangup();
  }

  bool get _isHangupGestureGuarded {
    final armedAfter = _hangupEnabledAfter;
    return armedAfter != null && DateTime.now().isBefore(armedAfter);
  }

  Future<void> _initializeSip() async {
    try {
      await _sipService.initialize().timeout(const Duration(seconds: 8));
      // Start the lead call as soon as SIP is ready — do not wait for contacts.
      unawaited(_startAutoCallIfNeeded());
      await _sipService
          .prepareSipRuntimePermissions()
          .timeout(const Duration(seconds: 5));
      await Future.wait([
        _loadSearchCapabilities(),
        _loadContactsConfiguration(),
      ]).timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('SipScreen initialization timeout/error: $error');
      // The dialer must remain usable even when call history or native setup
      // is temporarily unavailable. Those parts retry independently.
    }
    final state = _sipService.state;

    _suspendDraftAutosave = true;
    _serverController.text = state.server;
    _loginController.text = state.login;
    _passwordController.text = state.password;
    // The dialed number is transient UI state. Older builds stored it in
    // `sipId`, which made the last number reappear after reopening telephony.
    _sipIdController.clear();
    unawaited(_sipService.clearSavedDialTarget());
    _portController.text = state.port.toString();
    _selectedTransport = state.transport;
    _suspendDraftAutosave = false;

    if (mounted) {
      _ensureValidBottomTabIndex();
      _refreshContactSuggestions();
      if (_contactsPermissionDenied || _leadSearchEnabled) {
        unawaited(_loadContactsLeadResults(reset: true));
      }
      setState(() {});
    }
  }

  @override
  void dispose() {
    _sipService.setSipScreenVisible(false);
    _callDurationTimer?.cancel();
    _contactSearchDebounce?.cancel();
    _serverDialSearchDebounce?.cancel();
    _draftSaveDebounce?.cancel();
    _journalSearchDebounce?.cancel();
    _dialToolbarDebounce?.cancel();
    _leadSearchDebounce?.cancel();
    _unifiedSearchDebounce?.cancel();
    _contactsLeadSearchDebounce?.cancel();
    _contactsIndexOverlayTimer?.cancel();
    _journalDateRailOverlayTimer?.cancel();
    _pulseController.dispose();
    _sipIdController.removeListener(_handleDialChanged);
    _serverController.removeListener(_handleDraftChanged);
    _loginController.removeListener(_handleDraftChanged);
    _passwordController.removeListener(_handleDraftChanged);
    _portController.removeListener(_handleDraftChanged);
    _serverController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    _dialSuggestionsTick.dispose();
    _sipIdController.dispose();
    _journalSearchController.dispose();
    _searchViewController.dispose();
    _portController.dispose();
    _dialFocusNode.dispose();
    _contactsListController.dispose();
    _journalListController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _allowRoutePop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBackNavigation());
        }
      },
      child: AnimatedBuilder(
        animation: _sipService,
        builder: (context, child) {
          final themeController = context.watch<AppThemeController>();
          final hasWallpaper = themeController.hasCustomWallpaper ||
              themeController.backgroundPreset != AppBackgroundPreset.none;
          if (!_sipService.isConfigLoaded) {
            return Scaffold(
              backgroundColor: hasWallpaper
                  ? Colors.transparent
                  : context.appColors.backgroundPrimary,
              body: _TelephonyBackground(
                child: const Center(
                  child: CircularProgressIndicator.adaptive(),
                ),
              ),
            );
          }

          final state = _sipService.state;
          final isActiveCall = _isActiveCallState(state.callStatus) ||
              _leadAutoCallPending;
          final visibleBottomTabIndex =
              _hasContactsTab || _bottomTabIndex != 2 ? _bottomTabIndex : 1;

          _syncCallEffects(state);
          _syncSipNotifications(state);

          if (!_hasCredentials(state)) {
            return _buildAuthorizationView(context, state);
          }

          return Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: hasWallpaper
                ? Colors.transparent
                : context.appColors.backgroundPrimary,
            body: _TelephonyBackground(
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: isActiveCall
                        ? _activeCallView(context, state)
                        : Column(
                            children: [
                              _buildTopBar(context, state),
                              if (_shouldShowSipStatusBanner(state))
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: _statusBanner(context, state),
                                ),
                              Expanded(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 360),
                                  reverseDuration:
                                      const Duration(milliseconds: 280),
                                  switchInCurve: Curves.easeOutQuart,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    final childIndex =
                                        _resolveTabViewIndex(child.key);
                                    final slidesFromLeft =
                                        childIndex < visibleBottomTabIndex;
                                    final slideAnimation = Tween<Offset>(
                                      begin: Offset(
                                        slidesFromLeft ? -0.035 : 0.035,
                                        0,
                                      ),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: animation,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    );

                                    final fadeAnimation = CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeOut,
                                    );

                                    return FadeTransition(
                                      opacity: fadeAnimation,
                                      child: SlideTransition(
                                        position: slideAnimation,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: switch (visibleBottomTabIndex) {
                                    0 => _dialPadView(context, state),
                                    2 when _hasContactsTab => _contactsView(
                                        context,
                                      ),
                                    3 => _searchView(context, state),
                                    _ => _journalView(context, state),
                                  },
                                ),
                              ),
                              _bottomSwitcher(context),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
