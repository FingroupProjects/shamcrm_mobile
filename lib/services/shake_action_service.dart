import 'dart:async';
import 'dart:math' as math;

import 'package:crm_task_manager/app/app_feature_flags.dart';
import 'package:crm_task_manager/screens/chess_grid/chess_grid_access.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Раздел в настройках встряхивания. Порядок = порядок на экране.
enum ShakeCategory {
  search('global_search_title', Icons.search_rounded),
  dashboard('appbar_dashboard', Icons.space_dashboard_outlined),
  leads('appbar_leads', Icons.people_alt_outlined),
  deals('appbar_deals', Icons.handshake_outlined),
  tasks('appbar_tasks', Icons.task_alt_outlined),
  chats('appbar_chats', Icons.chat_bubble_outline_rounded),
  chessGrid('appbar_chess_grid', Icons.grid_view_outlined),
  orders('appbar_orders', Icons.shopping_bag_outlined),
  warehouse('warehouse_accounting', Icons.inventory_2_outlined),
  money('shake_category_money', Icons.account_balance_wallet_outlined),
  references('references', Icons.menu_book_outlined),
  telephony('shake_category_telephony', Icons.phone_in_talk_outlined),
  // Только для поиска: встряхивать телефон ради настроек незачем.
  settings('settings', Icons.settings_outlined);

  const ShakeCategory(this.titleKey, this.icon);

  final String titleKey;
  final IconData icon;
}

/// Что открывается при встряхивании телефона.
/// [id] совпадает с идентификаторами навигации HomeScreen
/// (те же, что приходят от виджета рабочего стола), кроме create_*.
enum ShakeAction {
  none('none', null, 'shake_action_none', Icons.do_not_disturb_alt_outlined),

  globalSearch('global_search', ShakeCategory.search,
      'global_search_open', Icons.manage_search_rounded),

  openDashboard('dashboard', ShakeCategory.dashboard,
      'shake_action_open_section', Icons.open_in_new_rounded,
      anyOf: ['section.dashboard', 'accounting_dashboard']),

  openLeads('leads', ShakeCategory.leads, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      anyOf: ['lead.read']),
  createLead('create_lead', ShakeCategory.leads, 'shake_action_create_lead',
      Icons.person_add_alt_1_outlined,
      anyOf: ['lead.create']),
  createNotice('create_notice', ShakeCategory.leads, 'quick_create_notice',
      Icons.sticky_note_2_outlined,
      anyOf: ['notice.create']),

  openDeals('deals', ShakeCategory.deals, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      anyOf: ['deal.read']),
  createDeal('create_deal', ShakeCategory.deals, 'shake_action_create_deal',
      Icons.add_business_outlined,
      anyOf: ['deal.create']),

  openTasks('tasks', ShakeCategory.tasks, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      anyOf: ['task.read']),
  createTask('create_task', ShakeCategory.tasks, 'shake_action_create_task',
      Icons.add_task_outlined,
      anyOf: ['task.create']),

  openChats('chats', ShakeCategory.chats, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      anyOf: ['chat.read', 'corporateChat.read', 'task.read']),

  openChessGrid('chess_grid', ShakeCategory.chessGrid,
      'shake_action_open_section', Icons.open_in_new_rounded,
      anyOf: ChessGridAccess.modulePermissionKeys),
  createChessDeal('create_chess_deal', ShakeCategory.chessGrid,
      'quick_create_chess_deal', Icons.add_home_work_outlined,
      anyOf: ['order.create']),

  openOrders('orders', ShakeCategory.orders, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      prefix: 'order.'),
  createOrder('create_order', ShakeCategory.orders, 'quick_create_order',
      Icons.add_shopping_cart_rounded,
      anyOf: ['order.create']),

  clientSale('client_sale', ShakeCategory.warehouse, 'client_sale',
      Icons.shopping_cart_outlined,
      anyOf: ['expense_document.read']),
  clientReturn('client_return', ShakeCategory.warehouse, 'client_return',
      Icons.assignment_return_outlined,
      anyOf: ['client_return_document.read']),
  incomeGoods('income_goods', ShakeCategory.warehouse, 'income_goods',
      Icons.move_to_inbox_outlined,
      anyOf: ['income_document.read']),
  transfer('transfer', ShakeCategory.warehouse, 'transfer',
      Icons.swap_horiz_rounded,
      anyOf: ['movement_document.read']),
  writeOff('write_off', ShakeCategory.warehouse, 'write_off',
      Icons.remove_shopping_cart_outlined,
      anyOf: ['write_off_document.read']),
  supplierReturn('supplier_return', ShakeCategory.warehouse,
      'supplier_return', Icons.keyboard_return_rounded,
      anyOf: ['supplier_return_document.read']),

  createClientSale('create_client_sale', ShakeCategory.warehouse,
      'quick_create_client_sale', Icons.add_shopping_cart_rounded,
      anyOf: ['expense_document.create']),
  createClientReturn('create_client_return', ShakeCategory.warehouse,
      'quick_create_client_return', Icons.assignment_return_outlined,
      anyOf: ['client_return_document.create']),
  createIncomeGoods('create_income_goods', ShakeCategory.warehouse,
      'quick_create_income_goods', Icons.move_to_inbox_outlined,
      anyOf: ['income_document.create']),
  createTransfer('create_transfer', ShakeCategory.warehouse,
      'quick_create_transfer', Icons.swap_horiz_rounded,
      anyOf: ['movement_document.create']),
  createWriteOff('create_write_off', ShakeCategory.warehouse,
      'quick_create_write_off', Icons.remove_shopping_cart_outlined,
      anyOf: ['write_off_document.create']),
  createSupplierReturn('create_supplier_return', ShakeCategory.warehouse,
      'quick_create_supplier_return', Icons.keyboard_return_rounded,
      anyOf: ['supplier_return_document.create']),

  moneyIncome('money_income', ShakeCategory.money, 'money_income',
      Icons.south_west_rounded,
      anyOf: ['checking_account_pko.read']),
  moneyOutcome('money_outcome', ShakeCategory.money, 'money_outcome',
      Icons.north_east_rounded,
      anyOf: ['checking_account_rko.read']),

  createIncomeFromClient('create_income_client', ShakeCategory.money,
      'quick_create_income_client', Icons.south_west_rounded,
      anyOf: ['checking_account_pko.create']),
  createIncomeOther('create_income_other', ShakeCategory.money,
      'quick_create_income_other', Icons.south_west_rounded,
      anyOf: ['checking_account_pko.create']),
  createIncomeCashTransfer('create_income_cash_transfer', ShakeCategory.money,
      'quick_create_income_cash_transfer', Icons.south_west_rounded,
      anyOf: ['checking_account_pko.create']),
  createIncomeSupplierReturn('create_income_supplier_return',
      ShakeCategory.money, 'quick_create_income_supplier_return',
      Icons.south_west_rounded,
      anyOf: ['checking_account_pko.create']),
  createOutcomeSupplierPayment('create_outcome_supplier_payment',
      ShakeCategory.money, 'quick_create_outcome_supplier_payment',
      Icons.north_east_rounded,
      anyOf: ['checking_account_rko.create']),
  createOutcomeOther('create_outcome_other', ShakeCategory.money,
      'quick_create_outcome_other', Icons.north_east_rounded,
      anyOf: ['checking_account_rko.create']),
  createOutcomeClientReturn('create_outcome_client_return',
      ShakeCategory.money, 'quick_create_outcome_client_return',
      Icons.north_east_rounded,
      anyOf: ['checking_account_rko.create']),
  createOutcomeCashTransfer('create_outcome_cash_transfer',
      ShakeCategory.money, 'quick_create_outcome_cash_transfer',
      Icons.north_east_rounded,
      anyOf: ['checking_account_rko.create']),
  createOutcomeSalary('create_outcome_salary', ShakeCategory.money,
      'quick_create_outcome_salary', Icons.payments_outlined,
      anyOf: ['checking_account_rko.create']),

  referenceProduct('reference_product', ShakeCategory.references,
      'shake_ref_products', Icons.inventory_outlined,
      anyOf: ['product.read']),
  referenceCategory('reference_category', ShakeCategory.references,
      'shake_ref_categories', Icons.category_outlined,
      anyOf: ['category.read']),
  referenceWarehouse('reference_warehouse', ShakeCategory.references,
      'shake_ref_warehouses', Icons.warehouse_outlined,
      anyOf: ['storage.read']),
  referenceSupplier('reference_supplier', ShakeCategory.references,
      'shake_ref_suppliers', Icons.business_outlined,
      anyOf: ['supplier.read']),
  referenceCashDesk('reference_cash_desk', ShakeCategory.references,
      'shake_ref_cash_desks', Icons.point_of_sale_outlined,
      anyOf: ['cash_register.read']),
  referenceIncomeArticle('reference_income_article', ShakeCategory.references,
      'shake_ref_income_articles', Icons.trending_up_rounded,
      anyOf: ['pko_article.read']),
  referenceExpenseArticle('reference_expense_article',
      ShakeCategory.references, 'shake_ref_expense_articles',
      Icons.trending_down_rounded,
      anyOf: ['rko_article.read']),

  createProduct('create_product', ShakeCategory.references,
      'quick_create_product', Icons.add_box_outlined,
      anyOf: ['product.create']),
  createWarehouse('create_warehouse', ShakeCategory.references,
      'quick_create_warehouse', Icons.warehouse_outlined,
      anyOf: ['storage.create']),
  createSupplier('create_supplier', ShakeCategory.references,
      'quick_create_supplier', Icons.add_business_outlined,
      anyOf: ['supplier.create']),
  createCashDesk('create_cash_desk', ShakeCategory.references,
      'quick_create_cash_desk', Icons.point_of_sale_outlined,
      anyOf: ['cash_register.create']),
  createIncomeArticle('create_income_article', ShakeCategory.references,
      'quick_create_income_article', Icons.trending_up_rounded,
      anyOf: ['pko_article.create']),
  createExpenseArticle('create_expense_article', ShakeCategory.references,
      'quick_create_expense_article', Icons.trending_down_rounded,
      anyOf: ['rko_article.create']),

  sipDial('sip_dial', ShakeCategory.telephony, 'shake_action_sip_dial',
      Icons.dialpad_outlined,
      requiresSip: true),
  sipJournal('sip_journal', ShakeCategory.telephony,
      'shake_action_sip_journal', Icons.history_rounded,
      requiresSip: true),

  openSettings('open_settings', ShakeCategory.settings, 'settings',
      Icons.settings_rounded),
  openMyProfile('my_profile', ShakeCategory.settings, 'profile_editor',
      Icons.account_circle_outlined),
  openAppearance('appearance', ShakeCategory.settings, 'appearance',
      Icons.palette_outlined),
  openLanguage('language', ShakeCategory.settings, 'language',
      Icons.language_rounded),
  openAbsence('absence', ShakeCategory.settings, 'absence_menu',
      Icons.event_busy_outlined),
  openPinChange('pin_change', ShakeCategory.settings, 'change_pin_code',
      Icons.pin_outlined),
  openPasswordChange('password_change', ShakeCategory.settings,
      'change_password', Icons.lock_reset_rounded),
  openBiometrics('biometrics', ShakeCategory.settings, 'biometric_unlock',
      Icons.fingerprint_rounded),
  openShakeSettings('shake_settings', ShakeCategory.settings,
      'shake_action_title', Icons.vibration_rounded),
  openOtherSettings('other_settings', ShakeCategory.settings,
      'other_settings_title', Icons.tune_rounded),
  openContactImport('contact_import', ShakeCategory.settings,
      'tutorial_profile_toggle_feature_title', Icons.contacts_outlined,
      anyOf: ['lead.create']);

  const ShakeAction(
    this.id,
    this.category,
    this.titleKey,
    this.icon, {
    this.anyOf = const [],
    this.prefix,
    this.requiresSip = false,
  });

  final String id;
  final ShakeCategory? category;
  final String titleKey;
  final IconData icon;

  /// Достаточно любого из этих прав.
  final List<String> anyOf;

  /// Или любого права с этим префиксом (например, `order.`).
  final String? prefix;
  final bool requiresSip;

  /// Открывает форму создания, а не список.
  bool get isCreate => id.startsWith('create_');

  /// Можно ли повесить на встряхивание (настройки — только в поиске).
  bool get isShakeable =>
      category != null && category != ShakeCategory.settings;

  bool isAllowed(Iterable<String> permissions) {
    if (this == ShakeAction.none) return true;
    if (requiresSip && !sipEnabled) return false;
    if (anyOf.isEmpty && prefix == null) return true;
    final granted = permissions.toSet();
    if (anyOf.any(granted.contains)) return true;
    final requiredPrefix = prefix;
    return requiredPrefix != null &&
        granted.any((permission) => permission.startsWith(requiredPrefix));
  }

  static ShakeAction fromId(String? id) => ShakeAction.values.firstWhere(
        (action) => action.id == id,
        orElse: () => ShakeAction.none,
      );
}

class ShakeActionService {
  ShakeActionService._();

  static final ShakeActionService instance = ShakeActionService._();

  static const _prefsKey = 'shake_action';
  static const _lastEnabledKey = 'shake_action_last_enabled';

  final ValueNotifier<ShakeAction> action = ValueNotifier(ShakeAction.none);

  /// Последнее выбранное действие — чтобы выключатель возвращал его.
  ShakeAction lastEnabled = ShakeAction.none;

  bool get isEnabled => action.value != ShakeAction.none;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    action.value = ShakeAction.fromId(prefs.getString(_prefsKey));
    lastEnabled = ShakeAction.fromId(prefs.getString(_lastEnabledKey));
  }

  Future<void> setAction(ShakeAction value) async {
    action.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, value.id);
    if (value != ShakeAction.none) {
      lastEnabled = value;
      await prefs.setString(_lastEnabledKey, value.id);
    }
  }
}

/// Слушает акселерометр и вызывает [onShake] на резкое встряхивание.
/// Одиночный толчок (телефон положили на стол, споткнулись) не считается:
/// нужно несколько пиков подряд за короткое окно.
class ShakeDetector {
  ShakeDetector({required this.onShake});

  final VoidCallback onShake;

  // Ускорение без гравитации, м/с². iPhone при обычном встряхивании
  // отдаёт 1.3–2.5g, поэтому порог ниже 2g, а ложные срабатывания
  // отсекает требование нескольких пиков подряд.
  static const double _peakThreshold = 13;
  static const int _peaksToTrigger = 3;
  static const Duration _peakWindow = Duration(milliseconds: 1000);
  static const Duration _minPeakGap = Duration(milliseconds: 80);
  static const Duration _cooldown = Duration(milliseconds: 1500);

  StreamSubscription<UserAccelerometerEvent>? _subscription;
  final List<DateTime> _peaks = [];
  DateTime? _lastTrigger;

  bool get isListening => _subscription != null;

  void start() {
    if (_subscription != null) return;
    debugPrint('ShakeDetector: start');
    _subscription = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen(
      _onEvent,
      onError: (Object error) {
        debugPrint('ShakeDetector: sensor error: $error');
        stop();
      },
      cancelOnError: true,
    );
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _peaks.clear();
  }

  void _onEvent(UserAccelerometerEvent event) {
    final magnitude =
        math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
    if (magnitude < _peakThreshold) return;

    final now = DateTime.now();
    if (_lastTrigger != null && now.difference(_lastTrigger!) < _cooldown) {
      return;
    }
    if (_peaks.isNotEmpty && now.difference(_peaks.last) < _minPeakGap) {
      return;
    }

    _peaks
      ..add(now)
      ..removeWhere((peak) => now.difference(peak) > _peakWindow);

    if (_peaks.length >= _peaksToTrigger) {
      debugPrint('ShakeDetector: shake detected');
      _peaks.clear();
      _lastTrigger = now;
      onShake();
    }
  }
}
