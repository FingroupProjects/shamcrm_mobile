import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart' as deal;
import 'package:crm_task_manager/screens/chess_grid/chess_grid_access.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/complex_photo_store.dart';

class ChessGridController extends ChangeNotifier {
  static ChessGridController? _instance;
  static ChessGridController get instance => _instance ??= ChessGridController._();

  ChessGridController._() {
    _initData();
    _startExpirationTimer();
    loadAccess();
    loadDataFromApi();
  }

  ChessGridAccess access = ChessGridAccess.none;
  bool accessReady = false;

  /// Контроллер — синглтон, поэтому права перечитываются при каждом
  /// открытии шахматки: после смены пользователя/организации или изменения
  /// роли на сервере старые права не должны оставаться.
  Future<void> loadAccess() async {
    try {
      access = await ChessGridAccess.load(_apiService);
    } catch (e) {
      debugPrint('ChessGridController: loadAccess error: $e');
      access = ChessGridAccess.none;
    }
    accessReady = true;
    notifyListeners();
    if (access.canManageBookingSettings) {
      await loadRolesFromApi();
    }
  }

  final ApiService _apiService = ApiService();
  final Map<int, deal.Order> _ordersByGoodId = {};
  deal.Order? getOrderByGoodId(int goodId) => _ordersByGoodId[goodId];

  List<ResidentialComplex> complexes = [];
  List<Apartment> apartments = [];
  List<ParkingSpot> parkingSpots = [];
  List<Order> orders = [];
  List<RoleBookingSetting> roleSettings = [];
  late CompanyRequisites requisites;
  int monthlyBookingLimit = 3;
  List<CustomField> customFields = [];

  bool isLoading = false;
  bool isLoadingComplex = false;
  bool isLoadingApartments = false;
  String? errorMessage;

  int _selectedComplexId = 0;
  String _selectedBuildingKey = '';
  ChessGridFilter _filter = const ChessGridFilter();
  Apartment? _selectedApartment;

  Timer? _expireTimer;
  int _orderIdCounter = 1000;

  int get selectedComplexId => _selectedComplexId;
  String get selectedBuildingKey => _selectedBuildingKey;
  ChessGridFilter get filter => _filter;
  Apartment? get selectedApartment => _selectedApartment;

  ResidentialComplex get complex {
    return findComplexById(_selectedComplexId) ??
        (complexes.isNotEmpty
            ? complexes.first
            : const ResidentialComplex(
                id: 0,
                name: 'Жилой комплекс',
                address: '',
                buildingCount: 0,
                buildings: [],
                salesOffice: SalesOfficeInfo(
                  address: '',
                  email: '',
                  phone: '',
                  workingHours: '',
                ),
              ));
  }

  Building? get currentBuilding {
    final c = complex;
    try {
      return c.buildings.firstWhere((b) => b.key == _selectedBuildingKey);
    } catch (_) {
      return c.buildings.isNotEmpty ? c.buildings.first : null;
    }
  }

  /// Loads residential complexes from backend API (GET /api/residential-complexes)
  Future<void> loadDataFromApi({bool showLoading = true}) async {
    if (showLoading) {
      isLoading = true;
      errorMessage = null;
      notifyListeners();
    }

    try {
      final fetchedComplexes = await _apiService.getResidentialComplexes();

      // Enrich complexes with locally cached photos if backend response doesn't provide them
      for (int i = 0; i < fetchedComplexes.length; i++) {
        final c = fetchedComplexes[i];
        if (c.photos.isEmpty) {
          final cached = await ComplexPhotoStore.getPhotos(c.id);
          if (cached.isNotEmpty) {
            fetchedComplexes[i] = c.copyWith(photos: cached);
          }
        } else {
          await ComplexPhotoStore.savePhotos(c.id, c.photos);
        }
      }

      complexes = fetchedComplexes;

      if (complexes.isNotEmpty) {
        if (_selectedComplexId == 0 || !complexes.any((c) => c.id == _selectedComplexId)) {
          _selectedComplexId = complexes.first.id;
        }
        final c = complex;
        if (c.buildings.isNotEmpty) {
          if (_selectedBuildingKey.isEmpty || !c.buildings.any((b) => b.key == _selectedBuildingKey)) {
            _selectedBuildingKey = c.buildings.first.key;
          }
        } else {
          _selectedBuildingKey = '';
        }
      } else {
        _selectedComplexId = 0;
        _selectedBuildingKey = '';
        apartments = [];
        orders = [];
        parkingSpots = [];
      }
      errorMessage = null;
    } catch (e) {
      errorMessage = e.toString();
      debugPrint('ChessGridController.loadDataFromApi error: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void selectComplex(int id) {
    if (_selectedComplexId == id) return;
    _selectedComplexId = id;
    final c = findComplexById(id);
    if (c != null && c.buildings.isNotEmpty) {
      _selectedBuildingKey = c.buildings.first.key;
    } else {
      _selectedBuildingKey = 'A';
    }
    _filter = ChessGridFilter(buildingKey: _selectedBuildingKey);
    _selectedApartment = null;
    notifyListeners();
  }

  /// Loads full complex details & buildings from backend API
  Future<void> loadComplexDetails(int id, {bool showLoading = true}) async {
    _selectedComplexId = id;
    if (showLoading) {
      isLoadingComplex = true;
      notifyListeners();
    }

    try {
      // 1. Fetch buildings for this complex from API (GET /api/buildings?residential_complex_id={id})
      List<Building> fetchedBuildings = [];
      try {
        fetchedBuildings = await _apiService.getBuildings(residentialComplexId: id);
      } catch (e) {
        debugPrint('ChessGridController.loadComplexDetails getBuildings error: $e');
      }

      // 2. Fetch complex by ID from API (GET /api/residential-complexes/{id})
      ResidentialComplex? fetchedComplex;
      try {
        fetchedComplex = await _apiService.getResidentialComplexById(id);
      } catch (e) {
        debugPrint('ChessGridController.loadComplexDetails getResidentialComplexById error: $e');
      }

      final combinedBuildings = fetchedBuildings.isNotEmpty
          ? fetchedBuildings
          : (fetchedComplex != null && fetchedComplex.buildings.isNotEmpty
              ? fetchedComplex.buildings
              : <Building>[]);

      final current = findComplexById(id) ?? fetchedComplex;
      if (current != null) {
        final updated = current.copyWith(
          buildings: combinedBuildings,
          buildingCount: combinedBuildings.isNotEmpty ? combinedBuildings.length : current.buildingCount,
        );

        final idx = complexes.indexWhere((c) => c.id == id);
        if (idx != -1) {
          complexes[idx] = updated;
        } else {
          complexes.add(updated);
        }

        if (combinedBuildings.isNotEmpty) {
          if (_selectedBuildingKey.isEmpty || !combinedBuildings.any((b) => b.key == _selectedBuildingKey)) {
            _selectedBuildingKey = combinedBuildings.first.key;
          }
        } else {
          _selectedBuildingKey = '';
        }
        _filter = ChessGridFilter(buildingKey: _selectedBuildingKey);

        // Fetch apartments and parking goods for all buildings of the complex.
        apartments.removeWhere((a) => a.complexId == id);
        parkingSpots.removeWhere((p) => p.complexId == id);
        for (final b in combinedBuildings) {
          if (b.id != null) {
            try {
              final goods = await _apiService.getBuildingGoods(
                buildingId: b.id!,
                residentialComplexId: id,
                buildingKey: b.key,
                buildingName: b.name,
              );
              apartments.addAll(goods.apartments);
              parkingSpots.addAll(goods.parking);
            } catch (e) {
              debugPrint('ChessGridController.loadComplexDetails error loading b#${b.id}: $e');
            }
          }
        }
      }
    } catch (e) {
      debugPrint('ChessGridController.loadComplexDetails error: $e');
    } finally {
      isLoadingComplex = false;
      notifyListeners();
    }
  }

  /// Loads real apartments (goods) for a specific building from GET /good?building_id={id}
  Future<void> loadApartmentsForBuilding({int? buildingId, String? buildingKey}) async {
    final bKey = buildingKey ?? _selectedBuildingKey;
    Building? b;
    if (complex.buildings.isNotEmpty) {
      b = complex.buildings.firstWhereOrNull((item) =>
          item.key == bKey || (buildingId != null && item.id == buildingId));
    }

    final targetBuildingId = buildingId ?? b?.id;
    if (targetBuildingId == null) {
      if (kDebugMode) {
        debugPrint('ChessGridController.loadApartmentsForBuilding: no buildingId available for $bKey');
      }
      return;
    }

    isLoadingApartments = true;
    notifyListeners();

    try {
      final goods = await _apiService.getBuildingGoods(
        buildingId: targetBuildingId,
        residentialComplexId: _selectedComplexId,
        buildingKey: b?.key ?? bKey,
        buildingName: b?.name ?? 'Корпус',
      );

      // Replace existing apartments and parking for this building with server data.
      apartments.removeWhere((a) =>
          a.buildingKey == (b?.key ?? bKey) ||
          a.buildingId == targetBuildingId);
      apartments.addAll(goods.apartments);
      parkingSpots.removeWhere((p) =>
          p.buildingKey == (b?.key ?? bKey) ||
          p.buildingId == targetBuildingId);
      parkingSpots.addAll(goods.parking);
      errorMessage = null;

      if (kDebugMode) {
        debugPrint('ChessGridController.loadApartmentsForBuilding: loaded ${goods.apartments.length} apartments and ${goods.parking.length} parking spots for building #$targetBuildingId');
      }
    } catch (e) {
      debugPrint('ChessGridController.loadApartmentsForBuilding error: $e');
    } finally {
      isLoadingApartments = false;
      notifyListeners();
    }
  }

  void selectBuilding(String key) {
    _selectedBuildingKey = key;
    _filter = _filter.copyWith(buildingKey: key);
    notifyListeners();

    final b = complex.buildings.firstWhereOrNull((item) => item.key == key);
    if (b != null && b.id != null) {
      loadApartmentsForBuilding(buildingId: b.id, buildingKey: b.key);
    }
  }

  void selectApartment(Apartment? apt) {
    _selectedApartment = apt;
    notifyListeners();
  }

  void setFilter(ChessGridFilter f) {
    final oldKey = _selectedBuildingKey;
    _filter = f;
    _selectedBuildingKey = f.buildingKey;
    notifyListeners();

    if (f.buildingKey.isNotEmpty && f.buildingKey != oldKey) {
      final b = complex.buildings.firstWhereOrNull((item) => item.key == f.buildingKey);
      if (b != null && b.id != null) {
        loadApartmentsForBuilding(buildingId: b.id, buildingKey: b.key);
      }
    }
  }

  void toggleStatusFilter(ApartmentStatus status) {
    final set = Set<ApartmentStatus>.from(_filter.statuses);
    if (set.contains(status)) {
      set.remove(status);
    } else {
      set.add(status);
    }
    _filter = _filter.copyWith(statuses: set);
    notifyListeners();
  }

  void setEntranceFilter(int entrance) {
    _filter = _filter.copyWith(entrance: entrance);
    notifyListeners();
  }

  void resetFilter() {
    _filter = ChessGridFilter(buildingKey: _selectedBuildingKey);
    notifyListeners();
  }

  Apartment? findApartmentById(int? id) {
    if (id == null) return null;
    try {
      return apartments.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }

  ParkingSpot? findParkingById(int? id) {
    if (id == null) return null;
    try {
      return parkingSpots.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  List<Apartment> get filteredApartments {
    return apartments.where((a) {
      if (a.complexId != _selectedComplexId) return false;
      if (a.buildingKey != _selectedBuildingKey) return false;
      if (_filter.entrance != 0 && a.entrance != _filter.entrance) return false;
      if (_filter.rooms.isNotEmpty && !_filter.rooms.contains(a.rooms)) return false;
      if (_filter.minPrice != null && a.totalPrice < _filter.minPrice!) return false;
      if (_filter.maxPrice != null && a.totalPrice > _filter.maxPrice!) return false;
      if (_filter.minArea != null && a.totalArea < _filter.minArea!) return false;
      if (_filter.maxArea != null && a.totalArea > _filter.maxArea!) return false;
      if (_filter.statuses.isNotEmpty && !_filter.statuses.contains(a.status)) return false;
      return true;
    }).toList();
  }

  Future<bool> updateComplex(ResidentialComplex updated) async {
    final idx = complexes.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      complexes[idx] = updated;
      notifyListeners();
    }
    try {
      await _apiService.updateResidentialComplex(updated.id, updated.toUpdateJson());
      return true;
    } catch (e) {
      debugPrint('ChessGridController.updateComplex API error: $e');
      rethrow;
    }
  }

  Future<bool> addBuilding(Building b) async {
    final c = complex;
    final complexId = b.residentialComplexId ?? c.id;
    final selectedTypes = b.apartmentTypes.where((item) => !Apartment.isStudioLabel(item)).toList();
    final types = selectedTypes.isNotEmpty ? selectedTypes : ['Евроремонт'];
    final payload = {
      'name': b.name,
      'residential_complex_id': complexId,
      'number_of_entrances': b.entranceCount,
      'number_of_floors': b.floorCount,
      'number_of_apartments_per_floor': b.apartsPerFloor,
      'type_of_floors': types,
      'apartment_types': types,
    };

    try {
      final created = await _apiService.createBuilding(payload);
      final updatedBuildings = List<Building>.from(c.buildings)..add(created);
      final updatedComplex = c.copyWith(
        buildings: updatedBuildings,
        buildingCount: updatedBuildings.length,
      );
      final cIdx = complexes.indexWhere((item) => item.id == c.id);
      if (cIdx != -1) {
        complexes[cIdx] = updatedComplex;
      }
      _selectedBuildingKey = created.key;
      if (created.id != null) {
        await loadApartmentsForBuilding(buildingId: created.id, buildingKey: created.key);
      } else {
        apartments = [];
      }
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ChessGridController.addBuilding API error: $e');
      rethrow;
    }
  }

  Future<void> updateBuilding(Building b) async {
    final id = b.id;
    if (id == null) {
      throw Exception('Не удалось обновить корпус: нет идентификатора');
    }
    final updated = await _apiService.updateBuildingRecord(id, b.toJson());
    _replaceBuilding(
      previous: b,
      updated: updated.copyWith(
        key: b.key,
        residentialComplexId: updated.residentialComplexId ?? b.residentialComplexId,
        imageUrl: updated.imageUrl ?? b.imageUrl,
        buildingShape: updated.buildingShape ?? b.buildingShape,
      ),
    );
  }

  Future<void> deleteBuilding(Building b) async {
    final id = b.id;
    if (id == null) {
      throw Exception('Не удалось удалить корпус: нет идентификатора');
    }
    await _apiService.deleteBuildingRecord(id);
    final complexId = b.residentialComplexId ?? _selectedComplexId;
    final cIdx = complexes.indexWhere((item) => item.id == complexId);
    if (cIdx != -1) {
      final current = complexes[cIdx];
      final updatedBuildings = current.buildings
          .where((item) => item.id != id && item.key != b.key)
          .toList();
      complexes[cIdx] = current.copyWith(
        buildings: updatedBuildings,
        buildingCount: updatedBuildings.length,
      );
      if (_selectedComplexId == complexId && _selectedBuildingKey == b.key) {
        _selectedBuildingKey = updatedBuildings.isNotEmpty ? updatedBuildings.first.key : '';
      }
    }
    apartments.removeWhere((item) => item.buildingId == id || item.buildingKey == b.key);
    parkingSpots.removeWhere((item) => item.buildingId == id || item.buildingKey == b.key);
    notifyListeners();
  }

  Future<void> deleteComplex(int id) async {
    await _apiService.deleteResidentialComplex(id);
    complexes.removeWhere((item) => item.id == id);
    apartments.removeWhere((item) => item.complexId == id);
    parkingSpots.removeWhere((item) => item.complexId == id);
    if (_selectedComplexId == id) {
      if (complexes.isEmpty) {
        _selectedComplexId = 0;
        _selectedBuildingKey = '';
      } else {
        _selectedComplexId = complexes.first.id;
        _selectedBuildingKey = complexes.first.buildings.isNotEmpty
            ? complexes.first.buildings.first.key
            : '';
      }
    }
    notifyListeners();
  }

  void _replaceBuilding({required Building previous, required Building updated}) {
    final complexId = previous.residentialComplexId ?? updated.residentialComplexId ?? _selectedComplexId;
    final cIdx = complexes.indexWhere((item) => item.id == complexId);
    if (cIdx == -1) {
      notifyListeners();
      return;
    }
    final current = complexes[cIdx];
    final buildings = List<Building>.from(current.buildings);
    final idx = buildings.indexWhere((item) => item.id == previous.id || item.key == previous.key);
    if (idx != -1) {
      buildings[idx] = updated;
    } else {
      buildings.add(updated);
    }
    complexes[cIdx] = current.copyWith(
      buildings: buildings,
      buildingCount: buildings.length,
    );
    notifyListeners();
  }

  /// Loads entrances for a building: GET /buildings/{building_id}/entrances
  Future<List<Entrance>> loadBuildingEntrances(int buildingId) async {
    try {
      return await _apiService.getBuildingEntrances(buildingId);
    } catch (e) {
      debugPrint('ChessGridController.loadBuildingEntrances error: $e');
      return [];
    }
  }

  int _freePosition(Apartment apt) {
    final taken = apartments
        .where((item) {
          final sameBuilding = (apt.buildingId != null && item.buildingId == apt.buildingId) ||
              (apt.buildingKey.isNotEmpty && item.buildingKey == apt.buildingKey);
          return sameBuilding && item.entrance == apt.entrance && item.floor == apt.floor;
        })
        .map((item) => item.position)
        .toSet();
    if (!taken.contains(apt.position)) return apt.position;
    var position = 0;
    while (taken.contains(position)) {
      position++;
    }
    return position;
  }

  String _numberOnFloor(String number, int sourceFloor, int targetFloor) {
    final raw = number.trim();
    final source = sourceFloor.toString();
    if (raw.startsWith(source) && raw.length > source.length) {
      return '$targetFloor${raw.substring(source.length)}';
    }
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final suffix = digits.isEmpty ? '01' : digits.padLeft(2, '0');
    return '$targetFloor$suffix';
  }

  Future<String?> addApartment(Apartment apt, {List<int>? copyToFloors}) async {
    final building = complex.buildings.firstWhereOrNull((item) => item.key == apt.buildingKey);
    final complexId = _selectedComplexId > 0
        ? _selectedComplexId
        : (apt.complexId > 0 ? apt.complexId : complex.id);
    final placed = apt.copyWith(
      complexId: complexId,
      buildingId: apt.buildingId ?? building?.id,
      buildingKey: building?.key ?? apt.buildingKey,
      buildingName: apt.buildingName.trim().isNotEmpty
          ? apt.buildingName
          : (building?.name ?? apt.buildingName),
      position: _freePosition(apt.copyWith(
        complexId: complexId,
        buildingId: apt.buildingId ?? building?.id,
        buildingKey: building?.key ?? apt.buildingKey,
      )),
    );

    final targetBuildingId = placed.buildingId ?? building?.id;
    if (targetBuildingId == null) {
      throw Exception('У корпуса нет идентификатора, квартиру создать нельзя');
    }

    final maxFloor = building?.floorCount ?? placed.floor;
    final floors = <int>{placed.floor};
    for (final floor in copyToFloors ?? const <int>[]) {
      if (floor >= 1 && floor <= maxFloor) floors.add(floor);
    }
    final ordered = floors.toList()..sort();

    Future<void> createOnFloor(int floor) {
      return _apiService.createApartmentGood(
        buildingId: targetBuildingId,
        entranceId: placed.entranceId,
        entrance: placed.entrance,
        residentialComplexId: complexId,
        number: floor == placed.floor ? placed.number : _numberOnFloor(placed.number, placed.floor, floor),
        floor: floor,
        rooms: placed.rooms,
        totalArea: placed.totalArea,
        livingArea: placed.livingArea,
        kitchenArea: placed.kitchenArea,
        totalPrice: placed.totalPrice,
        pricePerSqm: placed.pricePerSqm,
        type: placed.type,
        apartmentType: placed.type,
        status: placed.status,
        position: placed.position,
        buildingKey: placed.buildingKey,
        buildingName: placed.buildingName,
      );
    }

    await createOnFloor(placed.floor);
    final failed = <int>[];
    for (final floor in ordered) {
      if (floor == placed.floor) continue;
      try {
        await createOnFloor(floor);
      } catch (_) {
        failed.add(floor);
      }
    }

    // Сервер сам раскладывает квартиры по ячейкам. Повторяем ту же загрузку,
    // что при входе на экран, иначе локальная копия мелькает и пропадает.
    await loadComplexDetails(complexId);
    if (failed.isEmpty) return null;
    return 'Квартира создана. Не удалось скопировать на этажи: ${failed.join(', ')}';
  }

  void updateApartment(Apartment apt) {
    final idx = apartments.indexWhere((a) => a.id == apt.id);
    if (idx != -1) {
      apartments[idx] = apt;
      notifyListeners();
    }
  }

  Future<Apartment> loadApartmentById(Apartment current) async {
    final goodFuture = _apiService.getGoodById(current.id);
    final orderFuture = _apiService.getOrderByGoodId(current.id);

    final raw = await goodFuture;
    deal.Order? order;
    try {
      order = await orderFuture;
      if (order != null) {
        _ordersByGoodId[current.id] = order;
      }
    } catch (e) {
      debugPrint('loadApartmentById: getOrderByGoodId error: $e');
    }

    final data = raw['good'] is Map
        ? Map<String, dynamic>.from(raw['good'] as Map)
        : raw;
    final fresh = Apartment.fromGood(
      raw,
      complexId: current.complexId,
      buildingKey: current.buildingKey,
      buildingName: current.buildingName,
    );

    bool sent(List<String> keys) {
      if (keys.any((key) => data[key] != null && data[key].toString().trim().isNotEmpty)) {
        return true;
      }
      final attrs = data['attributes'] ?? data['attribute_values'];
      if (attrs is! List) return false;
      for (final item in attrs) {
        if (item is! Map) continue;
        final attribute = item['attribute'];
        final name = (attribute is Map ? attribute['name'] : item['name'])
            ?.toString()
            .toLowerCase();
        if (name == null || name.isEmpty) continue;
        if (keys.any(name.contains)) return true;
      }
      return false;
    }

    final merged = fresh.copyWith(
      complexId: current.complexId > 0 ? current.complexId : fresh.complexId,
      buildingId: fresh.buildingId ?? current.buildingId,
      buildingKey: current.buildingKey.isNotEmpty ? current.buildingKey : fresh.buildingKey,
      buildingName: current.buildingName.isNotEmpty ? current.buildingName : fresh.buildingName,
      floor: sent(['floor', 'этаж', 'number_of_floors']) ? fresh.floor : current.floor,
      entrance: sent(['entrance', 'подъезд', 'секция', 'entrance_id']) ? fresh.entrance : current.entrance,
      entranceId: fresh.entranceId ?? current.entranceId,
      position: sent(['position', 'позиция', 'apartment_position']) ? fresh.position : current.position,
      variantId: fresh.variantId ?? current.variantId,
      orderId: order?.id ?? fresh.orderId ?? current.orderId,
      order: order ?? current.order,
    );

    updateApartment(merged);
    return merged;
  }

  bool deleteApartment(int id) {
    if (!access.canDeleteApartment) return false;
    final before = apartments.length;
    apartments.removeWhere((a) => a.id == id);
    if (apartments.length != before) {
      notifyListeners();
      _apiService.deleteApartmentGood(id).catchError((e) {
        debugPrint('ChessGridController.deleteApartment API error: $e');
        return false;
      });
      return true;
    }
    return false;
  }

  Future<void> addParkingSpot(ParkingSpot spot) async {
    if (!access.canCreateApartment) {
      throw Exception('Недостаточно прав для создания парковки');
    }
    final building = complex.buildings.firstWhereOrNull((item) => item.key == spot.buildingKey);
    final buildingId = building?.id ?? spot.buildingId;
    if (buildingId == null) {
      throw Exception('У корпуса нет building_id, парковку создать нельзя');
    }

    await _apiService.createParkingGood(
      buildingId: buildingId,
      name: spot.number,
      parkingType: spot.type,
      price: spot.price,
      totalArea: spot.area,
      status: spot.status,
      complexId: spot.complexId > 0 ? spot.complexId : complex.id,
      buildingKey: spot.buildingKey,
    );
    final complexId = spot.complexId > 0
        ? spot.complexId
        : (_selectedComplexId > 0 ? _selectedComplexId : complex.id);
    await loadComplexDetails(complexId);
  }

  void updateParkingSpot(ParkingSpot spot) {
    final idx = parkingSpots.indexWhere((p) => p.id == spot.id);
    if (idx != -1) {
      parkingSpots[idx] = spot;
      notifyListeners();
    }
  }

  bool deleteParkingSpot(int id) {
    if (!access.canDeleteApartment) return false;
    final before = parkingSpots.length;
    parkingSpots.removeWhere((p) => p.id == id);
    if (parkingSpots.length != before) {
      notifyListeners();
      return true;
    }
    return false;
  }

  void addCustomField(CustomField field) {
    customFields.add(field);
    notifyListeners();
  }

  void deleteCustomField(int id) {
    customFields.removeWhere((f) => f.id == id);
    notifyListeners();
  }

  void updateRoleDuration(int index, int days) {
    if (index >= 0 && index < roleSettings.length) {
      roleSettings[index] = RoleBookingSetting(
        roleId: roleSettings[index].roleId,
        roleName: roleSettings[index].roleName,
        durationDays: days,
      );
      notifyListeners();
    }
  }

  Future<void> loadRolesFromApi() async {
    try {
      final roles = await _apiService.getRoles();
      if (roles.isNotEmpty) {
        final existingDurations = {
          for (final r in roleSettings) r.roleName.toLowerCase(): r.durationDays
        };
        roleSettings = roles.map((role) {
          final rName = role.name;
          final dur = existingDurations[rName.toLowerCase()] ??
              (rName.toLowerCase().contains('admin') ||
                      rName.toLowerCase().contains('роп') ||
                      rName.toLowerCase().contains('rop')
                  ? 7
                  : (rName.toLowerCase().contains('man') ||
                          rName.toLowerCase().contains('мен')
                      ? 3
                      : 1));
          return RoleBookingSetting(
            roleId: role.id,
            roleName: rName,
            durationDays: dur,
          );
        }).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('ChessGridController.loadRolesFromApi: $e');
    }
  }

  void updateMonthlyLimit(int limit) {
    monthlyBookingLimit = limit;
    notifyListeners();
  }

  void updateCompanyRequisites(CompanyRequisites req) {
    requisites = req;
    notifyListeners();
  }

  void _initData() {
    customFields = [
      const CustomField(id: 1, scope: 'flat', name: 'Вид из окна', type: 'текст'),
      const CustomField(id: 2, scope: 'flat', name: 'Высота потолков', type: 'число'),
    ];

    roleSettings = [
      const RoleBookingSetting(roleId: 1, roleName: 'user', durationDays: 3),
      const RoleBookingSetting(roleId: 2, roleName: 'manager', durationDays: 3),
      const RoleBookingSetting(roleId: 3, roleName: 'admin', durationDays: 7),
      const RoleBookingSetting(roleId: 4, roleName: 'client', durationDays: 1),
      const RoleBookingSetting(roleId: 5, roleName: 'оператор', durationDays: 2),
      const RoleBookingSetting(roleId: 6, roleName: 'menejer', durationDays: 3),
      const RoleBookingSetting(roleId: 7, roleName: 'sas', durationDays: 1),
      const RoleBookingSetting(roleId: 8, roleName: 'Test', durationDays: 1),
      const RoleBookingSetting(roleId: 9, roleName: 'Тест 2', durationDays: 1),
      const RoleBookingSetting(roleId: 10, roleName: 'Тест', durationDays: 1),
      const RoleBookingSetting(roleId: 11, roleName: 'Тест новой роли', durationDays: 1),
      const RoleBookingSetting(roleId: 12, roleName: 'Новый роли', durationDays: 1),
      const RoleBookingSetting(roleId: 13, roleName: 'Роли', durationDays: 1),
      const RoleBookingSetting(roleId: 14, roleName: 'РОП', durationDays: 7),
      const RoleBookingSetting(roleId: 15, roleName: 'rop', durationDays: 7),
      const RoleBookingSetting(roleId: 16, roleName: 'task', durationDays: 1),
    ];

    requisites = const CompanyRequisites(
      name: 'ООО «Строительная компания»',
      address: '',
      phone: '',
      email: '',
      inn: '',
    );

    complexes = [];
    apartments = [];
    orders = [];
    parkingSpots = [];
  }

  void _startExpirationTimer() {
    _expireTimer?.cancel();
    _expireTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      checkExpiredReservations();
    });
  }

  @override
  void dispose() {
    _expireTimer?.cancel();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Complex Management (TZ section 1)
  // ─────────────────────────────────────────────────────────────────────────

  Future<String?> addComplex({
    required String name,
    required String address,
    int buildingCount = 1,
    String? phone,
    String? email,
    String? salesAddress,
    String? workingHours,
    String? startTime,
    String? endTime,
    double? lat,
    double? lng,
    List<String>? photos,
    List<({String name, int entrances, int floors})> buildings = const [],
  }) async {
    final payload = {
      'name': name,
      'address': address,
      'latitude': (lat ?? 41.311081).toString(),
      'longitude': (lng ?? 69.240562).toString(),
      'number_of_buildings': buildings.isNotEmpty ? buildings.length : buildingCount,
      'sales_department_address': (salesAddress != null && salesAddress.isNotEmpty)
          ? salesAddress
          : address,
      'sales_department_mail': (email != null && email.isNotEmpty)
          ? email
          : 'sales@panorama.uz',
      'sales_department_phone': (phone != null && phone.isNotEmpty)
          ? phone
          : '+998901234567',
      'start_time': (startTime != null && startTime.isNotEmpty)
          ? startTime
          : '09:00',
      'end_time': (endTime != null && endTime.isNotEmpty)
          ? endTime
          : '18:00',
    };

    try {
      final created = await _apiService.createResidentialComplex(
        payload,
        filePaths: photos,
      );
      final failedBuildings = <String>[];
      for (final building in buildings) {
        try {
          await _apiService.createBuilding({
            'name': building.name,
            'residential_complex_id': created.id,
            'number_of_entrances': building.entrances,
            'number_of_floors': building.floors,
            'number_of_apartments_per_floor': 1,
            'type_of_floors': ['Евроремонт'],
            'apartment_types': ['Евроремонт'],
          });
        } catch (_) {
          failedBuildings.add(building.name);
        }
      }
      List<String> effectivePhotos = created.photos;
      if (photos != null && photos.isNotEmpty) {
        effectivePhotos = await ComplexPhotoStore.savePhotos(created.id, photos);
      }
      complexes.insert(0, created.copyWith(photos: effectivePhotos));
      selectComplex(created.id);
      await loadDataFromApi(showLoading: false);
      if (failedBuildings.isEmpty) return null;
      return 'ЖК создан. Не удалось добавить корпуса: ${failedBuildings.join(', ')}';
    } catch (e) {
      debugPrint('ChessGridController.addComplex API error: $e');
      rethrow;
    }
  }

  Future<List<Building>> buildingsOf(int complexId) {
    return _apiService.getBuildings(residentialComplexId: complexId);
  }

  Future<String?> editComplex({
    required int id,
    required String name,
    required String address,
    int buildingCount = 1,
    String? phone,
    String? email,
    String? salesAddress,
    String? workingHours,
    String? startTime,
    String? endTime,
    double? lat,
    double? lng,
    List<String>? photos,
    List<({String name, int entrances, int floors})> buildings = const [],
  }) async {
    final payload = {
      'name': name,
      'address': address,
      'latitude': (lat ?? 41.311081).toString(),
      'longitude': (lng ?? 69.240562).toString(),
      'number_of_buildings': buildingCount,
      'sales_department_address': (salesAddress != null && salesAddress.isNotEmpty)
          ? salesAddress
          : address,
      'sales_department_mail': (email != null && email.isNotEmpty)
          ? email
          : 'sales@panorama.uz',
      'sales_department_phone': (phone != null && phone.isNotEmpty)
          ? phone
          : '+998901234567',
      'start_time': (startTime != null && startTime.isNotEmpty)
          ? startTime
          : '09:00',
      'end_time': (endTime != null && endTime.isNotEmpty)
          ? endTime
          : '18:00',
    };

    try {
      final failedBuildings = <String>[];
      for (final building in buildings) {
        try {
          await _apiService.createBuilding({
            'name': building.name,
            'residential_complex_id': id,
            'number_of_entrances': building.entrances,
            'number_of_floors': building.floors,
            'number_of_apartments_per_floor': 1,
            'type_of_floors': ['Евроремонт'],
            'apartment_types': ['Евроремонт'],
          });
        } catch (_) {
          failedBuildings.add(building.name);
        }
      }
      final updated = await _apiService.updateResidentialComplex(
        id,
        payload,
        filePaths: photos,
      );
      List<String> effectivePhotos = updated.photos;
      if (photos != null && photos.isNotEmpty) {
        effectivePhotos = await ComplexPhotoStore.savePhotos(id, photos);
      }
      final idx = complexes.indexWhere((c) => c.id == id);
      if (idx != -1) {
        complexes[idx] = updated.copyWith(photos: effectivePhotos);
      }
      notifyListeners();
      await loadDataFromApi(showLoading: false);
      if (failedBuildings.isEmpty) return null;
      return 'ЖК сохранён. Не удалось добавить корпуса: ${failedBuildings.join(', ')}';
    } catch (e) {
      debugPrint('ChessGridController.updateComplex API error: $e');
      rethrow;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Queries
  // ─────────────────────────────────────────────────────────────────────────

  List<Apartment> getApartmentsForComplex(int complexId) {
    return apartments.where((a) => a.complexId == complexId).toList();
  }

  ResidentialComplex? findComplexById(int id) {
    try {
      return complexes.firstWhere((c) => c.id == id);
    } catch (_) {
      return complexes.isNotEmpty ? complexes.first : null;
    }
  }

  int getAvailableCount(int complexId) {
    return apartments.where((a) => a.complexId == complexId && a.status == ApartmentStatus.available).length;
  }

  int getBookedCount(int complexId) {
    return apartments.where((a) => a.complexId == complexId && a.status == ApartmentStatus.booked).length;
  }

  int getSoldCount(int complexId) {
    return apartments.where((a) => a.complexId == complexId && a.status == ApartmentStatus.sold).length;
  }

  int getReservedCount(int complexId) {
    return apartments.where((a) => a.complexId == complexId && a.status == ApartmentStatus.reserved).length;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Order actions & Automatic Status Management (TZ section 5.2)
  // ─────────────────────────────────────────────────────────────────────────

  String? createOrder({
    Apartment? apartment,
    String? serverOrderId,
    OrderStatus? orderStatus,
    bool fromServer = false,
    required String buyerName,
    required String buyerPhone,
    required String buyerEmail,
    String? comment,
    required String roleName,
    required DealType dealType,
    double downPayment = 0,
    int months = 12,
    String? barterSubject,
    double barterAmount = 0,
    ParkingSpot? parking,
    Map<int, String>? customFields,
    String? sourceId,
    int? leadId,
    String? managerId,
    ApartmentStatus? targetStatus,
    String? ownerFullName,
    String? gender,
    String? passportSeriesNumber,
    String? passportIssuePlace,
    String? inn,
    String? address,
    DateTime? passportIssueDate,
    DateTime? passportExpiryDate,
    DateTime? birthDate,
    double? pricePerSqm,
    double? totalArea,
    double? customPrice,
    String? currency,
    double? installmentSumOverride,
    double? monthlyPaymentOverride,
  }) {
    if (apartment == null && parking == null) {
      return 'Выберите помещение или паркинг для создания сделки';
    }
    if (!fromServer && !access.canBookApartment) {
      return 'Недостаточно прав для бронирования';
    }

    // Strict TZ rule. A server-created order is already accepted.
    if (!fromServer && apartment != null) {
      if (apartment.status != ApartmentStatus.available) {
        return 'Сделка доступна только для свободных квартир!';
      }

      if (apartment.bookingCountMonth >= monthlyBookingLimit) {
        return 'Лимит исчерпан: одну квартиру нельзя бронировать более $monthlyBookingLimit раз в месяц';
      }
    }

    if (!fromServer && parking != null && apartment == null) {
      if (parking.status != ApartmentStatus.available) {
        return 'Сделка доступна только для свободных парковочных мест!';
      }
    }

    final setting = roleSettings.firstWhere(
      (r) => r.roleName == roleName,
      orElse: () => roleSettings.first,
    );
    final reservedUntil = DateTime.now().add(Duration(days: setting.durationDays));

    final totalPrice = customPrice ?? ((apartment?.totalPrice ?? 0) + (parking?.price ?? 0));

    PaymentDetails? pay;
    if (dealType != DealType.cash) {
      final effectiveBarter = dealType == DealType.mixed ? barterAmount : 0.0;
      final installmentSum = installmentSumOverride ??
          (totalPrice - downPayment - effectiveBarter).clamp(0.0, double.infinity);
      final sched = PaymentDetails.generateSchedule(totalInstallmentSum: installmentSum, months: months);
      final monthlyPayment = monthlyPaymentOverride ?? (sched.isNotEmpty ? sched.first.paymentAmount : 0);
      pay = PaymentDetails(
        downPayment: downPayment,
        months: months,
        installmentSum: installmentSum,
        monthlyPayment: monthlyPayment,
        barterSubject: barterSubject,
        barterAmount: effectiveBarter,
        schedule: sched,
      );
    }

    final orderId = (serverOrderId != null && serverOrderId.isNotEmpty)
        ? serverOrderId
        : 'З-${++_orderIdCounter}';
    final newOrder = Order(
      id: orderId,
      complexId: apartment?.complexId ?? parking?.complexId ?? _selectedComplexId,
      apartmentId: apartment?.id,
      parkingId: parking?.id,
      buyerName: buyerName,
      buyerPhone: buyerPhone,
      buyerEmail: buyerEmail,
      comment: comment,
      manager: roleName,
      dealType: dealType,
      price: totalPrice,
      status: orderStatus ??
          (targetStatus == ApartmentStatus.sold ? OrderStatus.success : OrderStatus.inProgress),
      reservedUntil: reservedUntil,
      paymentDetails: pay,
      customFields: customFields ?? const {},
      sourceId: sourceId,
      leadId: leadId,
      managerId: managerId,
      ownerFullName: ownerFullName ?? buyerName,
      gender: gender,
      passportSeriesNumber: passportSeriesNumber,
      passportIssuePlace: passportIssuePlace,
      inn: inn,
      address: address,
      passportIssueDate: passportIssueDate,
      passportExpiryDate: passportExpiryDate,
      birthDate: birthDate,
      pricePerSqm: pricePerSqm ?? apartment?.pricePerSqm,
      totalArea: totalArea ?? apartment?.totalArea,
      currency: currency ?? 'USD',
      installmentSum: pay?.installmentSum,
      monthlyPayment: pay?.monthlyPayment,
    );

    orders.insert(0, newOrder);

    // Auto-change status of apartment to targetStatus or booked
    final aptNewStatus = targetStatus ?? ApartmentStatus.booked;
    if (apartment != null) {
      final index = apartments.indexWhere((a) => a.id == apartment.id);
      if (index != -1) {
        apartments[index] = apartments[index].copyWith(
          status: aptNewStatus,
          bookingCountMonth: apartments[index].bookingCountMonth + 1,
        );
      }
    }

    if (parking != null) {
      final pIndex = parkingSpots.indexWhere((p) => p.id == parking.id);
      if (pIndex != -1) {
        parkingSpots[pIndex] = parkingSpots[pIndex].copyWith(
          status: aptNewStatus,
          linkedApartmentId: apartment?.id,
        );
      }
    }

    notifyListeners();
    return null; // success
  }

  void toggleApartmentReserve(Apartment apt) {
    if (!access.canBookApartment) return;
    final idx = apartments.indexWhere((a) => a.id == apt.id);
    if (idx == -1) return;
    if (apt.status != ApartmentStatus.available && apt.status != ApartmentStatus.reserved) {
      return;
    }
    final nextStatus = apt.status == ApartmentStatus.reserved
        ? ApartmentStatus.available
        : ApartmentStatus.reserved;

    apartments[idx] = apartments[idx].copyWith(status: nextStatus);
    notifyListeners();
  }

  void updateOrderStatus(Order order, OrderStatus newStatus) {
    final orderIdx = orders.indexWhere((o) => o.id == order.id);
    if (orderIdx == -1) return;

    orders[orderIdx] = orders[orderIdx].copyWith(
      status: newStatus,
      reservedUntil: newStatus == OrderStatus.inProgress ? order.reservedUntil : null,
    );

    if (order.apartmentId != null) {
      final aptIdx = apartments.indexWhere((a) => a.id == order.apartmentId);
      if (aptIdx != -1) {
        ApartmentStatus nextAptStatus;
        if (newStatus == OrderStatus.success) {
          nextAptStatus = ApartmentStatus.sold;
        } else if (newStatus == OrderStatus.rejected) {
          nextAptStatus = ApartmentStatus.available;
        } else {
          nextAptStatus = ApartmentStatus.booked;
        }
        apartments[aptIdx] = apartments[aptIdx].copyWith(status: nextAptStatus);
      }
    }
    notifyListeners();
  }

  int checkExpiredReservations() {
    final now = DateTime.now();
    int expiredCount = 0;
    for (final order in orders) {
      if (order.status == OrderStatus.inProgress &&
          order.reservedUntil != null &&
          order.reservedUntil!.isBefore(now)) {
        updateOrderStatus(order, OrderStatus.rejected);
        expiredCount++;
      }
    }
    return expiredCount;
  }
}
