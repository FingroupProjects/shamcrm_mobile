import 'package:flutter/widgets.dart';

/// Тексты новогоднего режима. Сборка внутренняя, поэтому держим их здесь,
/// а не в общих файлах переводов.
abstract final class FestiveStrings {
  static String of(BuildContext context, String key) {
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru';
    return (_texts[lang] ?? _texts['ru']!)[key] ?? _texts['ru']![key] ?? key;
  }

  static String month(BuildContext context, int month) =>
      of(context, 'month_$month');

  static const Map<String, Map<String, String>> _texts = {
    'ru': {
      'countdown_title': 'До Нового {year} года',
      'countdown_days': 'дн',
      'happy_new_year': 'С Новым {year} годом!',
      'review_button': 'Итоги {year}',
      'review_intro_title': 'Твой {year}\nв shamCRM',
      'review_intro_hint': 'Нажимай, чтобы листать',
      'review_leads': 'лидов',
      'review_leads_hint': 'Каждый — новая возможность',
      'review_deals': 'сделок',
      'review_deals_sum': 'на сумму {sum}',
      'review_conversion': 'конверсия',
      'review_conversion_hint': 'Столько лидов стали сделками',
      'review_tasks': 'задач выполнено',
      'review_best_month': 'Самый продуктивный месяц — {month}',
      'review_favorite': 'Любимая команда в поиске',
      'review_favorite_hint': 'Использована {count} раз',
      'review_final_title': 'С наступающим\n{year}!',
      'review_final_hint': 'Спасибо, что работаешь с нами',
      'review_close': 'Закрыть',
      'month_1': 'январь',
      'month_2': 'февраль',
      'month_3': 'март',
      'month_4': 'апрель',
      'month_5': 'май',
      'month_6': 'июнь',
      'month_7': 'июль',
      'month_8': 'август',
      'month_9': 'сентябрь',
      'month_10': 'октябрь',
      'month_11': 'ноябрь',
      'month_12': 'декабрь',
    },
    'en': {
      'countdown_title': 'Until New Year {year}',
      'countdown_days': 'd',
      'happy_new_year': 'Happy New Year {year}!',
      'review_button': '{year} recap',
      'review_intro_title': 'Your {year}\nin shamCRM',
      'review_intro_hint': 'Tap to continue',
      'review_leads': 'leads',
      'review_leads_hint': 'Each one is a new opportunity',
      'review_deals': 'deals',
      'review_deals_sum': 'worth {sum}',
      'review_conversion': 'conversion',
      'review_conversion_hint': 'That many leads became deals',
      'review_tasks': 'tasks completed',
      'review_best_month': 'Most productive month — {month}',
      'review_favorite': 'Favourite search command',
      'review_favorite_hint': 'Used {count} times',
      'review_final_title': 'Happy New Year\n{year}!',
      'review_final_hint': 'Thank you for working with us',
      'review_close': 'Close',
      'month_1': 'January',
      'month_2': 'February',
      'month_3': 'March',
      'month_4': 'April',
      'month_5': 'May',
      'month_6': 'June',
      'month_7': 'July',
      'month_8': 'August',
      'month_9': 'September',
      'month_10': 'October',
      'month_11': 'November',
      'month_12': 'December',
    },
    'uz': {
      'countdown_title': '{year}-yil Yangi yiligacha',
      'countdown_days': 'kun',
      'happy_new_year': 'Yangi {year}-yil muborak!',
      'review_button': '{year} yakunlari',
      'review_intro_title': 'Sizning {year}-yilingiz\nshamCRM’da',
      'review_intro_hint': 'Davom etish uchun bosing',
      'review_leads': 'lid',
      'review_leads_hint': 'Har biri — yangi imkoniyat',
      'review_deals': 'bitim',
      'review_deals_sum': '{sum} summaga',
      'review_conversion': 'konversiya',
      'review_conversion_hint': 'Shuncha lid bitimga aylandi',
      'review_tasks': 'vazifa bajarildi',
      'review_best_month': 'Eng samarali oy — {month}',
      'review_favorite': 'Qidiruvdagi sevimli buyruq',
      'review_favorite_hint': '{count} marta ishlatilgan',
      'review_final_title': 'Yangi {year}-yil\nmuborak!',
      'review_final_hint': 'Biz bilan ishlaganingiz uchun rahmat',
      'review_close': 'Yopish',
      'month_1': 'yanvar',
      'month_2': 'fevral',
      'month_3': 'mart',
      'month_4': 'aprel',
      'month_5': 'may',
      'month_6': 'iyun',
      'month_7': 'iyul',
      'month_8': 'avgust',
      'month_9': 'sentabr',
      'month_10': 'oktabr',
      'month_11': 'noyabr',
      'month_12': 'dekabr',
    },
  };
}

extension FestiveFormat on String {
  String fill(Map<String, Object> values) {
    var result = this;
    values.forEach(
        (key, value) => result = result.replaceAll('{$key}', '$value'));
    return result;
  }
}
