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
    'order.create', 'notice.create', 'expense_document.create',
    'income_document.create', 'movement_document.create',
    'write_off_document.create', 'client_return_document.create',
    'supplier_return_document.create', 'checking_account_pko.create',
    'checking_account_rko.create', 'product.create', 'storage.create',
    'supplier.create', 'cash_register.create', 'pko_article.create',
    'rko_article.create',
  ];

  List<ShakeAction> all(String query) =>
      SearchCommands.match(query, permissions, translate)
          .map((m) => m.action)
          .toList();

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

    test('создаёт документы учёта', () {
      expect(top('создать продажу'), ShakeAction.createClientSale);
      expect(top('новая реализация'), ShakeAction.createClientSale);
      expect(top('оформить списание'), ShakeAction.createWriteOff);
      expect(top('добавить приход товара'), ShakeAction.createIncomeGoods);
      expect(top('создать перемещение'), ShakeAction.createTransfer);
      expect(top('создать возврат поставщику'), ShakeAction.createSupplierReturn);
      expect(top('создать заказ'), ShakeAction.createOrder);
      expect(top('сделать бронь квартиры'), ShakeAction.createChessDeal);
      expect(top('забронировать квартиру'), ShakeAction.createChessDeal);
    });

    test('без глагола список выше формы', () {
      final matches = all('продажи');
      expect(matches.first, ShakeAction.clientSale);
      expect(matches, contains(ShakeAction.createClientSale));
    });

    test('деньги по типам', () {
      expect(top('оплата от клиента'), ShakeAction.createIncomeFromClient);
      expect(top('оплата поставщику'), ShakeAction.createOutcomeSupplierPayment);
      expect(top('выплатить зарплату'), ShakeAction.createOutcomeSalary);
      expect(top('прочие расходы'), ShakeAction.createOutcomeOther);
      final income = all('создать приход денег');
      expect(income, containsAll([
        ShakeAction.createIncomeFromClient,
        ShakeAction.createIncomeOther,
        ShakeAction.createIncomeCashTransfer,
        ShakeAction.createIncomeSupplierReturn,
      ]));
    });

    test('справочники', () {
      expect(top('добавить товар'), ShakeAction.createProduct);
      expect(top('новый поставщик'), ShakeAction.createSupplier);
      expect(top('создать кассу'), ShakeAction.createCashDesk);
      expect(top('создать заметку'), ShakeAction.createNotice);
    });

    test('одно «создать» предлагает только главное', () {
      final matches = all('создать');
      expect(matches, [
        ShakeAction.createLead,
        ShakeAction.createDeal,
        ShakeAction.createTask,
      ]);
    });

    test('частые команды поднимаются, но не появляются сами', () {
      int boost(ShakeAction a) =>
          a == ShakeAction.createIncomeOther ? 5 : 0;
      final income = SearchCommands.match(
        'создать приход денег',
        permissions,
        translate,
        boost: boost,
      );
      expect(income.first.action, ShakeAction.createIncomeOther);

      final unrelated = SearchCommands.match(
        'создать задачу',
        permissions,
        translate,
        boost: boost,
      ).map((m) => m.action);
      expect(unrelated, isNot(contains(ShakeAction.createIncomeOther)));
    });

    test('настройки', () {
      expect(top('оформление'), ShakeAction.openAppearance);
      expect(top('тёмная тема'), ShakeAction.openAppearance);
      expect(top('поменять обои'), ShakeAction.openAppearance);
      expect(top('язык'), ShakeAction.openLanguage);
      expect(top('сменить пароль'), ShakeAction.openPasswordChange);
      expect(top('пин код'), ShakeAction.openPinChange);
      expect(top('face id'), ShakeAction.openBiometrics);
      expect(top('встряхивание'), ShakeAction.openShakeSettings);
      expect(top('отпуск'), ShakeAction.openAbsence);
      expect(top('мой профиль'), ShakeAction.openMyProfile);
      expect(top('настройки'), ShakeAction.openSettings);
      expect(top('сменить организацию'), ShakeAction.openSettings);
      expect(top('импорт контактов'), ShakeAction.openContactImport);
      expect(top('theme'), ShakeAction.openAppearance);
    });

    test('настройки не мешают рабочим командам', () {
      expect(top('перевод в другую кассу'),
          ShakeAction.createOutcomeCashTransfer);
      expect(all('создать лида'), isNot(contains(ShakeAction.openSettings)));
      expect(all('клиенты'), isNot(contains(ShakeAction.openContactImport)));
    });

    test('настройки нельзя повесить на встряхивание', () {
      expect(ShakeAction.openAppearance.isShakeable, isFalse);
      expect(ShakeAction.none.isShakeable, isFalse);
      expect(ShakeAction.createLead.isShakeable, isTrue);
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
