import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/core/theme/widgets/themed_asset_icon.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CustomTextFieldDate extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool withTime;
  final String? Function(String?)? validator;
  final bool useCurrentDateAsDefault;
  final bool readOnly;
  final TextInputType keyboardType;
  final bool hasError;
  final Function(String)? onDateSelected;
  final Function(String)? onChanged;

  /// Минимальная дата в календаре. Дни раньше неё выбрать нельзя,
  /// они показываются приглушённо. null — без ограничения (с 1940 года).
  final DateTime? firstDate;

  CustomTextFieldDate({
    super.key,
    required this.controller,
    required this.label,
    this.withTime = false,
    this.validator,
    this.useCurrentDateAsDefault = false,
    this.readOnly = false,
    this.keyboardType = TextInputType.text,
    this.hasError = false,
    this.onDateSelected,
    this.onChanged,
    this.firstDate,
  }) {
    if (useCurrentDateAsDefault) {
      controller.text = withTime
          ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())
          : DateFormat('dd/MM/yyyy').format(DateTime.now());
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    DateTime initialDate = DateTime.now();
    TimeOfDay initialTime = TimeOfDay.now();

    if (controller.text.isNotEmpty) {
      try {
        if (withTime) {
          final parsedDateTime =
              DateFormat('dd/MM/yyyy HH:mm').parse(controller.text);
          initialDate = parsedDateTime;
          initialTime = TimeOfDay(
              hour: parsedDateTime.hour, minute: parsedDateTime.minute);
        } else {
          initialDate = DateFormat('dd/MM/yyyy').parse(controller.text);
        }
      } catch (e) {
        debugPrint('Ошибка парсинга даты: $e');
      }
    }

    final minDate = firstDate == null ? null : DateUtils.dateOnly(firstDate!);
    // initialDate раньше firstDate роняет showDatePicker (assert)
    if (minDate != null && initialDate.isBefore(minDate)) {
      initialDate = minDate;
    }

    String formattedDate = DateFormat('dd/MM/yyyy').format(initialDate);
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      fieldHintText: AppLocalizations.of(context)!.translate('ddmmyyyy'),
      cancelText: AppLocalizations.of(context)!.translate('back'),
      confirmText: AppLocalizations.of(context)!.translate('ok'),
      helpText: AppLocalizations.of(context)!.translate('select_date'),
      errorFormatText:
          "${AppLocalizations.of(context)!.translate('error_example')}$formattedDate",
      errorInvalidText:
          AppLocalizations.of(context)!.translate('invalid_format_date'),
      fieldLabelText: AppLocalizations.of(context)!.translate('enter_date'),
      firstDate: minDate ?? DateTime(1940),
      lastDate: DateTime(2101),
      builder: (BuildContext context, Widget? child) {
        final colors = context.appColors;
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: colors.buttonPrimaryBg,
                  onPrimary: colors.buttonPrimaryFg,
                  surface: colors.surfacePrimary,
                  onSurface: colors.textPrimary,
                ),
            dialogTheme: Theme.of(context).dialogTheme.copyWith(
                  backgroundColor: colors.surfacePrimary,
                ),
            // Недоступные (прошедшие) дни видны, но приглушены
            datePickerTheme: minDate == null
                ? null
                : Theme.of(context).datePickerTheme.copyWith(
                      dayForegroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? colors.textPrimary.withValues(alpha: 0.45)
                            : null,
                      ),
                    ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (pickedDate != null) {
      if (withTime) {
        final TimeOfDay? pickedTime = await showTimePicker(
          context: context,
          initialTime: initialTime,
          cancelText: AppLocalizations.of(context)!.translate('back'),
          confirmText: AppLocalizations.of(context)!.translate('ok'),
          helpText: AppLocalizations.of(context)!.translate('select_time'),
          minuteLabelText: AppLocalizations.of(context)!.translate('minute'),
          hourLabelText: AppLocalizations.of(context)!.translate('hour'),
          builder: (BuildContext context, Widget? child) {
            final colors = context.appColors;
            return MediaQuery(
              data:
                  MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
              child: Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: Theme.of(context).colorScheme.copyWith(
                        primary: colors.buttonPrimaryBg,
                        onPrimary: colors.buttonPrimaryFg,
                        surface: colors.surfacePrimary,
                        onSurface: colors.textPrimary,
                      ),
                  dialogTheme: Theme.of(context).dialogTheme.copyWith(
                        backgroundColor: colors.surfacePrimary,
                      ),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          initialEntryMode: TimePickerEntryMode.dial,
        );

        if (pickedTime != null) {
          final DateTime dateTime = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
          controller.text = DateFormat('dd/MM/yyyy HH:mm').format(dateTime);

          if (onDateSelected != null) {
            onDateSelected!(controller.text);
          }
          if (onChanged != null) {
            onChanged!(controller.text);
          }
        }
      } else {
        controller.text = DateFormat('dd/MM/yyyy').format(pickedDate);

        if (onDateSelected != null) {
          onDateSelected!(controller.text);
        }
        if (onChanged != null) {
          onChanged!(controller.text);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fieldFill = colors.fieldBg;
    final primaryText = context.adaptiveForegroundOn(fieldFill);
    final hintTextColor = context.adaptiveHintOn(fieldFill);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.appTextStyles.labelLg.copyWith(
            fontWeight: FontWeight.w500,
            color: primaryText,
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: readOnly ? null : () => _selectDate(context),
          child: AbsorbPointer(
            child: TextFormField(
              controller: controller,
              validator: validator,
              readOnly: readOnly,
              keyboardType: keyboardType,
              decoration: InputDecoration(
                hintText: withTime ? '__/__/____ __:__' : '__/__/____',
                hintStyle: context.appTextStyles.bodySm.copyWith(
                  color: hintTextColor,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ThemedDateIcon(
                    size: 18,
                    color: primaryText,
                    background: fieldFill,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: hasError
                      ? BorderSide(color: context.appColors.error, width: 1.5)
                      : BorderSide(
                          color: context.appColors.borderSubtle, width: 1),
                ),
                errorStyle: context.appTextStyles.bodyMd.copyWith(
                  color: context.appColors.error,
                  fontWeight: FontWeight.w400,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: hasError
                      ? BorderSide(color: context.appColors.error, width: 1.5)
                      : BorderSide(
                          color: context.appColors.borderSubtle, width: 1),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: context.appColors.error,
                    width: 1.5,
                  ),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: context.appColors.error,
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: hasError
                      ? BorderSide(color: context.appColors.error, width: 1.5)
                      : BorderSide(
                          color: context.appColors.buttonPrimaryBg
                              .withValues(alpha: 0.6),
                          width: 1.2,
                        ),
                ),
                filled: true,
                fillColor: fieldFill,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              ),
              style: context.appTextStyles.bodyLg.copyWith(
                color: primaryText,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
