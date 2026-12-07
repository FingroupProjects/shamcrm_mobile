import 'package:flutter/material.dart';

/// Маска для ручного ввода даты (значок карандаша) во всех календарях
/// приложения: showDatePicker и showDateRangePicker.
///
/// Встроенное поле Flutter не принимает inputFormatters, поэтому маска
/// подключается глобально: слушаем смену фокуса, и если фокус попал в
/// текстовое поле внутри DatePickerDialog / DateRangePickerDialog, вешаем
/// на его контроллер форматирование. Пользователь печатает цифры, а
/// разделители появляются сами: 03122026 → 03.12.2026.
///
/// Формат (разделитель и порядок частей) берётся у самого календаря через
/// MaterialLocalizations.formatCompactDate, поэтому совпадает с тем, что
/// календарь потом разбирает: ru — 03.12.2026, en — 12/03/2026 и т.д.
class DatePickerInputMask {
  DatePickerInputMask._();

  static FocusManager? _installedOn;
  static final Expando<bool> _attached = Expando<bool>('datePickerMask');

  /// Вызвать при старте приложения. Повторный вызов безопасен.
  static void install() {
    final manager = FocusManager.instance;
    if (identical(_installedOn, manager)) return;
    _installedOn?.removeListener(_onFocusChanged);
    _installedOn = manager;
    manager.addListener(_onFocusChanged);
  }

  static void _onFocusChanged() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null || !context.mounted) return;

    final editable = context.findAncestorStateOfType<EditableTextState>();
    if (editable == null) return;

    final inDatePicker =
        context.findAncestorWidgetOfExactType<DatePickerDialog>() != null ||
            context.findAncestorWidgetOfExactType<DateRangePickerDialog>() !=
                null;
    if (!inDatePicker) return;

    final controller = editable.widget.controller;
    if (_attached[controller] == true) return;
    _attached[controller] = true;

    final localizations = MaterialLocalizations.of(context);
    final format = _MaskFormat.fromLocalizations(localizations);

    void apply() {
      final value = controller.value;
      // Не мешаем вводу иероглифов/автозамене, пока идёт composing.
      if (value.composing.isValid && !value.composing.isCollapsed) return;
      final masked = format.apply(value);
      if (masked.text != value.text) controller.value = masked;
    }

    // Поле открывается с уже выбранной датой. В некоторых локалях она без
    // ведущих нулей (en: 3/5/2026) — переписываем её полностью, иначе маска
    // склеит цифры неправильно.
    final initial = localizations.parseCompactDate(controller.text);
    if (initial != null) {
      final text = format.formatDate(initial);
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } else {
      apply();
    }
    controller.addListener(apply);
  }
}

class _MaskFormat {
  _MaskFormat(this.groups, this.separator, this.order);

  /// Длины частей даты по порядку, например [2, 2, 4] или [4, 2, 2].
  final List<int> groups;
  final String separator;

  /// Порядок частей: 'd', 'm', 'y' (ru — d m y, en — m d y).
  final List<String> order;

  String formatDate(DateTime date) {
    String part(String key) => switch (key) {
          'd' => date.day.toString().padLeft(2, '0'),
          'm' => date.month.toString().padLeft(2, '0'),
          _ => date.year.toString().padLeft(4, '0'),
        };
    return order.map(part).join(separator);
  }

  int get maxDigits => groups.fold(0, (sum, g) => sum + g);

  factory _MaskFormat.fromLocalizations(MaterialLocalizations l10n) {
    // Дата с двузначными днём и месяцем показывает реальный формат локали.
    final sample = l10n.formatCompactDate(DateTime(2033, 11, 22));
    final parts = RegExp(r'\d+').allMatches(sample).map((m) => m.group(0)!);
    final separatorMatch = RegExp(r'[^\d]+').firstMatch(sample);
    final list = parts.toList();
    final groups = list.map((p) => p.length).toList();
    final order = list
        .map((p) => p == '2033' ? 'y' : (p == '11' ? 'm' : 'd'))
        .toList();
    if (groups.length != 3 ||
        separatorMatch == null ||
        order.toSet().length != 3) {
      return _MaskFormat(const [2, 2, 4], '.', const ['d', 'm', 'y']);
    }
    return _MaskFormat(groups, separatorMatch.group(0)!, order);
  }

  TextEditingValue apply(TextEditingValue value) {
    final text = value.text;
    final cursor = value.selection.isValid
        ? value.selection.end.clamp(0, text.length)
        : text.length;

    // Сколько цифр стоит левее курсора — чтобы вернуть курсор на то же место.
    final digitsBeforeCursor =
        text.substring(0, cursor).replaceAll(RegExp(r'\D'), '').length;
    var digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) digits = digits.substring(0, maxDigits);

    final buffer = StringBuffer();
    var newCursor = 0;
    var index = 0;
    for (var g = 0; g < groups.length && index < digits.length; g++) {
      // Разделитель ставим, только когда начинается следующая часть:
      // так Backspace после «03.» не упирается в автоматическую точку.
      if (g > 0) buffer.write(separator);
      final end = (index + groups[g]).clamp(0, digits.length);
      for (; index < end; index++) {
        buffer.write(digits[index]);
        if (index + 1 == digitsBeforeCursor) newCursor = buffer.length;
      }
    }
    final masked = buffer.toString();
    if (digitsBeforeCursor == 0) newCursor = 0;
    if (digitsBeforeCursor >= digits.length) newCursor = masked.length;

    return TextEditingValue(
      text: masked,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }
}
