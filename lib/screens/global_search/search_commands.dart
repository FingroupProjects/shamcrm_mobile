import 'dart:math' as math;

import 'package:crm_task_manager/screens/global_search/search_text.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';

class CommandMatch {
  const CommandMatch(this.action, this.score);

  final ShakeAction action;
  final int score;
}

class _Nouns {
  const _Nouns(this.phrases, {this.weight = 10});

  /// Основы слов в нижнем регистре. Фраза из нескольких слов совпадает,
  /// только если в запросе есть каждое её слово.
  final List<String> phrases;

  /// Очки за каждое совпавшее слово. Общие слова раздела («склад»,
  /// «документ») весят меньше конкретных.
  final int weight;
}

/// Понимает запросы вроде «где создать такую штуку как клиент» →
/// «Создать лида». Только словарь и нечёткое сравнение: бесплатно,
/// мгновенно и без сети.
abstract final class SearchCommands {
  static const int _minScore = 8;
  static const int _maxResults = 8;

  static const _createVerbs = <String>[
    'созда', 'добав', 'нов', 'завест', 'завед', 'оформи', 'запис', 'внест',
    'внес', 'регистр', 'забронир', 'create', 'add', 'new', 'make', 'yarat', "qo'sh",
    'qosh', 'yangi', 'kirit',
  ];

  static const _openVerbs = <String>[
    'откр', 'перейт', 'перейд', 'покаж', 'показ', 'посмотр', 'смотр',
    'найт', 'найд', 'где', 'список', 'раздел', 'open', 'show', 'go', 'list',
    'find', 'where', 'och', "ko'r", 'kor', 'qayer',
  ];

  static const _categoryNouns = <ShakeCategory, _Nouns>{
    ShakeCategory.dashboard: _Nouns([
      'дашборд', 'главн', 'аналитик', 'статистик', 'отчет', 'показател',
      'график', 'dashboard', 'analytic', 'statist', 'report', 'hisobot',
    ]),
    ShakeCategory.leads: _Nouns([
      'лид', 'клиент', 'покупател', 'контакт', 'заказчик', 'lead', 'client',
      'customer', 'contact', 'mijoz', 'xaridor', 'lid', 'kontakt',
    ]),
    ShakeCategory.deals: _Nouns([
      'сделк', 'договор', 'контракт', 'воронк', 'deal', 'bitim', 'shartnoma',
      'kelishuv',
    ]),
    ShakeCategory.tasks: _Nouns([
      'задач', 'задан', 'поручен', 'напомин', 'task', 'todo', 'vazifa',
      'topshiriq',
    ]),
    ShakeCategory.chats: _Nouns([
      'чат', 'переписк', 'сообщен', 'мессендж', 'ватсап', 'телеграм',
      'whatsapp', 'telegram', 'chat', 'message', 'xabar', 'suhbat',
    ]),
    ShakeCategory.chessGrid: _Nouns([
      'шахматк', 'квартир', 'жк', 'комплекс', 'этаж', 'подъезд', 'планировк',
      'новострой', 'chess', 'apartment', 'flat', 'kvartira',
      'xonadon', 'shaxmatka', 'majmua',
    ]),
    ShakeCategory.orders: _Nouns([
      'заказ', 'корзин', 'order', 'buyurtma', 'savat',
    ]),
    ShakeCategory.warehouse: _Nouns([
      'склад', 'учет', 'документ', 'торгов', 'ombor', 'hujjat', 'warehouse',
    ], weight: 4),
    ShakeCategory.money: _Nouns([
      'ден', 'финанс', 'pul', 'money', 'moliya',
    ], weight: 4),
    ShakeCategory.references: _Nouns([
      'справочник', 'reference', "ma'lumotnoma", 'malumotnoma',
    ], weight: 4),
    ShakeCategory.telephony: _Nouns([
      'телефон', 'sip', 'telefon', 'phone',
    ], weight: 4),
    ShakeCategory.settings: _Nouns([
      'настройк', 'параметр', 'settings', 'sozlama',
    ], weight: 4),
  };

  static const _actionNouns = <ShakeAction, _Nouns>{
    ShakeAction.openSettings: _Nouns([
      'настройк', 'параметр', 'организац', 'рабоч ден', 'выйт', 'выход',
      'settings', 'organization', 'logout', 'sozlama', 'tashkilot',
    ]),
    ShakeAction.openMyProfile: _Nouns([
      'профил', 'аккаунт', 'аватар', 'фото профил', 'мои данн', 'profile',
      'account', 'avatar', 'profil',
    ]),
    ShakeAction.openAppearance: _Nouns([
      'оформлен', 'тем', 'тёмн', 'темн', 'светл', 'ночн', 'обои', 'обоев', 'фон',
      'цвет', 'палитр', 'дизайн', 'appearance', 'theme', 'dark', 'light',
      'wallpaper', 'color', 'mavzu', 'dizayn', 'rang', 'fon',
    ]),
    ShakeAction.openLanguage: _Nouns([
      'язык', 'русск', 'узбек', 'английск', 'language', 'til',
      'english', "o'zbek", 'ozbek',
    ]),
    ShakeAction.openAbsence: _Nouns([
      'отсутств', 'отпуск', 'отпрос', 'отгул', 'больничн', 'absence',
      'vacation', "ta'til", 'tatil', 'javob',
    ]),
    ShakeAction.openPinChange: _Nouns([
      'пин', 'pin', 'пин код', 'код вход',
    ]),
    ShakeAction.openPasswordChange: _Nouns([
      'пароль', 'password', 'parol',
    ]),
    ShakeAction.openBiometrics: _Nouns([
      'биометр', 'face id', 'faceid', 'touch id', 'отпечат', 'лиц',
      'biometric', 'fingerprint', 'barmoq',
    ]),
    ShakeAction.openShakeSettings: _Nouns([
      'встряхив', 'тряс', 'встряск', 'shake', 'silkit',
    ]),
    ShakeAction.openOtherSettings: _Nouns([
      'друг настройк', 'прочи настройк', 'other settings',
    ]),
    ShakeAction.openContactImport: _Nouns([
      'импорт контакт', 'экспорт контакт', 'контакт телефон',
      'import contact', 'kontakt import',
    ]),
    ShakeAction.createNotice: _Nouns([
      'заметк', 'событ', 'notice', 'note', 'event', 'eslatma', 'hodisa',
    ]),
    ShakeAction.createChessDeal: _Nouns([
      'брон', 'забронир', 'брон квартир', 'продаж квартир', 'сделк квартир',
      'сделк шахматк', 'kvartira sotuv', 'booking', 'bron',
    ]),
    ShakeAction.createIncomeFromClient: _Nouns([
      'оплат клиент', 'приход клиент', 'поступлен клиент', 'client payment',
      "mijoz to'lov", 'mijoz tolov',
    ]),
    ShakeAction.createIncomeOther: _Nouns([
      'прочи приход', 'прочи доход', 'друг доход', 'other income',
      'boshqa kirim',
    ]),
    ShakeAction.createIncomeCashTransfer: _Nouns([
      'приход касс', 'получ касс', 'из касс', 'kassadan kirim',
    ]),
    ShakeAction.createIncomeSupplierReturn: _Nouns([
      'ден возврат поставщик', 'возврат ден поставщик', 'приход поставщик',
    ]),
    ShakeAction.createOutcomeSupplierPayment: _Nouns([
      'оплат поставщик', 'плат поставщик', 'supplier payment',
      "yetkazib to'lov", 'yetkazib tolov',
    ]),
    ShakeAction.createOutcomeOther: _Nouns([
      'прочи расход', 'друг расход', 'other expense', 'boshqa chiqim',
    ]),
    ShakeAction.createOutcomeClientReturn: _Nouns([
      'возврат ден клиент', 'вернут ден клиент', 'расход клиент', 'refund',
    ]),
    ShakeAction.createOutcomeCashTransfer: _Nouns([
      'перевод касс', 'перевод в касс', 'отправ касс', 'расход касс',
      'kassaga', 'cash transfer',
    ]),
    ShakeAction.createOutcomeSalary: _Nouns([
      'зарплат', 'оклад', 'выплат зарплат', 'salary', 'maosh', 'ish haqi',
    ]),
    ShakeAction.clientSale: _Nouns([
      'продаж', 'реализац', 'отгрузк', 'продат', 'sale', 'sotuv', 'sotish',
    ]),
    ShakeAction.clientReturn: _Nouns([
      'возврат клиент', 'возврат покупател', 'client return',
      'mijoz qaytar', 'qaytarish mijoz',
    ]),
    ShakeAction.incomeGoods: _Nouns([
      'приход товар', 'поступлен товар', 'приемк', 'закупк', 'оприход',
      'goods income', 'tovar kirim',
    ]),
    ShakeAction.transfer: _Nouns([
      'перемещ', 'перенос', 'transfer', "ko'chir", 'kochir',
    ]),
    ShakeAction.writeOff: _Nouns([
      'списан', 'списа', 'спиши', 'утилиз', 'брак', 'write off',
      'hisobdan chiqar',
    ]),
    ShakeAction.supplierReturn: _Nouns([
      'возврат поставщик', 'supplier return', 'yetkazib qaytar',
    ]),
    ShakeAction.moneyIncome: _Nouns([
      'приход', 'приход ден', 'оплат', 'поступлен ден', 'пко', 'получ ден',
      'kirim', 'pul kirim', 'income', 'payment',
    ]),
    ShakeAction.moneyOutcome: _Nouns([
      'расход', 'расход ден', 'выплат', 'трат', 'рко', 'зарплат', 'chiqim',
      'pul chiqim', 'expense', 'outcome',
    ]),
    ShakeAction.referenceProduct: _Nouns([
      'товар', 'продукт', 'номенклатур', 'mahsulot', 'tovar', 'product',
      'goods',
    ]),
    ShakeAction.referenceCategory: _Nouns([
      'категор', 'kategoriya', 'category',
    ]),
    ShakeAction.referenceWarehouse: _Nouns([
      'склад', 'ombor', 'warehouse', 'storage',
    ]),
    ShakeAction.referenceSupplier: _Nouns([
      'поставщик', 'supplier', 'yetkazib', 'vendor',
    ]),
    ShakeAction.referenceCashDesk: _Nouns([
      'касс', 'kassa', 'cash',
    ]),
    ShakeAction.referenceIncomeArticle: _Nouns([
      'стат доход', 'income article', 'daromad modda',
    ]),
    ShakeAction.referenceExpenseArticle: _Nouns([
      'стат расход', 'expense article', 'xarajat modda',
    ]),
    ShakeAction.sipDial: _Nouns([
      'позвон', 'звонок', 'набр', 'номер', 'call', 'dial', "qo'ng'iroq",
      'qongiroq', 'raqam',
    ]),
    ShakeAction.sipJournal: _Nouns([
      'журнал', 'истори звонк', 'пропущен', 'history', 'log', 'tarix',
      'jurnal',
    ]),
  };

  /// Форма создания понимает те же слова, что и её список.
  static const _createBase = <ShakeAction, ShakeAction>{
    ShakeAction.createClientSale: ShakeAction.clientSale,
    ShakeAction.createClientReturn: ShakeAction.clientReturn,
    ShakeAction.createIncomeGoods: ShakeAction.incomeGoods,
    ShakeAction.createTransfer: ShakeAction.transfer,
    ShakeAction.createWriteOff: ShakeAction.writeOff,
    ShakeAction.createSupplierReturn: ShakeAction.supplierReturn,
    ShakeAction.createIncomeFromClient: ShakeAction.moneyIncome,
    ShakeAction.createIncomeOther: ShakeAction.moneyIncome,
    ShakeAction.createIncomeCashTransfer: ShakeAction.moneyIncome,
    ShakeAction.createIncomeSupplierReturn: ShakeAction.moneyIncome,
    ShakeAction.createOutcomeSupplierPayment: ShakeAction.moneyOutcome,
    ShakeAction.createOutcomeOther: ShakeAction.moneyOutcome,
    ShakeAction.createOutcomeClientReturn: ShakeAction.moneyOutcome,
    ShakeAction.createOutcomeCashTransfer: ShakeAction.moneyOutcome,
    ShakeAction.createOutcomeSalary: ShakeAction.moneyOutcome,
    ShakeAction.createProduct: ShakeAction.referenceProduct,
    ShakeAction.createWarehouse: ShakeAction.referenceWarehouse,
    ShakeAction.createSupplier: ShakeAction.referenceSupplier,
    ShakeAction.createCashDesk: ShakeAction.referenceCashDesk,
    ShakeAction.createIncomeArticle: ShakeAction.referenceIncomeArticle,
    ShakeAction.createExpenseArticle: ShakeAction.referenceExpenseArticle,
  };

  /// Одно «создать» без уточнения предлагает только главное.
  static bool _isCoreCreate(ShakeAction action) =>
      action == ShakeAction.createLead ||
      action == ShakeAction.createDeal ||
      action == ShakeAction.createTask;

  static bool _isOpenSection(ShakeAction action) =>
      action.titleKey == 'shake_action_open_section';

  static List<CommandMatch> match(
    String rawQuery,
    Iterable<String> permissions,
    String Function(String key) translate, {
    int Function(ShakeAction action)? boost,
  }) {
    final normalized = SearchText.normalize(rawQuery);
    if (normalized.isEmpty) return const [];

    final variants = <List<String>>[SearchText.tokens(normalized)];
    final swapped = SearchText.swapKeyboardLayout(rawQuery);
    if (swapped != null) variants.add(SearchText.tokens(swapped));

    final scored = <({ShakeAction action, int score, bool hasNoun})>[];
    for (final action in ShakeAction.values) {
      if (action.category == null || action == ShakeAction.globalSearch) {
        continue;
      }
      if (!action.isAllowed(permissions)) continue;
      var best = (score: 0, hasNoun: false);
      for (final tokens in variants) {
        final result = _score(action, tokens, translate);
        if (result.score > best.score) best = result;
      }
      if (best.score >= _minScore) {
        // Частота выбора только поднимает уже подходящие команды.
        final score = best.score + (boost?.call(action) ?? 0);
        scored.add((action: action, score: score, hasNoun: best.hasNoun));
      }
    }
    // «создать клиента» не должен тянуть «создать сделку» только за глагол.
    final anyNoun = scored.any((entry) => entry.hasNoun);
    final matches = scored
        .where((entry) => !anyNoun || entry.hasNoun)
        .map((entry) => CommandMatch(entry.action, entry.score))
        .toList()
      // При равных очках выше то, что объявлено раньше: лиды, сделки и
      // задачи важнее документов, документы — справочников.
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0 ? byScore : a.action.index.compareTo(b.action.index);
      });
    return matches.take(_maxResults).toList(growable: false);
  }

  static ({int score, bool hasNoun}) _score(
    ShakeAction action,
    List<String> tokens,
    String Function(String key) translate,
  ) {
    final category = action.category!;
    var noun = 0;
    for (final source in [action, _createBase[action]]) {
      final own = _actionNouns[source];
      if (own != null) noun = math.max(noun, _phrasesScore(own, tokens));
    }
    final shared = _categoryNouns[category];
    if (shared != null) noun = math.max(noun, _phrasesScore(shared, tokens));
    // Своё название тоже ищется: «приход товаров», «лиды».
    final titleKey = _isOpenSection(action) ? category.titleKey : action.titleKey;
    final title = SearchText.normalize(translate(titleKey));
    noun = math.max(noun, _phrasesScore(_Nouns([title]), tokens));

    final hasCreate = _matchesAny(tokens, _createVerbs);
    final hasOpen = _matchesAny(tokens, _openVerbs);

    final hasNoun = noun > 0;
    if (action.isCreate) {
      if (!hasNoun) {
        final bare = hasCreate && _isCoreCreate(action);
        return (score: bare ? _minScore : 0, hasNoun: false);
      }
      return (score: noun + (hasCreate ? 8 : -2), hasNoun: true);
    }
    if (!hasNoun) return (score: 0, hasNoun: false);
    if (hasCreate) return (score: noun - 4, hasNoun: true);
    return (score: noun + (hasOpen ? 5 : 2), hasNoun: true);
  }

  static int _phrasesScore(_Nouns nouns, List<String> tokens) {
    var best = 0;
    for (final phrase in nouns.phrases) {
      final words = phrase.split(' ').where((w) => w.isNotEmpty).toList();
      if (words.isEmpty) continue;
      final all = words.every(
        (word) => tokens.any((token) => SearchText.wordMatches(token, word)),
      );
      if (all) best = math.max(best, nouns.weight * words.length);
    }
    return best;
  }

  static bool _matchesAny(List<String> tokens, List<String> stems) => tokens.any(
        (token) => stems.any((stem) => SearchText.wordMatches(token, stem)),
      );
}
