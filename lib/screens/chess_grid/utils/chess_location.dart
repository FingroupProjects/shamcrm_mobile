import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Текущая позиция для форм шахматки. Как в «Рабочем дне» и выборе места
/// в чатах: проверяет, включена ли геолокация и выданы ли права, и при
/// отказе показывает понятное сообщение с кнопкой «Открыть настройки».
/// Возвращает null, если позицию получить нельзя (сообщение уже показано).
/// Безопасна, если экран закрыли во время определения.
Future<Position?> chessCurrentPosition(BuildContext context) async {
  void fail(String key, String fallback, {VoidCallback? openSettings}) {
    if (!context.mounted) return;
    showCustomSnackBar(
      context: context,
      message: context.tr(key, fallback: fallback),
      isSuccess: false,
      actionLabel: openSettings == null
          ? null
          : context.tr('open_settings', fallback: 'Открыть настройки'),
      onAction: openSettings,
    );
  }

  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      fail(
        'geolocation_disabled',
        'Геолокация выключена',
        openSettings: () => Geolocator.openLocationSettings(),
      );
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      fail('geolocation_access_denied', 'Доступ к геолокации запрещён');
      return null;
    }
    if (permission == LocationPermission.deniedForever) {
      fail(
        'geolocation_access_denied',
        'Доступ к геолокации запрещён',
        openSettings: () => Geolocator.openAppSettings(),
      );
      return null;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return context.mounted ? position : null;
  } catch (e) {
    debugPrint('chessCurrentPosition: $e');
    fail('failed_to_get_geoposition', 'Не удалось определить местоположение');
    return null;
  }
}
