import 'dart:convert';
import 'dart:io';

import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Каждый ключ перевода, который шахматка использует в коде, должен быть
/// во всех трёх языках — иначе на en/uz вылезет русский текст.
void main() {
  test('все ключи шахматки есть в ru, en и uz', () {
    final pattern = RegExp(r"""(?:tr|trArgs|ChessException)\(\s*(?:context,\s*)?'([a-z0-9_]+)'""");
    final files = [
      ...Directory('lib/screens/chess_grid')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
      // 3D-режим шахматки и его док.
      ...Directory('lib/screens/chess_grid_v2/model3d')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
      File('lib/screens/chess_grid_v2/widgets/apartment_quick_dock_v2.dart'),
      File('lib/api/service/chess_grid/api_chess_grid.dart'),
    ];
    final keys = <String>{};
    for (final file in files) {
      keys.addAll(pattern.allMatches(file.readAsStringSync()).map((m) => m.group(1)!));
    }
    expect(keys, isNotEmpty);

    for (final lang in ['ru', 'en', 'uz']) {
      final data = jsonDecode(File('assets/langs/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final missing = keys.where((k) => !data.containsKey(k)).toList()..sort();
      expect(missing, isEmpty, reason: 'Нет перевода в $lang.json: ${missing.join(', ')}');
    }
  });

  test('ChessException подставляет параметры в текст', () {
    const e = ChessException('chess_grid_x', 'Удалить {what}: {error}', {'what': 'фото', 'error': '404'});
    expect(e.toString(), 'Удалить фото: 404');
  });
}
