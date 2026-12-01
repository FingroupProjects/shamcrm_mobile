import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/apartment_index_3d.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/floor_plan_3d_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/vector_3d.dart';
import 'package:flutter_test/flutter_test.dart';

Apartment _apt(int id, String bKey, int entrance, int floor, int pos) => Apartment(
      id: id,
      number: '$id',
      status: ApartmentStatus.values[id % 4],
      type: '',
      rooms: 1,
      totalArea: 40,
      livingArea: 20,
      kitchenArea: 10,
      pricePerSqm: 1000,
      totalPrice: 1000,
      currency: 'USD',
      floor: floor,
      entrance: entrance,
      position: pos,
      buildingKey: bKey,
      buildingName: bKey,
    );

Building _b(String key, {int floors = 5, int entrances = 1}) => Building(
      key: key,
      name: key,
      entranceCount: entrances,
      floorCount: floors,
      apartsPerFloor: 4,
      apartmentTypes: const [],
    );

void main() {
  test('индекс 3D совпадает с прямой фильтрацией', () {
    final apts = <Apartment>[];
    var id = 1;
    for (final key in ['a', 'b']) {
      for (var e = 1; e <= 3; e++) {
        for (var f = 1; f <= 120; f++) {
          for (var p = 4; p >= 1; p--) {
            apts.add(_apt(id++, key, e, f, p));
          }
        }
      }
    }
    final idx = ApartmentIndex3D.of(apts);
    expect(identical(idx, ApartmentIndex3D.of(apts)), isTrue);
    final a = _b('a', floors: 10, entrances: 2);
    expect(idx.effectiveFloorCount(a), a.getEffectiveFloorCount(apts));
    expect(idx.effectiveEntranceCount(a), a.getEffectiveEntranceCount(apts));
    expect(idx.forBuilding(a).length, 3 * 120 * 4);
    final floor = idx.onFloor(a, 77, entrance: 2);
    expect(floor.map((x) => x.position).toList(), [1, 2, 3, 4]);
    expect(floor.every((x) => x.floor == 77 && x.entrance == 2 && x.buildingKey == 'a'), isTrue);
    expect(idx.onFloor(_b('missing'), 1), isEmpty);
    expect(idx.effectiveFloorCount(_b('missing', floors: 0)), 1);
  });

  test('кэш базиса камеры даёт ту же проекцию, что формула', () {
    const cam = Camera3D(yaw: 1.1, pitch: 0.7, zoom: 1.3, target: Vector3D(5, 6, 7));
    const p = Vector3D(30, -12, 44);
    final r = p - cam.target;
    final camX = r.dot(cam.rightDir);
    final camY = r.dot(cam.upDir);
    final camZ = -r.dot(cam.cameraDir);
    final got = cam.transformToCamera(p);
    expect(got.x, closeTo(camX, 1e-9));
    expect(got.y, closeTo(camY, 1e-9));
    expect(got.z, closeTo(camZ, 1e-9));
    expect(cam.depthOf(p), closeTo(camZ, 1e-9));
  });

  test('план этажа: ячейки не меньше минимума при любом числе квартир', () {
    for (final n in [1, 2, 5, 8, 9, 36, 37, 50, 121, 400]) {
      final l = FloorPlanLayout.forCount(n);
      expect(l.cols * l.rows, greaterThanOrEqualTo(n), reason: 'n=$n');
      expect(l.aptW, greaterThanOrEqualTo(FloorPlanLayout.minCell), reason: 'n=$n');
      expect(l.aptD, greaterThanOrEqualTo(FloorPlanLayout.minCell), reason: 'n=$n');
      // Сетка помещается на плиту.
      expect(l.cols * l.aptW + FloorPlanLayout.gap * (l.cols - 1), lessThanOrEqualTo(l.slabWidth));
      expect(l.rows * l.aptD + FloorPlanLayout.gap * (l.rows - 1), lessThanOrEqualTo(l.slabDepth));
      expect(l.fitScale, inInclusiveRange(0.0001, 1.0));
    }
    // Небольшие этажи выглядят как раньше.
    expect(FloorPlanLayout.forCount(4).slabWidth, FloorPlanLayout.baseSlabWidth);
    expect(FloorPlanLayout.forCount(4).fitScale, 1.0);
  });
}
