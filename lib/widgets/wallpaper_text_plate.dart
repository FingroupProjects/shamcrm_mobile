import 'dart:ui';

import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:flutter/material.dart';

/// Подложка для текста, лежащего прямо на обоях.
///
/// Обои бывают любой яркости, поэтому цвет текста сам по себе не спасает:
/// тёмный пропадает на тёмной картинке, светлый — на светлой. Плашка цвета
/// поверхности темы (с размытием фона) даёт тот же контраст, что у карточек,
/// в светлой и тёмной теме.
class WallpaperTextPlate extends StatelessWidget {
  const WallpaperTextPlate({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.borderRadius = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: colors.surfacePrimary.withValues(alpha: 0.78),
            borderRadius: radius,
            border: Border.all(
              color: colors.borderSubtle.withValues(alpha: 0.5),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
