import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/global_search/liquid_glass.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Подсказка над поиском: «Создать лида с номером +992…».
class ClipboardPhoneBanner extends StatelessWidget {
  const ClipboardPhoneBanner({
    super.key,
    required this.phone,
    required this.onCreate,
    required this.onDismiss,
  });

  /// Пусто, если номер ещё не прочитан (iOS читает только по нажатию).
  final String phone;
  final VoidCallback onCreate;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final translate = AppLocalizations.of(context)!.translate;
    final radius = BorderRadius.circular(22);

    return Dismissible(
      key: const ValueKey('clipboard_phone_banner'),
      direction: DismissDirection.down,
      onDismissed: (_) => onDismiss(),
      child: LiquidGlass(
        radius: 22,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: () {
              HapticFeedback.selectionClick();
              onCreate();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
              child: Row(
                children: [
                  Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 22,
                    color: colors.textPrimary.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          translate('clipboard_lead_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: styles.bodyMd.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          phone.isEmpty
                              ? translate('clipboard_lead_copied')
                              : phone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: styles.bodySm.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
