import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

/// Ярлыки на иконке приложения (долгое нажатие на рабочем столе).
/// Пункты — те же быстрые действия, что у встряхивания и поиска,
/// и показываются только по правам пользователя.
class AppShortcutsService {
  AppShortcutsService._();

  static final AppShortcutsService instance = AppShortcutsService._();

  /// iOS и большинство лаунчеров Android показывают не больше четырёх.
  static const int maxItems = 4;

  /// Ярлык нажат, но HomeScreen ещё не готов (холодный старт, PIN).
  final ValueNotifier<ShakeAction?> pending = ValueNotifier(null);

  final QuickActions _quickActions = const QuickActions();
  bool _initialized = false;

  /// Нативная часть есть только на iOS и Android.
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  void initialize() {
    if (_initialized || !isSupported) return;
    _initialized = true;
    _quickActions.initialize((type) {
      final action = ShakeAction.fromId(type);
      debugPrint('AppShortcutsService: shortcut tapped: $type');
      if (action != ShakeAction.none) pending.value = action;
    });
  }

  ShakeAction? consumePending() {
    final action = pending.value;
    pending.value = null;
    return action;
  }

  Future<void> sync(
    Iterable<String> permissions,
    String Function(String key) translate,
  ) async {
    if (!isSupported) return;
    final items = [
      for (final action in pick(permissions))
        ShortcutItem(type: action.id, localizedTitle: titleFor(action, translate)),
    ];
    try {
      await _quickActions.setShortcutItems(items);
    } catch (e) {
      debugPrint('AppShortcutsService: setShortcutItems failed: $e');
    }
  }

  /// После выхода на телефоне не должно оставаться чужих пунктов.
  Future<void> clear() async {
    pending.value = null;
    if (!isSupported) return;
    try {
      await _quickActions.clearShortcutItems();
    } catch (e) {
      debugPrint('AppShortcutsService: clearShortcutItems failed: $e');
    }
  }

  /// Каждая группа даёт не больше одного пункта: создание, если можно
  /// создавать, иначе просмотр раздела. Порядок групп — приоритет.
  static List<ShakeAction> pick(Iterable<String> permissions) {
    const groups = <List<ShakeAction>>[
      [ShakeAction.globalSearch],
      [ShakeAction.createLead, ShakeAction.openLeads],
      [ShakeAction.createTask, ShakeAction.openTasks],
      [ShakeAction.createDeal, ShakeAction.openDeals],
      [ShakeAction.createClientSale, ShakeAction.clientSale],
      [ShakeAction.createOrder, ShakeAction.openOrders],
      [ShakeAction.createChessDeal, ShakeAction.openChessGrid],
      [ShakeAction.createIncomeGoods, ShakeAction.incomeGoods],
      [ShakeAction.createIncomeFromClient, ShakeAction.moneyIncome],
      [ShakeAction.createOutcomeOther, ShakeAction.moneyOutcome],
      [ShakeAction.openChats],
      [ShakeAction.openDashboard],
    ];
    final picked = <ShakeAction>[];
    for (final group in groups) {
      for (final action in group) {
        if (action.isAllowed(permissions)) {
          picked.add(action);
          break;
        }
      }
      if (picked.length == maxItems) break;
    }
    return picked;
  }

  static String titleFor(
    ShakeAction action,
    String Function(String key) translate,
  ) {
    if (action == ShakeAction.globalSearch) {
      return translate('global_search_title');
    }
    // У разделов общий ключ «Открыть раздел» — на иконке нужно имя раздела.
    if (action.titleKey == 'shake_action_open_section') {
      return translate(action.category!.titleKey);
    }
    return translate(action.titleKey);
  }
}
