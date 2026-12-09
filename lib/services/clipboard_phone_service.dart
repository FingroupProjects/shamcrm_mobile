import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Номер из буфера обмена → подсказка «Создать лида».
///
/// Каждую копию предлагаем один раз. Копии, сделанные внутри CRM,
/// помечаются просмотренными при уходе в фон ([markSeen]).
abstract final class ClipboardPhone {
  static const MethodChannel _channel = MethodChannel('com.shamcrm/clipboard');
  static const String _seenKey = 'clipboard_phone_seen_id';

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// Номер, если в буфере новая копия с телефоном. На iOS сам номер
  /// без запроса «Разрешить вставку?» не прочитать — тогда вернётся `''`,
  /// а прочитает его [read] по нажатию.
  static Future<String?> check() async {
    if (!isSupported) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final known = prefs.getString(_seenKey);
      final probe = await _channel.invokeMapMethod<String, Object?>(
        'probe',
        {'knownId': known},
      );
      final id = probe?['id'] as String? ?? '';
      if (id.isEmpty || id == known) return null;
      await prefs.setString(_seenKey, id);

      final text = probe!['text'] as String?;
      if (text != null) return extract(text, strict: true);
      return probe['hasPhone'] == true ? '' : null;
    } catch (e) {
      debugPrint('ClipboardPhone: probe failed: $e');
      return null;
    }
  }

  static Future<void> markSeen() async {
    if (!isSupported) return;
    try {
      final id = await _channel.invokeMethod<String>('changeId');
      if (id == null || id.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_seenKey, id);
    } catch (e) {
      debugPrint('ClipboardPhone: changeId failed: $e');
    }
  }

  static Future<String?> read() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    return text == null ? null : extract(text);
  }

  static final RegExp _phoneOnly = RegExp(r'^\+?[\d\s()\-]+$');
  static final RegExp _phoneInText = RegExp(r'\+?\d[\d\s()\-]{5,}\d');

  /// [strict] — текст прочитан без участия пользователя (Android), поэтому
  /// он должен быть только номером: суммы и даты подсказку не вызывают.
  static String? extract(String text, {bool strict = false}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > 300) return null;
    if (strict) {
      if (!_phoneOnly.hasMatch(trimmed)) return null;
      return _normalize(trimmed, minDigits: 9);
    }
    for (final match in _phoneInText.allMatches(trimmed)) {
      final phone = _normalize(match.group(0)!, minDigits: 7);
      if (phone != null) return phone;
    }
    return null;
  }

  static String? _normalize(String raw, {required int minDigits}) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < minDigits || digits.length > 15) return null;
    return raw.trimLeft().startsWith('+') ? '+$digits' : digits;
  }
}
