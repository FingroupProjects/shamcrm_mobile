import 'dart:ui';

import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/chats/chat_appearance.dart';
import 'package:flutter/material.dart';

/// Плашка «Диалог #12 создан» / «Диалог #11 закрыт: …» в ленте чата.
/// По центру, в стиле плашки даты.
class ChatDialogEventChip extends StatelessWidget {
  const ChatDialogEventChip({
    super.key,
    required this.label,
    required this.isClosed,
  });

  final String label;
  final bool isClosed;

  @override
  Widget build(BuildContext context) {
    final appearance = ChatAppearanceScope.of(context);
    final colors = context.appColors;
    final textColor = colors.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: appearance.chromeBlurSigma(),
              sigmaY: appearance.chromeBlurSigma(),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: appearance.chromeSurfaceColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.borderSubtle.withValues(alpha: 0.28),
                ),
              ),
              // Иконка — часть текста: при переносе всё остаётся по центру.
              child: Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          isClosed
                              ? Icons.check_circle_outline_rounded
                              : Icons.chat_bubble_outline_rounded,
                          size: 14,
                          color: textColor,
                        ),
                      ),
                    ),
                    TextSpan(text: label),
                  ],
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: appearance.scaledFont(12),
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
