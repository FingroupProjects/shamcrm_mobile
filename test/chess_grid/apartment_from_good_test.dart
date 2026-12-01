import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:flutter_test/flutter_test.dart';

Apartment _parse(Map<String, dynamic> extra) => Apartment.fromGood(
      {
        'id': 10,
        'name': 'Квартира № 45',
        'floor': 3,
        'entrance': 1,
        'status': 'Свободно',
        ...extra,
      },
      complexId: 1,
      buildingKey: 'b1',
      buildingName: 'Корпус 1',
    );

void main() {
  group('Apartment.fromGood не выдумывает цену и площадь', () {
    test('нет цены и площади → 0, а не 36000 / 45 м²', () {
      final apt = _parse({});
      expect(apt.totalPrice, 0);
      expect(apt.pricePerSqm, 0);
      expect(apt.totalArea, 0);
      expect(apt.livingArea, 0);
      expect(apt.kitchenArea, 0);
    });

    test('цена 0 остаётся 0', () {
      final apt = _parse({'price': 0, 'total_area': 50});
      expect(apt.totalPrice, 0);
      expect(apt.totalArea, 50);
    });

    test('реальные значения сервера сохраняются', () {
      final apt = _parse({'price': 82200, 'total_area': 68.5, 'price_per_m2': 1200});
      expect(apt.totalPrice, 82200);
      expect(apt.totalArea, 68.5);
      expect(apt.pricePerSqm, 1200);
    });

    test('цена считается из цены за м² и площади, если общей нет', () {
      final apt = _parse({'total_area': 50, 'price_per_m2': 1000});
      expect(apt.totalPrice, 50000);
    });

    test('цена за м² считается из цены и площади, если её нет', () {
      final apt = _parse({'total_area': 50, 'price': 60000});
      expect(apt.pricePerSqm, 1200);
    });
  });

  test('id фото совпадают с путями в plans', () {
    final json = {
      'id': 10,
      'name': 'Квартира № 1',
      'files': [
        {'id': 7, 'path': '/storage/goods/a.jpg'},
        {'id': 8, 'file_path': '/storage/goods/b.jpg'},
        {'path': '/storage/goods/no-id.jpg'},
      ],
    };
    final apt = Apartment.fromGood(json, complexId: 1, buildingKey: 'b', buildingName: 'B');
    final ids = Apartment.fileIdsFromGood(json);
    expect(ids, {'/storage/goods/a.jpg': 7, '/storage/goods/b.jpg': 8});
    for (final path in ids.keys) {
      expect(apt.plans, contains(path));
    }
    expect(Apartment.fileIdsFromGood({'good': json}), ids);
  });

  test('подписи «—» для неуказанных значений', () {
    expect(Apartment.areaLabel(0), '—');
    expect(Apartment.areaLabel(45.5), '45.5 м²');
    expect(Apartment.priceLabel(0), '—');
    expect(Apartment.priceLabel(82200), '82200');
  });
}
