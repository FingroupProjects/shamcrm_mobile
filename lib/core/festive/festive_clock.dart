import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Общие часы для мерцания гирлянд. Один тикер на всё приложение,
/// примерно 12 кадров в секунду и только пока есть подписчики.
class FestiveClock extends ChangeNotifier {
  FestiveClock._();

  static final FestiveClock instance = FestiveClock._();

  static const Duration _frame = Duration(milliseconds: 80);

  Ticker? _ticker;
  Duration _elapsed = Duration.zero;
  Duration _lastNotified = Duration.zero;
  Duration _offset = Duration.zero;
  double seconds = 0;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_ticker == null) {
      _elapsed = Duration.zero;
      _lastNotified = Duration.zero;
      _ticker = Ticker(_tick)..start();
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners && _ticker != null) {
      _offset += _elapsed;
      _ticker!.dispose();
      _ticker = null;
    }
  }

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    if (elapsed - _lastNotified < _frame) return;
    _lastNotified = elapsed;
    seconds =
        (_offset + elapsed).inMicroseconds / Duration.microsecondsPerSecond;
    notifyListeners();
  }
}
