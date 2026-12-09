import 'dart:convert';
import 'dart:io';

import 'package:crm_task_manager/services/app_shortcuts_service.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ru = (jsonDecode(File('assets/langs/ru.json').readAsStringSync())
          as Map<String, dynamic>)
      .cast<String, dynamic>();
  String translate(String key) => ru[key]?.toString() ?? key;

  List<ShakeAction> pick(List<String> permissions) =>
      AppShortcutsService.pick(permissions);

  test('менеджер с полными правами: поиск, лид, задача, сделка', () {
    expect(
      pick(['lead.create', 'task.create', 'deal.create', 'order.create']),
      [
        ShakeAction.globalSearch,
        ShakeAction.createLead,
        ShakeAction.createTask,
        ShakeAction.createDeal,
      ],
    );
  });

  test('только просмотр задач — «Задачи», а не создание', () {
    // Раздел чатов открыт и по task.read: там чаты задач.
    expect(pick(['task.read']), [
      ShakeAction.globalSearch,
      ShakeAction.openTasks,
      ShakeAction.openChats,
    ]);
    expect(
      AppShortcutsService.titleFor(ShakeAction.openTasks, translate),
      translate('appbar_tasks'),
    );
  });

  test('складской сотрудник получает складские пункты', () {
    expect(
      pick([
        'expense_document.create',
        'income_document.create',
        'checking_account_pko.create',
      ]),
      [
        ShakeAction.globalSearch,
        ShakeAction.createClientSale,
        ShakeAction.createIncomeGoods,
        ShakeAction.createIncomeFromClient,
      ],
    );
  });

  test('не больше четырёх пунктов', () {
    final all = [
      'lead.create', 'task.create', 'deal.create', 'expense_document.create',
      'order.create', 'income_document.create', 'chat.read',
    ];
    expect(pick(all).length, AppShortcutsService.maxItems);
  });

  test('без прав остаётся только поиск', () {
    expect(pick(const []), [ShakeAction.globalSearch]);
  });

  test('названия на иконке', () {
    expect(
      AppShortcutsService.titleFor(ShakeAction.globalSearch, translate),
      'Поиск',
    );
    expect(
      AppShortcutsService.titleFor(ShakeAction.createClientSale, translate),
      'Создать продажу',
    );
  });
}
