import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

const salaryMonthKeys = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

Future<DateTime?> showSalaryMonthPicker(
  BuildContext context, {
  DateTime? initial,
}) {
  final start = initial ?? DateTime.now();
  return showDialog<DateTime>(
    context: context,
    builder: (context) => _SalaryMonthDialog(initial: start),
  );
}

class _SalaryMonthDialog extends StatefulWidget {
  const _SalaryMonthDialog({required this.initial});

  final DateTime initial;

  @override
  State<_SalaryMonthDialog> createState() => _SalaryMonthDialogState();
}

class _SalaryMonthDialogState extends State<_SalaryMonthDialog> {
  late int _year;
  bool _pickingYear = false;

  @override
  void initState() {
    super.initState();
    _year = widget.initial.year;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;

    return Dialog(
      backgroundColor: colors.surfacePrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _year -= 1),
                  icon: Icon(Icons.chevron_left, color: colors.iconPrimary),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _pickingYear = !_pickingYear),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '$_year',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _year += 1),
                  icon: Icon(Icons.chevron_right, color: colors.iconPrimary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_pickingYear)
              SizedBox(
                height: 280,
                child: GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.2,
                  children: [
                    for (var year = DateTime.now().year - 8;
                        year <= DateTime.now().year + 8;
                        year++)
                      _monthButton(
                        label: '$year',
                        selected: year == _year,
                        onTap: () => setState(() {
                          _year = year;
                          _pickingYear = false;
                        }),
                      ),
                  ],
                ),
              )
            else
              GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.2,
              children: [
                for (var index = 0; index < salaryMonthKeys.length; index++)
                  _monthButton(
                    label: l10n.translate(salaryMonthKeys[index]),
                    selected: _year == widget.initial.year &&
                        index + 1 == widget.initial.month,
                    onTap: () => Navigator.pop(
                      context,
                      DateTime(_year, index + 1, 1),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    return Material(
      color: selected ? colors.buttonPrimaryBg : colors.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? colors.buttonPrimaryFg : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
