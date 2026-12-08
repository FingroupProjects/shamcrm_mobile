import 'dart:math' as math;

/// Текстовые утилиты глобального поиска: работают локально и без сети.
abstract final class SearchText {
  static final RegExp _junk = RegExp(r"[^\p{L}\p{N}' ]+", unicode: true);
  static final RegExp _spaces = RegExp(r'\s+');
  static final RegExp _latinLetter = RegExp(r'[a-z]');
  static final RegExp _cyrillicLetter = RegExp(r'[а-я]');
  static final RegExp _nonDigit = RegExp(r'\D');

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('ё', 'е')
        .replaceAll(RegExp('[ʻʼ‘’`]'), "'")
        .replaceAll(_junk, ' ')
        .replaceAll(_spaces, ' ')
        .trim();
  }

  static List<String> tokens(String normalized) => normalized
      .split(' ')
      .where((token) => token.isNotEmpty)
      .toList(growable: false);

  static bool hasLatin(String s) => _latinLetter.hasMatch(s);
  static bool hasCyrillic(String s) => _cyrillicLetter.hasMatch(s);

  /// Цифры телефона, если запрос похож на номер (минимум 5 цифр).
  static String? phoneDigits(String input) {
    final digits = input.replaceAll(_nonDigit, '');
    if (digits.length < 5) return null;
    final letters = input.replaceAll(RegExp(r'[\d\s+()\-]'), '');
    return letters.isEmpty ? digits : null;
  }

  static const _enKeys = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`";
  static const _ruKeys = 'йцукенгшщзхъфывапролджэячсмитьбюё';

  /// Текст, набранный не в той раскладке: «cjplfnm» → «создать».
  /// Принимает сырой ввод: «,» и «;» в английской раскладке — это «б» и «ж».
  static String? swapKeyboardLayout(String raw) {
    final lower = raw.toLowerCase();
    final latin = hasLatin(lower);
    final cyrillic = hasCyrillic(lower);
    if (latin == cyrillic) return null;
    final from = latin ? _enKeys : _ruKeys;
    final to = latin ? _ruKeys : _enKeys;
    final buffer = StringBuffer();
    for (final char in lower.split('')) {
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    final swapped = normalize(buffer.toString());
    return swapped == normalize(lower) ? null : swapped;
  }

  static const _latToCyr = <String, String>{
    'shch': 'щ', 'sh': 'ш', 'ch': 'ч', 'zh': 'ж', 'ya': 'я', 'yu': 'ю',
    'yo': 'ё', 'kh': 'х', 'ts': 'ц', "o'": 'ў', "g'": 'ғ',
    'a': 'а', 'b': 'б', 'v': 'в', 'g': 'г', 'd': 'д', 'e': 'е', 'z': 'з',
    'i': 'и', 'j': 'ж', 'k': 'к', 'l': 'л', 'm': 'м', 'n': 'н', 'o': 'о',
    'p': 'п', 'r': 'р', 's': 'с', 't': 'т', 'u': 'у', 'f': 'ф', 'h': 'х',
    'c': 'к', 'q': 'қ', 'x': 'х', 'y': 'й', 'w': 'в',
  };

  static const _cyrToLat = <String, String>{
    'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo',
    'ж': 'j', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
    'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
    'ф': 'f', 'х': 'x', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'sh',
    'ъ': '', 'ы': 'i', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya',
    'ў': "o'", 'ғ': "g'", 'қ': 'q', 'ҳ': 'h',
  };

  /// «Abdu» → «абду» и наоборот, чтобы имя нашлось в любом алфавите.
  static String? transliterate(String normalized) {
    if (hasLatin(normalized) == hasCyrillic(normalized)) return null;
    final result = hasLatin(normalized)
        ? _latinToCyrillic(normalized)
        : normalized.split('').map((c) => _cyrToLat[c] ?? c).join();
    return result == normalized ? null : result;
  }

  static String _latinToCyrillic(String input) {
    final buffer = StringBuffer();
    var i = 0;
    outer:
    while (i < input.length) {
      for (final length in const [4, 2, 1]) {
        if (i + length > input.length) continue;
        final chunk = input.substring(i, i + length);
        final mapped = _latToCyr[chunk];
        if (mapped != null) {
          buffer.write(mapped);
          i += length;
          continue outer;
        }
      }
      buffer.write(input[i]);
      i++;
    }
    return buffer.toString();
  }

  /// Совпадает ли введённое слово с ключевой основой с учётом
  /// недописанного слова, окончаний и опечаток.
  static bool wordMatches(String token, String stem) {
    if (token.length < 2) return false;
    if (token == stem) return true;
    // Пользователь ещё печатает: «созд» → «созда».
    if (token.length >= 3 && stem.startsWith(token)) return true;
    // Окончания и падежи: «клиента» → «клиент».
    if (stem.length >= 3 && token.startsWith(stem)) return true;
    final allowed = stem.length >= 7
        ? 2
        : stem.length >= 4
            ? 1
            : 0;
    if (allowed == 0) return false;
    final probe = token.length > stem.length + allowed
        ? token.substring(0, stem.length + allowed)
        : token;
    return _distance(probe, stem, allowed) <= allowed;
  }

  /// Расстояние Дамерау–Левенштейна с ранним выходом после [max].
  static int _distance(String a, String b, int max) {
    if ((a.length - b.length).abs() > max) return max + 1;
    final rows = a.length + 1;
    final cols = b.length + 1;
    final d = List.generate(rows, (_) => List<int>.filled(cols, 0));
    for (var i = 0; i < rows; i++) {
      d[i][0] = i;
    }
    for (var j = 0; j < cols; j++) {
      d[0][j] = j;
    }
    for (var i = 1; i < rows; i++) {
      var rowMin = max + 1;
      for (var j = 1; j < cols; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var value = math.min(
          math.min(d[i - 1][j] + 1, d[i][j - 1] + 1),
          d[i - 1][j - 1] + cost,
        );
        if (i > 1 &&
            j > 1 &&
            a[i - 1] == b[j - 2] &&
            a[i - 2] == b[j - 1]) {
          value = math.min(value, d[i - 2][j - 2] + 1);
        }
        d[i][j] = value;
        rowMin = math.min(rowMin, value);
      }
      if (rowMin > max) return max + 1;
    }
    return d[a.length][b.length];
  }
}
