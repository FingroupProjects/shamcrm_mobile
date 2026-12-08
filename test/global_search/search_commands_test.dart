import 'dart:convert';
import 'dart:io';

import 'package:crm_task_manager/screens/global_search/search_commands.dart';
import 'package:crm_task_manager/screens/global_search/search_text.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ru = (jsonDecode(File('assets/langs/ru.json').readAsStringSync())
          as Map<String, dynamic>)
      .cast<String, dynamic>();
  String translate(String key) => ru[key]?.toString() ?? key;

  const permissions = [
    'lead.read', 'lead.create', 'deal.read', 'deal.create', 'task.read',
    'task.create', 'chat.read', 'apartment.read', 'order.read',
    'expense_document.read', 'income_document.read', 'movement_document.read',
    'write_off_document.read', 'client_return_document.read',
    'supplier_return_document.read', 'checking_account_pko.read',
    'checking_account_rko.read', 'product.read', 'storage.read',
    'supplier.read', 'cash_register.read', 'section.dashboard',
  ];

  ShakeAction? top(String query) {
    final matches = SearchCommands.match(query, permissions, translate);
    return matches.isEmpty ? null : matches.first.action;
  }

  group('SearchCommands', () {
    test('понимает разговорную фразу', () {
      expect(top('где создать такую херню как клиент'), ShakeAction.createLead);
      expect(top('хочу добавить нового покупателя'), ShakeAction.createLead);
    });

    test('прощает опечатки и падежи', () {
      expect(top('саздать задачу'), ShakeAction.createTask);
      expect(top('новая сделка'), ShakeAction.createDeal);
    });

    test('исправляет раскладку', () {
      expect(top('cjplfnm kblf'), ShakeAction.createLead);
    });

    test('без глагола открывает раздел', () {
      final matches = SearchCommands.match('клиенты', permissions, translate)
          .map((m) => m.action)
          .toList();
      expect(matches.first, ShakeAction.openLeads);
      expect(matches, contains(ShakeAction.createLead));
      expect(matches, isNot(contains(ShakeAction.createTask)));
    });

    test('различает документы учёта', () {
      expect(top('приход товара'), ShakeAction.incomeGoods);
      expect(top('приход денег'), ShakeAction.moneyIncome);
      expect(top('расход'), ShakeAction.moneyOutcome);
      expect(top('шахматка'), ShakeAction.openChessGrid);
      expect(top('квартиры'), ShakeAction.openChessGrid);
    });

    test('узбекский и английский', () {
      expect(top('mijoz qoshish'), ShakeAction.createLead);
      expect(top('yangi vazifa'), ShakeAction.createTask);
      expect(top('create deal'), ShakeAction.createDeal);
    });

    test('имя человека не превращается в команду', () {
      expect(top('Абду'), isNull);
      expect(top('Иванов'), isNull);
    });

    test('без прав команда не показывается', () {
      final matches =
          SearchCommands.match('создать лида', const ['lead.read'], translate);
      expect(matches.map((m) => m.action), isNot(contains(ShakeAction.createLead)));
    });
  });

  group('SearchText', () {
    test('транслитерация и раскладка', () {
      expect(SearchText.transliterate('abdu'), 'абду');
      expect(SearchText.transliterate('шахзод'), 'shaxzod');
      expect(SearchText.swapKeyboardLayout('F,le'), 'абду');
    });

    test('телефон', () {
      expect(SearchText.phoneDigits('+998 90 123-45-67'), '998901234567');
      expect(SearchText.phoneDigits('Абду 90'), isNull);
    });
  });
}
