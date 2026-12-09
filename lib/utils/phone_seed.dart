import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Делит введённый номер на страну и местную часть — так, как их ждёт
/// форма лида (`LeadAddScreen.initialCountry` и `initialPhone`).
abstract final class PhoneSeed {
  static Future<(Country, String)?> prepare(String rawNumber) async {
    return split(rawNumber, await defaultCountry());
  }

  static (Country, String)? split(String rawNumber, Country fallback) {
    final sanitized = rawNumber.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (sanitized.isEmpty) return null;

    final hasInternationalPrefix =
        sanitized.startsWith('+') || sanitized.startsWith('00');
    final normalizedInternational =
        sanitized.startsWith('00') ? '+${sanitized.substring(2)}' : sanitized;
    final withPlus = normalizedInternational.startsWith('+')
        ? normalizedInternational
        : '+$normalizedInternational';

    Country? matchedCountry;
    for (final country in countries) {
      if (withPlus.startsWith(country.dialCode) &&
          (matchedCountry == null ||
              country.dialCode.length > matchedCountry.dialCode.length)) {
        matchedCountry = country;
      }
    }

    if (hasInternationalPrefix && matchedCountry != null) {
      final localNumber = normalizedInternational
          .substring(matchedCountry.dialCode.length)
          .replaceAll(RegExp(r'[^0-9]'), '');
      return (matchedCountry, localNumber);
    }

    // Без международного префикса номер считаем местным: иначе 927...
    // распознался бы как +92 вместо +992.
    return (fallback, sanitized.replaceAll(RegExp(r'[^0-9]'), ''));
  }

  static Future<Country> defaultCountry() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDialCode = prefs.getString('default_dial_code');
    if (savedDialCode != null && savedDialCode.isNotEmpty) {
      for (final country in countries) {
        if (country.dialCode == savedDialCode) return country;
      }
    }
    return countries.firstWhere(
      (country) => country.name == 'TJ',
      orElse: () => countries.first,
    );
  }
}
