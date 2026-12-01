import 'dart:math' as math;

import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';

/// Индекс квартир «корпус → подъезд → этаж» для 3D-сцены.
///
/// Строится один раз на список квартир (кэш по идентичности списка) и
/// переиспользуется во всех кадрах, вместо O(N)-фильтрации всех квартир
/// внутри paint() на каждый корпус, этаж и окно.
class ApartmentIndex3D {
  ApartmentIndex3D._(this._all);

  static final Expando<ApartmentIndex3D> _cache = Expando<ApartmentIndex3D>();

  static ApartmentIndex3D of(List<Apartment> apartments) =>
      _cache[apartments] ??= ApartmentIndex3D._(apartments);

  final List<Apartment> _all;
  final Map<String, _BuildingIndex> _buildings = {};

  static String _keyOf(Building b) => '${b.key}|${b.id}';

  _BuildingIndex _of(Building b) => _buildings.putIfAbsent(_keyOf(b), () {
        final list = _all
            .where((a) =>
                a.buildingKey == b.key || (b.id != null && a.buildingId == b.id))
            .toList()
          ..sort(_byPosition);
        return _BuildingIndex(list);
      });

  static int _byPosition(Apartment a, Apartment b) {
    final byPosition = a.position.compareTo(b.position);
    if (byPosition != 0) return byPosition;
    return a.number.compareTo(b.number);
  }

  /// Все квартиры корпуса (по ключу или id), отсортированы по позиции.
  List<Apartment> forBuilding(Building b) => _of(b).all;

  /// Квартиры подъезда.
  List<Apartment> forEntrance(Building b, int entrance) =>
      _of(b).byEntrance[entrance] ?? const [];

  /// Квартиры этажа; при [entrance] — только этого подъезда.
  List<Apartment> onFloor(Building b, int floor, {int? entrance}) {
    final idx = _of(b);
    if (entrance == null) return idx.byFloor[floor] ?? const [];
    return idx.byEntranceFloor['$entrance:$floor'] ?? const [];
  }

  /// То же, что [Building.getEffectiveFloorCount], но без прохода по всем квартирам.
  int effectiveFloorCount(Building b) {
    final idx = _of(b);
    if (idx.all.isNotEmpty) return math.max(b.floorCount, idx.maxFloor);
    return b.floorCount > 0 ? b.floorCount : 1;
  }

  /// То же, что [Building.getEffectiveEntranceCount].
  int effectiveEntranceCount(Building b) {
    final idx = _of(b);
    if (idx.all.isNotEmpty) return math.max(b.entranceCount, idx.maxEntrance);
    return b.entranceCount > 0 ? b.entranceCount : 1;
  }
}

class _BuildingIndex {
  _BuildingIndex(this.all) {
    for (final a in all) {
      (byFloor[a.floor] ??= []).add(a);
      (byEntrance[a.entrance] ??= []).add(a);
      (byEntranceFloor['${a.entrance}:${a.floor}'] ??= []).add(a);
      if (a.floor > maxFloor) maxFloor = a.floor;
      if (a.entrance > maxEntrance) maxEntrance = a.entrance;
    }
  }

  final List<Apartment> all;
  final Map<int, List<Apartment>> byFloor = {};
  final Map<int, List<Apartment>> byEntrance = {};
  final Map<String, List<Apartment>> byEntranceFloor = {};
  int maxFloor = -1 << 31;
  int maxEntrance = -1 << 31;
}
