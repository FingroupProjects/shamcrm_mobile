import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/custom_button.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

Future<bool> showChessDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => _ChessDeleteDialog(title: title, message: message),
  );
  return confirmed == true;
}

class _ChessDeleteDialog extends StatelessWidget {
  final String title;
  final String message;

  const _ChessDeleteDialog({
    required this.title,
    required this.message,
  });

  @override

  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cancel = AppLocalizations.of(context)?.translate('cancel') ?? 'Отмена';
    final delete = AppLocalizations.of(context)?.translate('delete') ?? 'Удалить';

    return AlertDialog(
      backgroundColor: colors.surfacePrimary,
      title: Center(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ),
      content: Text(
        message,
        style: TextStyle(
          fontSize: 16,
          fontFamily: 'Gilroy',
          fontWeight: FontWeight.w500,
          color: colors.textPrimary,
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: CustomButton(
                buttonText: cancel,
                onPressed: () => Navigator.of(context).pop(false),
                buttonColor: colors.buttonDangerBg,
                textColor: colors.buttonDangerFg,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CustomButton(
                buttonText: delete,
                onPressed: () => Navigator.of(context).pop(true),
                buttonColor: colors.buttonPrimaryBg,
                textColor: colors.buttonPrimaryFg,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
