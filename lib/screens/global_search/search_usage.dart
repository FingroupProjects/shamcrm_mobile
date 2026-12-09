import 'package:shared_preferences/shared_preferences.dart';

/// Сколько раз человек выбирал команду из поиска. Частые команды
/// получают небольшую прибавку к очкам, но не появляются без совпадения.
class SearchUsage {
  SearchUsage._(this._prefs);

  static const _prefix = 'global_search_usage_';

  /// Прибавка не больше этой: частота подсказывает порядок, но не
  /// перебивает явное совпадение по словам.
  static const int maxBoost = 5;

  final SharedPreferences _prefs;

  static Future<SearchUsage> load() async =>
      SearchUsage._(await SharedPreferences.getInstance());

  int boostFor(String actionId) {
    final count = _prefs.getInt('$_prefix$actionId') ?? 0;
    return count > maxBoost ? maxBoost : count;
  }

  Future<void> record(String actionId) async {
    final key = '$_prefix$actionId';
    await _prefs.setInt(key, (_prefs.getInt(key) ?? 0) + 1);
  }
}
