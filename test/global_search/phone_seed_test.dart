import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:crm_task_manager/utils/phone_seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tj = countries.firstWhere((c) => c.name == 'TJ');

  test('международный номер делится по коду страны', () {
    final seed = PhoneSeed.split('+998 90 123-45-67', tj)!;
    expect(seed.$1.dialCode, '+998');
    expect(seed.$2, '901234567');
  });

  test('00 вместо плюса', () {
    final seed = PhoneSeed.split('00992 927 00 11 22', tj)!;
    expect(seed.$1.dialCode, '+992');
    expect(seed.$2, '927001122');
  });

  test('без префикса номер местный, а не +92', () {
    final seed = PhoneSeed.split('927001122', tj)!;
    expect(seed.$1, tj);
    expect(seed.$2, '927001122');
  });

  test('пустой ввод', () {
    expect(PhoneSeed.split('  ', tj), isNull);
  });
}
