import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

/// Перевод ключа. Значение вида «Chess Grid Foo» у ключей chess_grid_* —
/// это автозаглушка, а не перевод, поэтому берём fallback. Для общих
/// ключей («retry» → «Retry», «save» → «Save») совпадение с Title Case —
/// нормальный перевод, его не отбрасываем (раньше на английском такие
/// кнопки показывались по-русски).
String _chessTranslate(AppLocalizations? l10n, String key, String? fallback) {
  final value = l10n?.translate(key);
  if (value != null && value.isNotEmpty && value != key) {
    if (!key.startsWith('chess_grid_')) return value;
    final generatedTitleCase = key
        .split('_')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
    if (value != generatedTitleCase) return value;
  }
  return fallback ?? key;
}

extension ChessGridContextL10n on BuildContext {
  AppLocalizations? get l10n => AppLocalizations.of(this);

  String tr(String key, {String? fallback}) => _chessTranslate(l10n, key, fallback);
}

class ChessGridL10n {
  static String tr(BuildContext context, String key, {String? fallback}) =>
      _chessTranslate(AppLocalizations.of(context), key, fallback);

  static String statusLabel(BuildContext context, ApartmentStatus status) {
    final key = switch (status) {
      ApartmentStatus.available => 'chess_grid_available',
      ApartmentStatus.booked => 'chess_grid_booked',
      ApartmentStatus.sold => 'chess_grid_sold',
      ApartmentStatus.reserved => 'chess_grid_reserved',
    };
    return tr(context, key, fallback: status.labelRu);
  }

  static String dealTypeLabel(BuildContext context, DealType dealType) {
    final key = switch (dealType) {
      DealType.cash => 'chess_grid_deal_cash',
      DealType.installment => 'chess_grid_deal_installment',
      DealType.mixed => 'chess_grid_deal_mixed',
    };
    return tr(context, key, fallback: dealType.labelRu);
  }

  static String orderStatusLabel(BuildContext context, OrderStatus status) {
    final key = switch (status) {
      OrderStatus.inProgress => 'chess_grid_order_in_progress',
      OrderStatus.success => 'chess_grid_order_success',
      OrderStatus.rejected => 'chess_grid_order_rejected',
    };
    return tr(context, key, fallback: status.labelRu);
  }

  static String complexPlural(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n?.locale.languageCode ?? 'ru';
    if (lang == 'uz') {
      // По-узбекски после числа — единственное число: «3 majmua».
      return l10n?.translate('chess_grid_plural_complex_one') ?? 'majmua';
    }
    if (lang == 'en') {
      return count == 1
          ? (l10n?.translate('chess_grid_plural_complex_one') ?? 'complex')
          : (l10n?.translate('chess_grid_plural_complex_many') ?? 'complexes');
    }
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) {
      return l10n?.translate('chess_grid_plural_complex_one') ?? 'комплекс';
    }
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return l10n?.translate('chess_grid_plural_complex_few') ?? 'комплекса';
    }
    return l10n?.translate('chess_grid_plural_complex_many') ?? 'комплексов';
  }

  static String buildingPlural(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n?.locale.languageCode ?? 'ru';
    if (lang == 'uz') {
      // По-узбекски после числа — единственное число: «3 korpus».
      return l10n?.translate('chess_grid_plural_building_one') ?? 'korpus';
    }
    if (lang == 'en') {
      return count == 1
          ? (l10n?.translate('chess_grid_plural_building_one') ?? 'building')
          : (l10n?.translate('chess_grid_plural_building_many') ?? 'buildings');
    }
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) {
      return l10n?.translate('chess_grid_plural_building_one') ?? 'корпус';
    }
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return l10n?.translate('chess_grid_plural_building_few') ?? 'корпуса';
    }
    return l10n?.translate('chess_grid_plural_building_many') ?? 'корпусов';
  }

  static String apartmentPlural(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n?.locale.languageCode ?? 'ru';
    if (lang == 'uz') {
      // По-узбекски после числа — единственное число: «3 kvartira».
      return l10n?.translate('chess_grid_plural_apt_one') ?? 'kvartira';
    }
    if (lang == 'en') {
      return count == 1
          ? (l10n?.translate('chess_grid_plural_apt_one') ?? 'apartment')
          : (l10n?.translate('chess_grid_plural_apt_many') ?? 'apartments');
    }
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) {
      return l10n?.translate('chess_grid_plural_apt_one') ?? 'квартира';
    }
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return l10n?.translate('chess_grid_plural_apt_few') ?? 'квартиры';
    }
    return l10n?.translate('chess_grid_plural_apt_many') ?? 'квартир';
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Перевод с параметрами и ошибки шахматки
// ─────────────────────────────────────────────────────────────────────────────

String _fillArgs(String template, Map<String, Object?> args) {
  var result = template;
  args.forEach((name, value) {
    result = result.replaceAll('{$name}', value?.toString() ?? '');
  });
  return result;
}

extension ChessGridContextL10nArgs on BuildContext {
  /// Перевод с подстановкой параметров: «Удалить квартиру № {number}?».
  String trArgs(String key, {required String fallback, Map<String, Object?> args = const {}}) {
    return _fillArgs(tr(key, fallback: fallback), args);
  }
}

/// Перевод там, где нет BuildContext (модели, контроллер, PDF, API):
/// язык берём у корневого навигатора приложения.
/// chessTr('chess_grid_x', 'Русский текст {n}', {'n': 5}).
String chessTr(String key, String fallback, [Map<String, Object?> args = const {}]) {
  final context = ApiService.navigatorKey.currentContext;
  final l10n = context == null ? null : AppLocalizations.of(context);
  return _fillArgs(_chessTranslate(l10n, key, fallback), args);
}

/// Текст ошибки для пользователя на текущем языке.
String chessErrorText(BuildContext context, Object error) {
  if (error is ChessException) {
    // Значения параметров тоже могут быть ошибками шахматки.
    final args = error.args.map((k, v) => MapEntry(k, v is ChessException ? chessErrorText(context, v) : v));
    return context.trArgs(error.key, fallback: error.fallback, args: args);
  }
  return error.toString().replaceFirst('Exception: ', '');
}

// ── Дни недели и график работы ─────────────────────────────────────────────

const List<String> _dayShortRu = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const List<String> _dayFullRu = [
  'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье',
];
const List<String> _dayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// Короткое название дня (1 = понедельник) на языке пользователя.
String chessDayShort(BuildContext context, int dayIndex) {
  final i = (dayIndex - 1).clamp(0, 6);
  return context.tr('chess_grid_day_short_${_dayKeys[i]}', fallback: _dayShortRu[i]);
}

/// Полное название дня (1 = понедельник) на языке пользователя.
String chessDayFull(BuildContext context, int dayIndex) {
  final i = (dayIndex - 1).clamp(0, 6);
  return context.tr('chess_grid_day_full_${_dayKeys[i]}', fallback: _dayFullRu[i]);
}

/// График хранится на сервере по-русски («Пн–Пт: 09:00 – 18:00») — это
/// формат данных. Для показа переводим дни и «Выходной».
String localizeScheduleSummary(BuildContext context, String summary) {
  var result = summary.replaceAll(
    'Выходной',
    context.tr('chess_grid_day_off', fallback: 'Выходной'),
  );
  for (var i = 0; i < 7; i++) {
    result = result.replaceAll(_dayShortRu[i], chessDayShort(context, i + 1));
  }
  return result;
}
