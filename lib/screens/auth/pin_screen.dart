import 'dart:async';
import 'dart:io';
// import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crm_task_manager/core/festive/festive.dart';
import 'package:crm_task_manager/core/festive/festive_decor.dart';
import 'package:crm_task_manager/core/festive/santa_hat.dart';
import 'package:crm_task_manager/app/analytics/clarity_host.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/api/service/firebase/firebase_api.dart';
import 'package:crm_task_manager/api/service/device/biometric_service.dart';
import 'package:crm_task_manager/app/app_feature_flags.dart';
import 'package:crm_task_manager/core/theme/app_theme_controller.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/auth/forgot_pin.dart';
import 'package:crm_task_manager/screens/home_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/services/dashboard_prefetch_service.dart';
import 'package:crm_task_manager/screens/sip/sip_screen.dart';
import 'package:crm_task_manager/screens/sip/sip_service.dart';
import 'package:crm_task_manager/services/app_logout_service.dart';
import 'package:crm_task_manager/screens/sip/sip_state.dart';
import 'package:crm_task_manager/services/chat_unread_counter_service.dart';
import 'package:crm_task_manager/widgets/adaptive_pin_layout.dart';
import 'package:crm_task_manager/widgets/app_fade_page_route.dart';
import 'package:crm_task_manager/widgets/biometric_dialogs.dart';
import 'package:crm_task_manager/widgets/liquid_pin_key.dart';
import 'package:crm_task_manager/widgets/pin_adaptive_contrast.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vibration/vibration.dart';

import 'package:crm_task_manager/widgets/app_update_gate.dart';

class PinScreen extends StatefulWidget {
  final RemoteMessage? initialMessage;

  const PinScreen({
    super.key,
    this.initialMessage,
  });

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> with TickerProviderStateMixin {
  static const String _sipPinRequiredAfterCallKey =
      'sip_pin_required_after_call_v1';
  String _pin = '';
  bool _isWrongPin = false;
  late AnimationController _animationController;
  late Animation<double> _shakeAnimation;
  late AnimationController _introController;
  late Animation<double> _introScale;
  late Animation<double> _introFade;
  final BiometricService _biometricService = BiometricService();
  BiometricAvailability? _biometricAvailability;
  bool _isBiometricEnabled = false;
  String _userNameProfile = '';
  bool _isInitialized = false;
  bool _isPinVerified = false; // ✅ НОВОЕ: Флаг верификации PIN
  bool _isPinChecking = false;
  // Тема уже загружена в main(), поэтому сразу знаем, показывать ли интро.
  bool _showIntro = AppThemeController.instance.loginIntroAnimationEnabled;
  bool _didNavigateToSipCall = false;
  final PinAdaptiveContrastController _adaptiveContrast =
      PinAdaptiveContrastController();

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    // Короткая анимация логотипа shamCRM перед PIN.
    // Раньше зумился только фон, и при «без фона» интро было пустым.
    _introController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );
    _introScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _introController, curve: Curves.easeOutCubic),
    );
    _introFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _introController, curve: Curves.easeOut),
    );

    _shakeAnimation = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticIn),
    );

    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _animationController.reset();
      }
    });

    // Face ID / PIN must finish first. Do not show the update dialog here.
    AppUpdateGate.setHomeVisible(false);
    if (SipService().isPinPromptForced) {
      _showIntro = false;
    }
    _startIntroAndInitialize();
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

  Future<void> _startIntroAndInitialize() async {
    final sipService = SipService();
    // If an incoming or ongoing call is present, immediately bypass PIN to open call UI.
    await _maybeBypassPinForActiveCall();
    if (_didNavigateToSipCall || !mounted) return;

    final introEnabled = !sipService.isPinPromptForced &&
        AppThemeController.instance.loginIntroAnimationEnabled;
    try {
      final initFuture = _initializeMinimal();

      if (introEnabled) {
        await _introController.forward();
        if (!mounted) return;
        // Короткая пауза, чтобы логотип успели увидеть.
        await Future.delayed(const Duration(milliseconds: 500));
      }

      if (!mounted) return;
      setState(() {
        _showIntro = false;
      });

      await initFuture;

      if (_didNavigateToSipCall || !mounted) return;
      await _loadBiometricSetting();
      await _initBiometrics();
    } catch (e) {
      debugPrint('PinScreen: intro init error: $e');
      if (mounted) {
        setState(() {
          _showIntro = false;
        });
      }
      await _initializeMinimal();
      if (_didNavigateToSipCall || !mounted) return;
      await _loadBiometricSetting();
      await _initBiometrics();
    }
  }

  // ==========================================================================
  // МИНИМАЛЬНАЯ ИНИЦИАЛИЗАЦИЯ
  // ==========================================================================

  Future<void> _initializeMinimal() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      // Обновление показываем уже после PIN / Face ID, на Home.
      // Если открыть модалку здесь, Face ID её сразу снимет вместе с PIN.

      // ШАГ 1: Инициализация FirebaseApi
      await _initializeFirebaseApi();

      // ШАГ 2: Загрузка базовой информации (из кэша - быстро)
      await _loadUserBasicInfo();

      // ШАГ 2.1: has_ai_integration для кнопки генерации в чате.
      unawaited(_fetchUserData());

      // ШАГ 3: Проверка PIN
      await _checkSavedPin();

      // Активный звонок проверяем в фоне, чтобы Face ID не ждал SIP.
      unawaited(_maybeBypassPinForActiveCall());
    } catch (e) {
      if (mounted) {
        _showErrorDialog(
          AppLocalizations.of(context)?.translate('initialization_error') ??
              'Ошибка инициализации',
          e.toString(),
        );
      }
    }
  }

  // ==========================================================================
  // ЗАГРУЗКА БАЗОВОЙ ИНФОРМАЦИИ
  // ==========================================================================

  Future<void> _fetchUserData() async {
    try {
      if (!mounted) return;
      await context.read<ApiService>().fetchAndCacheUserData();
    } catch (e) {
      debugPrint('PinScreen: Ошибка загрузки get-user-data: $e');
    }
  }

  Future<void> _loadUserBasicInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();

      String? savedUserName = prefs.getString('userName');
      String? savedUserNameProfile = prefs.getString('userNameProfile');
      if (mounted) {
        final fallbackUser =
            AppLocalizations.of(context)?.translate('user') ?? 'Пользователь';
        setState(() {
          _userNameProfile =
              savedUserNameProfile ?? savedUserName ?? fallbackUser;
        });
      }
    } catch (e) {
      //print('PinScreen: Ошибка загрузки базовой информации: $e');
    }
  }

  // ==========================================================================
  // FIREBASE
  // ==========================================================================

  Future<void> _initializeFirebaseApi() async {
    try {
      if (Firebase.apps.isEmpty) {
        return;
      }

      try {
        Firebase.app();
      } catch (e) {
        return;
      }

      // Повторный вход с уже сохранённым PIN не открывает PinSetup.
      // Токен всё равно уходит на сервер текущей сессии.
      unawaited(FirebaseApi().syncCurrentTokenWithServer());
    } catch (e) {
      debugPrint('PinScreen: FirebaseApi init skipped: $e');
    }
  }

  // ==========================================================================
  // PIN И БИОМЕТРИЯ
  // ==========================================================================

  Future<void> _checkSavedPin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPin = prefs.getString('user_pin');

      if (savedPin == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/pin_setup');
        }
      }
    } catch (e) {
      //print('PinScreen: Ошибка проверки PIN: $e');
    }
  }

  Future<void> _maybeBypassPinForActiveCall() async {
    final shouldBypassPin = await _shouldBypassPinForActiveSipCall().timeout(
      const Duration(seconds: 4),
      onTimeout: () => false,
    );
    if (!shouldBypassPin || !mounted || _isPinVerified) return;
    await _markPinRequiredAfterSipCall();
    _didNavigateToSipCall = true;
    _navigateToSipCallOnly();
  }

  Future<bool> _shouldBypassPinForActiveSipCall() async {
    if (!sipEnabled) return false;
    final sipService = SipService();
    if (sipService.isPinPromptForced) {
      return false;
    }
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await sipService.syncNativeStateForDiagnostics();
        final status = sipService.state.callStatus;
        if (status == SipCallUiStatus.incoming ||
            status == SipCallUiStatus.calling ||
            status == SipCallUiStatus.ringing ||
            status == SipCallUiStatus.inCall) {
          return true;
        }
      }
      await sipService.initialize();
      final status = sipService.state.callStatus;
      return status == SipCallUiStatus.incoming ||
          status == SipCallUiStatus.calling ||
          status == SipCallUiStatus.ringing ||
          status == SipCallUiStatus.inCall;
    } catch (_) {
      return false;
    }
  }

  Future<void> _markPinRequiredAfterSipCall() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sipPinRequiredAfterCallKey, true);
    } catch (_) {}
  }

  Future<void> _loadBiometricSetting() async {
    try {
      final isEnabled = await _biometricService.isBiometricEnabled();
      final availability = await _biometricService.getAvailability();
      if (!mounted) return;

      setState(() {
        _biometricAvailability = availability;
        _isBiometricEnabled = isEnabled && availability.hasAnyBiometric;
      });
    } catch (e) {
      //print('PinScreen: Ошибка загрузки настройки биометрии: $e');
    }
  }

  Future<void> _initBiometrics() async {
    if (_showIntro) {
      return;
    }
    try {
      // Check if biometric auth is enabled in settings
      if (!_isBiometricEnabled) {
        return; // Biometric auth is disabled, don't show/trigger it
      }

      final availability =
          _biometricAvailability ?? await _biometricService.getAvailability();
      _biometricAvailability = availability;

      if (availability.hasAnyBiometric) {
        _authenticate();
      }
    } catch (e) {
      //print('PinScreen: Неожиданная ошибка биометрии: $e');
    }
  }

  Future<void> _authenticate() async {
    if (_isPinChecking || _isPinVerified) return;

    try {
      final localizations = AppLocalizations.of(context);
      if (localizations == null) return;

      final availability =
          _biometricAvailability ?? await _biometricService.getAvailability();
      if (!mounted || !availability.hasAnyBiometric) return;

      // Face ID / отпечаток используют тот же визуальный статус, что и PIN:
      // четыре заполненные точки идут волной, пока система проверяет личность.
      setState(() => _isPinChecking = true);
      final bool didAuthenticate = await _biometricService.authenticate(
        reason: localizations.translate('confirm_identity'),
      );

      if (didAuthenticate && mounted) {
        _enterApp();
      } else if (mounted) {
        _triggerErrorEffect();
      }
    } catch (e) {
      debugPrint('PinScreen: biometric authentication failed: $e');
      if (mounted) {
        _triggerErrorEffect();
      }
    }
  }

  // ==========================================================================
  // НАВИГАЦИЯ
  // ==========================================================================

  void _navigateToHome() {
    if (!mounted) return;

    if (!_isPinVerified) {
      debugPrint('PinScreen: PIN не верифицирован, отменяем навигацию');
      return;
    }

    debugPrint('PinScreen: PIN верифицирован, плавный переход на HomeScreen');
    unawaited(ChatUnreadCounterService.instance.initialize());
    unawaited(_fetchUserData());

    // Pre-warm analytics cache while the fade transition plays so that charts
    // have data ready by the time DashboardScreen renders.
    unawaited(DashboardPrefetchService.prefetchAnalyticsData());

    Navigator.of(context).pushAndRemoveUntil(
      AppFadePageRoute<void>(
        settings: RouteSettings(
          name: '/home',
          arguments: {'initialMessage': widget.initialMessage},
        ),
        builder: (_) => const HomeScreen(),
        duration: const Duration(milliseconds: 380),
      ),
      (_) => false,
    );
  }

  void _navigateToSipCallOnly() {
    if (!sipEnabled || !mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const SipScreen(),
          settings: const RouteSettings(name: '/sip_call_only'),
        ),
        (route) => false,
      );
    });
  }

  // ==========================================================================
  // ОБРАБОТКА PIN
  // ==========================================================================

  void _onNumberPressed(String number) async {
    if (_isPinChecking) return;

    if (_pin.length < 4) {
      setState(() {
        _pin += number;
      });

      try {
        if (await Vibration.hasVibrator()) {
          Vibration.vibrate(duration: 50);
        }
      } catch (e) {
        debugPrint('PinScreen: vibration error on press: $e');
      }

      if (!mounted || _pin.length != 4) return;

      setState(() => _isPinChecking = true);
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedPin = prefs.getString('user_pin');

        if (_pin == savedPin) {
          debugPrint('PinScreen: PIN корректен');
          unawaited(attachClaritySession());

          if (mounted) {
            _enterApp();
          }
        } else {
          debugPrint('PinScreen: PIN некорректен');
          if (mounted) {
            _triggerErrorEffect();
          }
        }
      } finally {
        if (mounted && !_isPinVerified) {
          setState(() => _isPinChecking = false);
        }
      }
    }
  }

  void _enterApp() {
    if (!mounted) return;
    final api = context.read<ApiService>();
    setState(() {
      _isPinVerified = true;
    });
    final sipService = SipService();
    sipService.clearForcedPinPrompt();
    unawaited(SharedPreferences.getInstance().then((prefs) {
      prefs.remove(_sipPinRequiredAfterCallKey);
    }));
    // Блокировку аккаунта проверяем уже после открытия главной.
    // Сеть больше не стоит между правильным PIN и экраном.
    unawaited(_logoutIfAccountBlocked(api));
    _navigateToHome();
  }

  Future<void> _logoutIfAccountBlocked(ApiService api) async {
    final hasAccess = await _checkAccountAccess(api);
    if (hasAccess) return;

    debugPrint('PinScreen: ⛔ Аккаунт пользователя заблокирован');
    if (mounted) {
      _showBlockedAccountSnackBar();
    }
    await AppLogoutService.logoutAndReset(
      context: ApiService.navigatorKey.currentContext,
      restartApp: false,
      navigateToAuth: true,
      notifyServer: false,
    );
  }

  Future<bool> _checkAccountAccess(ApiService api) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = int.tryParse(
        prefs.getString('userID') ?? prefs.getString('user_id') ?? '',
      );

      if (userId == null) {
        debugPrint('PinScreen: Не удалось определить user_id для проверки');
        return true;
      }

      return api.checkUserAccess(userId);
    } catch (e) {
      debugPrint('PinScreen: Ошибка проверки доступа: $e');
      return true;
    }
  }

  void _showBlockedAccountSnackBar() {
    final colors = context.appColors;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          elevation: 8,
          backgroundColor: Colors.transparent,
          padding: EdgeInsets.zero,
          duration: const Duration(minutes: 1),
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colors.surfacePrimary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.error.withValues(alpha: 0.26),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    color: colors.error,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      children: [
                        const TextSpan(
                          text:
                              'Ваш аккаунт заблокирован. Пожалуйста, обратитесь к тех поддержке ',
                        ),
                        TextSpan(
                          text: '@shamcrm_uz',
                          style: TextStyle(
                            color: colors.buttonPrimaryBg,
                            fontWeight: FontWeight.w800,
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = _openSupportTelegram,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  Future<void> _openSupportTelegram() async {
    const username = 'shamcrm_uz';
    final telegramUri = Uri.parse('tg://resolve?domain=$username');
    final webUri = Uri.parse('https://t.me/$username');

    final openedTelegram = await launchUrl(
      telegramUri,
      mode: LaunchMode.externalApplication,
    );

    if (!openedTelegram) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  void _triggerErrorEffect() async {
    try {
      if (await Vibration.hasVibrator()) {
        Vibration.vibrate(duration: 200);
      }
    } catch (e) {
      debugPrint('PinScreen: vibration error on mismatch: $e');
    }

    if (!mounted) return;

    setState(() {
      _isWrongPin = true;
      _pin = '';
      _isPinChecking = false;
    });

    _animationController.forward();

    await Future.delayed(const Duration(milliseconds: 200));
    if (mounted) {
      setState(() {
        _isWrongPin = false;
      });
    }
  }

  void _onDelete() {
    if (_isPinChecking) return;

    if (_pin.isNotEmpty) {
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
        _isWrongPin = false;
      });
    }
  }

  Future<void> _onExitPressed() async {
    await AppLogoutService.logoutAndReset(
      context: context,
      restartApp: false,
      navigateToAuth: false,
      exitApp: true,
    );
  }

  // ==========================================================================
  // ДИАЛОГИ
  // ==========================================================================

  void _showErrorDialog(String title, String message) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              SystemNavigator.pop();
            },
            child: Text(
              AppLocalizations.of(context)?.translate('close_app') ??
                  'Закрыть приложение',
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() {
                _isInitialized = false;
              });
              _initializeMinimal();
            },
            child: Text(
              AppLocalizations.of(context)?.translate('retry_dialog') ??
                  'Повторить',
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // ВСПОМОГАТЕЛЬНЫЕ МЕТОДЫ
  // ==========================================================================

  String getGreetingMessage() {
    final hour = DateTime.now().hour;
    final localizations = AppLocalizations.of(context);
    if (localizations == null) return 'Добро пожаловать!';

    if (hour >= 5 && hour < 11) {
      return '${localizations.translate('greeting_morning')}, $_userNameProfile!';
    } else if (hour >= 11 && hour < 18) {
      return '${localizations.translate('greeting_day')}, $_userNameProfile!';
    } else if (hour >= 18 && hour < 22) {
      return '${localizations.translate('greeting_evening')}, $_userNameProfile!';
    } else {
      return '${localizations.translate('greeting_night')}, $_userNameProfile!';
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _introController.dispose();
    super.dispose();
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final textStyles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final adaptivePalette = _adaptiveContrast.resolve(
      context,
      isDark: isDark,
    );
    final pinForeground =
        adaptivePalette.foregroundFor(adaptivePalette.headerLuminance);
    final pinSecondary =
        adaptivePalette.secondaryFor(adaptivePalette.headerLuminance);
    final pinAccent =
        adaptivePalette.accentFor(adaptivePalette.headerLuminance);
    final keypadForeground =
        adaptivePalette.foregroundFor(adaptivePalette.keypadLuminance);
    final actionForeground =
        adaptivePalette.foregroundFor(adaptivePalette.bottomLuminance);
    final keypadShadows =
        adaptivePalette.shadowsFor(adaptivePalette.keypadLuminance);
    final actionShadows =
        adaptivePalette.shadowsFor(adaptivePalette.bottomLuminance);
    final pinTextShadows =
        adaptivePalette.shadowsFor(adaptivePalette.headerLuminance);
    final headerOnDarkBackground =
        adaptivePalette.isDarkBackground(adaptivePalette.headerLuminance);
    final keypadOnDarkBackground =
        adaptivePalette.isDarkBackground(adaptivePalette.keypadLuminance);
    final pinErrorColor = headerOnDarkBackground
        ? const Color(0xFFFFB4AB)
        : const Color(0xFFB3261E);
    final pinLogo = Image.asset(
      'assets/icons/playstore.png',
      fit: BoxFit.contain,
    );

    if (localizations == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: const SizedBox.expand(),
      );
    }

    if (_showIntro) {
      // Фон не трогаем: его уже рисует MaterialApp.
      // Здесь только логотип shamCRM — это как раз то, что включает
      // переключатель «Анимация входа» в Оформлении.
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: AnimatedBuilder(
            animation: _introController,
            builder: (context, child) {
              return Opacity(
                opacity: _introFade.value,
                child: Transform.scale(
                  scale: _introScale.value,
                  child: child,
                ),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: headerOnDarkBackground
                      ? ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            Colors.white,
                            BlendMode.srcIn,
                          ),
                          child: pinLogo,
                        )
                      : pinLogo,
                ),
                const SizedBox(height: 16),
                Text(
                  'shamCRM',
                  style: textStyles.titleLg.copyWith(
                    color: pinForeground,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    shadows: pinTextShadows,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  localizations.translate('loading'),
                  style: textStyles.bodyMd.copyWith(
                    color: pinSecondary,
                    shadows: pinTextShadows,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (Festive.enabled)
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              left: 0,
              right: 0,
              child: const FestiveGarland(),
            ),
          // Parent MaterialApp already draws the wallpaper; keep PIN chrome
          // transparent so the solid blue scaffold never flashes underneath.
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
              child: AdaptivePinContent(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 460),
                  padding: const EdgeInsets.fromLTRB(4, 20, 4, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: const Offset(0, 6),
                        child: SizedBox(
                          width: 150,
                          height: 150,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: headerOnDarkBackground
                                    ? ColorFiltered(
                                        colorFilter: const ColorFilter.mode(
                                          Colors.white,
                                          BlendMode.srcIn,
                                        ),
                                        child: pinLogo,
                                      )
                                    : pinLogo,
                              ),
                              if (Festive.enabled)
                                const Positioned(
                                  top: -6,
                                  right: 4,
                                  child: SantaHat(width: 68, angle: 0.28),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        getGreetingMessage(),
                        style: textStyles.titleLg.copyWith(
                          fontFamily: 'SF Pro Display',
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: pinForeground,
                          shadows: pinTextShadows,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isWrongPin
                            ? localizations.translate('wrong_pin')
                            : localizations.translate('enter_pin'),
                        style: textStyles.bodyMd.copyWith(
                          fontFamily: 'SF Pro Display',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _isWrongPin ? pinErrorColor : pinSecondary,
                          shadows: pinTextShadows,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      AnimatedBuilder(
                        animation: _shakeAnimation,
                        builder: (context, child) {
                          return Transform.translate(
                            offset: Offset(
                                _isWrongPin ? _shakeAnimation.value : 0, 0),
                            child: PinProgressDots(
                              filledCount: _pin.length,
                              isLoading: _isPinChecking,
                              isError: _isWrongPin,
                              activeColor: pinAccent,
                              inactiveColor:
                                  pinForeground.withValues(alpha: 0.24),
                              errorColor: pinErrorColor,
                              size: 12,
                              spacing: 8,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      AdaptivePinKeypad(
                        children: [
                          for (var i = 1; i <= 9; i++)
                            LiquidPinKey(
                              digit: i.toString(),
                              onPressed: () => _onNumberPressed(i.toString()),
                              textColor: keypadForeground,
                              isDarkBackground: keypadOnDarkBackground,
                            ),
                          _PinPlainAction(
                            onPressed: _onExitPressed,
                            semanticLabel: localizations.translate('exit'),
                            child: Text(
                              localizations.translate('exit'),
                              style: textStyles.bodyMd.copyWith(
                                fontFamily: 'SF Pro Display',
                                fontSize: 16,
                                color: keypadForeground,
                                fontWeight: FontWeight.w600,
                                shadows: keypadShadows,
                              ),
                            ),
                          ),
                          LiquidPinKey(
                            digit: '0',
                            onPressed: () => _onNumberPressed('0'),
                            textColor: keypadForeground,
                            isDarkBackground: keypadOnDarkBackground,
                          ),
                          if (_isBiometricEnabled &&
                              (_biometricAvailability?.hasAnyBiometric ??
                                  false))
                            _PinPlainAction(
                              onPressed:
                                  _pin.isEmpty ? _authenticate : _onDelete,
                              semanticLabel: _pin.isEmpty
                                  ? localizations.translate('confirm_identity')
                                  : 'Удалить цифру',
                              child: _pin.isEmpty
                                  ? biometricIconWidget(
                                      availability: _biometricAvailability!,
                                      size: 30,
                                      color: keypadForeground,
                                    )
                                  : Icon(
                                      Icons.backspace_outlined,
                                      color: keypadForeground,
                                      size: 27,
                                      shadows: keypadShadows,
                                    ),
                            )
                          else if (!_isBiometricEnabled && _pin.isNotEmpty)
                            _PinPlainAction(
                              onPressed: _onDelete,
                              semanticLabel: 'Удалить цифру',
                              child: Icon(
                                Icons.backspace_outlined,
                                color: keypadForeground,
                                size: 27,
                                shadows: keypadShadows,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _PinPlainAction(
                        semanticLabel: localizations.translate('forgot_pin'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => ForgotPinScreen(),
                            ),
                          );
                        },
                        child: Text(
                          localizations.translate('forgot_pin'),
                          style: textStyles.bodyMd.copyWith(
                            fontFamily: 'SF Pro Display',
                            color: actionForeground,
                            fontWeight: FontWeight.w600,
                            shadows: actionShadows,
                          ),
                        ),
                      ),
                    ],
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

class _PinPlainAction extends StatefulWidget {
  final VoidCallback onPressed;
  final Widget child;
  final String semanticLabel;

  const _PinPlainAction({
    required this.onPressed,
    required this.child,
    required this.semanticLabel,
  });

  @override
  State<_PinPlainAction> createState() => _PinPlainActionState();
}

class _PinPlainActionState extends State<_PinPlainAction> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: _isPressed ? 0.90 : 1,
            duration: const Duration(milliseconds: 140),
            curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: 56,
                minHeight: 48,
              ),
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
