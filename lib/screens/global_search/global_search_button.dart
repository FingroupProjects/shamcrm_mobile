import 'package:crm_task_manager/core/festive/festive_capsule_painter.dart';
import 'package:crm_task_manager/core/festive/festive.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/global_search/liquid_glass.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Маленькая таблетка «Поиск» из Liquid Glass над нижней панелью —
/// как над доком в iOS.
class GlobalSearchButton extends StatelessWidget {
  const GlobalSearchButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label =
        AppLocalizations.of(context)!.translate('global_search_title');
    final foreground = colors.textPrimary.withValues(alpha: 0.75);

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        child: Padding(
          // Запас по высоте, чтобы попадать пальцем было легко.
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          child: _withSnow(
            context,
            LiquidGlass(
              radius: 14,
              child: SizedBox(
                height: 28,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.search_rounded, size: 15, color: foreground),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: context.appTextStyles.bodySm.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _withSnow(BuildContext context, Widget pill) {
    if (!Festive.enabled) return pill;
    return CustomPaint(
      foregroundPainter: FestiveCapsulePainter(
        radius: 14,
        isDark: Theme.of(context).brightness == Brightness.dark,
        lights: false,
      ),
      child: pill,
    );
  }
}
