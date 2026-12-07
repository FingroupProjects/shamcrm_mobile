import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:flutter/services.dart';

/// Ограничения для полей «Паспорт (серия и номер)» и «ИНН».
///
/// Паспорт — ICAO Doc 9303 (международный стандарт машиночитаемых
/// документов, по нему печатается MRZ-строка любого загранпаспорта):
/// номер документа состоит только из латинских A–Z и цифр 0–9.
/// Длина: по ICAO номер до 9 знаков; 10 — внутренний паспорт РФ
/// (серия 4 цифры + номер 6 цифр). Примеры СНГ:
///   UZ AA1234567, KG/BY/AM AN1234567, KZ N12345678, AZ C12345678,
///   TJ 400123456, RU 4506123456 (внутр.) / 751234567 (загран).
///
/// ИНН — единого мирового стандарта нет, берём форматы СНГ:
///   8  — Армения (ИНН/TIN)
///   9  — Узбекистан (ИНН), Таджикистан (ИНН), Беларусь (УНП)
///   10 — Россия (ИНН юрлица), Азербайджан (VÖEN)
///   12 — Россия (ИНН физлица), Казахстан (ИИН/БИН)
///   14 — Узбекистан (ПИНФЛ), Кыргызстан (ИНН)
class IdentityDocumentRules {
  IdentityDocumentRules._();

  static const passportMinLength = 6;
  static const passportMaxLength = 10;
  static const innLengths = <int>{8, 9, 10, 12, 14};
  static const innMaxLength = 14;

  static String get passportHint =>
      chessTr('chess_grid_res_passport_hint', 'например: AA1234567');
  static String get passportFormatError => chessTr(
      'chess_grid_res_passport_format_error',
      'Паспорт: латинские буквы и цифры, от 6 до 10 знаков');
  static String get innFormatError =>
      chessTr('chess_grid_res_inn_format_error', 'ИНН: 8, 9, 10, 12 или 14 цифр');

  /// Кириллица, которая выглядит как латиница: на русской раскладке
  /// «АА» набирается кириллицей, а в паспорте это латинские AA.
  static const _cyrillicLookalikes = <String, String>{
    'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H',
    'О': 'O', 'Р': 'P', 'С': 'C', 'Т': 'T', 'У': 'Y', 'Х': 'X',
    'І': 'I', 'Ј': 'J', 'Ѕ': 'S',
  };

  /// Приводит номер паспорта к виду ICAO: заглавные A–Z и 0–9,
  /// похожая кириллица заменяется латиницей, остальное отбрасывается.
  static String normalizePassport(String input) {
    final buffer = StringBuffer();
    for (final rune in input.toUpperCase().runes) {
      var char = String.fromCharCode(rune);
      char = _cyrillicLookalikes[char] ?? char;
      if (RegExp(r'[A-Z0-9]').hasMatch(char)) buffer.write(char);
    }
    return buffer.toString();
  }

  static String normalizeInn(String input) =>
      input.replaceAll(RegExp(r'[^0-9]'), '');

  /// null — значение подходит (пустое тоже: обязательность проверяется отдельно).
  static String? validatePassport(String input) {
    final value = normalizePassport(input);
    if (value.isEmpty) return null;
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (value.length < passportMinLength ||
        value.length > passportMaxLength ||
        digits < 5) {
      return passportFormatError;
    }
    return null;
  }

  static String? validateInn(String input) {
    final value = normalizeInn(input);
    if (value.isEmpty) return null;
    return innLengths.contains(value.length) ? null : innFormatError;
  }

  static List<TextInputFormatter> get passportFormatters => [
        _PassportInputFormatter(),
        LengthLimitingTextInputFormatter(passportMaxLength),
      ];

  static List<TextInputFormatter> get innFormatters => [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(innMaxLength),
      ];
}

class _PassportInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = IdentityDocumentRules.normalizePassport(newValue.text);
    if (text == newValue.text) return newValue;
    // Курсор ставим по числу допустимых символов слева от него.
    final cursor = newValue.selection.end.clamp(0, newValue.text.length);
    final before = IdentityDocumentRules.normalizePassport(
      newValue.text.substring(0, cursor),
    ).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: before.clamp(0, text.length)),
    );
  }
}
