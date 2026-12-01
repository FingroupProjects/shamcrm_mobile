import 'package:flutter/material.dart';

/// Detail sheets for analytics charts stay at 70% of the screen.
///
/// A full-height sheet draws the close button under the status bar.
/// Those taps never reach the button.
const double kAnalyticsDetailsSheetHeightFactor = 0.7;

BoxConstraints analyticsDetailsSheetConstraints(BuildContext context) {
  return BoxConstraints(
    maxWidth: 640,
    maxHeight:
        MediaQuery.sizeOf(context).height * kAnalyticsDetailsSheetHeightFactor,
  );
}
