import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Минимальный запас над нижней панелью.
/// Карточка должна останавливаться выше панели, а не отскакивать назад.
const double kNavListClearance = 96;

/// Отступ снизу, чтобы последняя карточка могла уехать выше нижней панели.
EdgeInsets paddingAboveNav(
  BuildContext context, {
  EdgeInsets base = EdgeInsets.zero,
}) {
  final bottom = math.max(base.bottom, kNavListClearance) +
      MediaQuery.paddingOf(context).bottom;
  return base.copyWith(bottom: bottom);
}
