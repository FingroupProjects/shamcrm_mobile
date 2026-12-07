import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:flutter/material.dart';

class _TermOption {
  final int days;
  final String title;

  const _TermOption(this.days, this.title);

  @override
  bool operator ==(Object other) => other is _TermOption && other.days == days;

  @override
  int get hashCode => days.hashCode;

  @override
  String toString() => title;
}

/// «Срок брони» как выбор из готовых сроков (только для tojsokhtmontj, как на вебе).
/// Выглядит так же, как поля «Пол» и «Статус». Поле необязательное, выбрать
/// можно один вариант; крестик справа снимает выбор.
/// На сервер уходит `booking_days` (3 / 10), с сервера приходит так же.
class BookingTermSelect extends StatelessWidget {
  final int? selectedDays;
  final ValueChanged<int?> onChanged;

  const BookingTermSelect({
    super.key,
    required this.selectedDays,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final items = [
      _TermOption(3, context.tr('chess_grid_booking_term_3_days', fallback: '3 дня')),
      _TermOption(10, context.tr('chess_grid_booking_term_10_days', fallback: '10 дней')),
    ];
    _TermOption? selected;
    for (final item in items) {
      if (item.days == selectedDays) selected = item;
    }
    final hint = context.tr('chess_grid_booking_term_hint', fallback: 'Выберите срок брони');

    TextStyle style(Color color) => TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          fontFamily: 'Gilroy',
          color: color,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('chess_grid_booking_term', fallback: 'Срок брони'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            fontFamily: 'Gilroy',
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        CustomDropdown<_TermOption>.search(
          key: ValueKey('booking-term-${selected?.days}'),
          items: items,
          initialItem: selected,
          excludeSelected: false,
          // Крестик сбрасывает выбор — поле необязательное.
          canClear: true,
          overlayHeight: 280,
          searchHintText: context.tr('chess_grid_search', fallback: 'Поиск'),
          noResultFoundText: context.tr('chess_grid_nothing_found', fallback: 'Ничего не найдено'),
          listItemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: AppFieldStyle.dropdownDecoration(context),
          listItemBuilder: (context, item, isSelected, onItemSelect) =>
              Text(item.title, style: style(colors.textPrimary)),
          headerBuilder: (context, item, enabled) =>
              Text(item.title, style: style(colors.textPrimary)),
          hintBuilder: (context, _, enabled) => Text(hint, style: style(colors.textSecondary)),
          onChanged: (value) => onChanged(value?.days),
        ),
      ],
    );
  }
}
