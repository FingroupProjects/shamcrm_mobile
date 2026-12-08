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
  telephony('shake_category_telephony', Icons.phone_in_talk_outlined);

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

  openOrders('orders', ShakeCategory.orders, 'shake_action_open_section',
      Icons.open_in_new_rounded,
      prefix: 'order.'),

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

  moneyIncome('money_income', ShakeCategory.money, 'money_income',
      Icons.south_west_rounded,
      anyOf: ['checking_account_pko.read']),
  moneyOutcome('money_outcome', ShakeCategory.money, 'money_outcome',
      Icons.north_east_rounded,
      anyOf: ['checking_account_rko.read']),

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

  sipDial('sip_dial', ShakeCategory.telephony, 'shake_action_sip_dial',
      Icons.dialpad_outlined,
      requiresSip: true),
  sipJournal('sip_journal', ShakeCategory.telephony,
      'shake_action_sip_journal', Icons.history_rounded,
      requiresSip: true);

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
