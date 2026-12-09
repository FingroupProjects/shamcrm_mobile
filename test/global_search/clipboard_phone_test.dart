import 'package:crm_task_manager/screens/global_search/global_search_service.dart';
import 'package:crm_task_manager/services/clipboard_phone_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Android: буфер прочитан без участия пользователя', () {
    String? strict(String text) => ClipboardPhone.extract(text, strict: true);

    test('номера из WhatsApp и Telegram', () {
      expect(strict('+992 92 712 34 56'), '+992927123456');
      expect(strict('+7 (999) 123-45-67'), '+79991234567');
      expect(strict(' 927123456 '), '927123456');
    });

    test('суммы, даты, коды и текст не похожи на номер', () {
      expect(strict('1 250 000'), isNull);
      expect(strict('08.12.2026'), isNull);
      expect(strict('4821'), isNull);
      expect(strict('Позвони мне 927123456'), isNull);
      expect(strict('https://wa.me/992927123456'), isNull);
    });
  });

  group('iOS: номер ищется в тексте после нажатия', () {
    test('номер внутри сообщения', () {
      expect(
        ClipboardPhone.extract('Позвони мне: +992 92 712 34 56, жду'),
        '+992927123456',
      );
      expect(ClipboardPhone.extract('тел. 927-12-34-56'), '927123456');
    });

    test('без номера', () {
      expect(ClipboardPhone.extract('Добрый день'), isNull);
      expect(ClipboardPhone.extract('счёт 123'), isNull);
    });
  });

  group('дубли лидов', () {
    test('один номер с кодом страны и без', () {
      expect(
        GlobalSearchService.samePhone('+992 927 12 34 56', '927123456'),
        isTrue,
      );
      expect(
        GlobalSearchService.samePhone('+992927123456', '00992927123456'),
        isTrue,
      );
    });

    test('частичное совпадение — другой клиент', () {
      expect(
        GlobalSearchService.samePhone('+992927123456', '+992927123457'),
        isFalse,
      );
      expect(GlobalSearchService.samePhone('+992927123456', '123456'), isFalse);
      expect(GlobalSearchService.samePhone(null, '927123456'), isFalse);
    });
  });
}
