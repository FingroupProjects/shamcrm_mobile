import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart' as deal;
import 'package:crm_task_manager/screens/chess_grid/chess_grid_access.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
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

  /// Сбрасывает данные шахматки при выходе из аккаунта или смене
  /// организации — как кэши сделок/лидов. Иначе новый пользователь видит
  /// ЖК, квартиры, сделки и права предыдущего.
  /// [reload] — сразу загрузить данные заново (смена организации, когда
  /// экран шахматки может быть открыт).
  static Future<void> resetSession({bool reload = false}) async {
    await ComplexPhotoStore.clearAll();
    final controller = _instance;
    if (controller == null) return;
    controller._resetSessionState();
    if (reload) {
      unawaited(controller.loadAccess());
      unawaited(controller.loadDataFromApi());
    }
  }

  void _resetSessionState() {
    ++_complexLoadGeneration;
    ++_statsGeneration;
    complexes = [];
    apartments = [];
    parkingSpots = [];
    orders = [];
    _ordersByGoodId.clear();
    _statsLoadedComplexIds.clear();
    _selectedComplexId = 0;
    _selectedBuildingKey = '';
    _filter = const ChessGridFilter();
    _filterComplexId = 0;
    _selectedApartment = null;
    complexLoadError = null;
    errorMessage = null;
    isLoading = false;
    isLoadingComplex = false;
    isLoadingApartments = false;
    access = ChessGridAccess.none;
    accessReady = false;
    _initData();
    notifyListeners();
  }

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

  /// Корпуса, выбранные в фильтре шахматки. Пусто — все корпуса ЖК
  /// (так шахматка открывается: все корпуса один под другим).
  Set<String> _selectedBuildingKeys = {};
  Set<String> get selectedBuildingKeys => Set.unmodifiable(_selectedBuildingKeys);

  /// Корпуса, которые сейчас показываются в шахматке, в порядке ЖК.
  List<Building> get visibleBuildings {
    final all = complex.buildings;
    if (_selectedBuildingKeys.isEmpty) return all;
    final picked = all.where((b) => _selectedBuildingKeys.contains(b.key)).toList();
    return picked.isEmpty ? all : picked;
  }

  bool get showsAllBuildings => _selectedBuildingKeys.isEmpty ||
      visibleBuildings.length == complex.buildings.length;

  /// Мультивыбор корпусов. Пустой набор или все корпуса — «Все».
  /// Подъезд имеет смысл только для одного корпуса, иначе сбрасывается.
  void setSelectedBuildings(Set<String> keys) {
    final valid = keys.where((k) => complex.buildings.any((b) => b.key == k)).toSet();
    _selectedBuildingKeys =
        valid.length >= complex.buildings.length ? <String>{} : valid;
    final visible = visibleBuildings;
    if (visible.isNotEmpty) {
      _selectedBuildingKey = visible.first.key;
      _filter = _filter.copyWith(buildingKey: visible.first.key);
    }
    if (visible.length != 1 && _filter.entrance != 0) {
      _filter = _filter.copyWith(entrance: 0);
    }
    notifyListeners();
  }
  ChessGridFilter get filter => _filter;
  Apartment? get selectedApartment => _selectedApartment;

  ResidentialComplex get complex {
    return findComplexById(_selectedComplexId) ??
        (complexes.isNotEmpty
            ? complexes.first
            : ResidentialComplex(
                id: 0,
                name: chessTr('chess_grid_core_default_complex_name', 'Жилой комплекс'),
                address: '',
                buildingCount: 0,
                buildings: const [],
                salesOffice: const SalesOfficeInfo(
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
      // Свежий список (pull-to-refresh) — статистику пересчитываем заново.
      _statsLoadedComplexIds.removeWhere((id) => !complexes.any((c) => c.id == id));
      unawaited(prefetchComplexStats(force: !showLoading));
    } catch (e) {
      errorMessage = e is ChessException
          ? chessTr(e.key, e.fallback, e.args)
          : e.toString().replaceFirst('Exception: ', '');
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
    _filterComplexId = id;
    _selectedBuildingKeys = {};
    _selectedApartment = null;
    notifyListeners();
  }

  // ── Статистика для списка ЖК ─────────────────────────────────────────────

  /// ЖК, по которым квартиры и парковки загружены полностью.
  final Set<int> _statsLoadedComplexIds = <int>{};
  int _statsGeneration = 0;

  /// Квартиры ЖК загружены — карточке можно показывать реальные проценты.
  bool hasStatsFor(int complexId) => _statsLoadedComplexIds.contains(complexId);

  /// Статистика загружена по всем ЖК списка — сводке можно верить.
  bool get allStatsLoaded =>
      complexes.isNotEmpty && complexes.every((c) => _statsLoadedComplexIds.contains(c.id));

  /// В фоне, по одному ЖК за раз, подгружает квартиры и парковки для
  /// процентов на карточках и сводки. Выбранный ЖК и фильтры не трогает.
  /// [force] — обновить и уже загруженные (pull-to-refresh); старые цифры
  /// остаются на карточках, пока не придут новые.
  Future<void> prefetchComplexStats({bool force = false}) async {
    final generation = ++_statsGeneration;
    for (final c in List<ResidentialComplex>.from(complexes)) {
      if (generation != _statsGeneration) return;
      if (!force && _statsLoadedComplexIds.contains(c.id)) continue;
      try {
        var buildings = c.buildings;
        if (buildings.isEmpty) {
          buildings = await _apiService.getBuildings(residentialComplexId: c.id);
        }
        final newApartments = <Apartment>[];
        final newParking = <ParkingSpot>[];
        for (final b in buildings) {
          if (b.id == null) continue;
          final goods = await _apiService.getBuildingGoods(
            buildingId: b.id!,
            residentialComplexId: c.id,
            buildingKey: b.key,
            buildingName: b.name,
          );
          newApartments.addAll(goods.apartments);
          newParking.addAll(goods.parking);
        }
        if (generation != _statsGeneration) return;
        apartments.removeWhere((a) => a.complexId == c.id);
        parkingSpots.removeWhere((p) => p.complexId == c.id);
        apartments.addAll(newApartments);
        parkingSpots.addAll(newParking);
        _statsLoadedComplexIds.add(c.id);
        notifyListeners();
      } catch (e) {
        // Нет сети — карточка останется в состоянии «нет данных».
        debugPrint('ChessGridController.prefetchComplexStats #${c.id}: $e');
      }
    }
  }

  /// Ошибка последней загрузки ЖК (нет сети и т.п.) или null.
  ChessException? complexLoadError;

  /// ЖК, для которого сейчас настроен фильтр пользователя.
  int _filterComplexId = 0;

  /// Номер текущей загрузки ЖК: ответ устаревшего запроса не применяем.
  int _complexLoadGeneration = 0;

  /// Загружает корпуса, квартиры и парковки ЖК.
  ///
  /// * При ошибке сети уже показанные данные не стираются, а в
  ///   [complexLoadError] пишется понятная причина (экран показывает
  ///   «Повторить»).
  /// * Если пользователь успел переключиться на другой ЖК, ответ старого
  ///   запроса отбрасывается.
  /// * Фильтр пользователя сбрасывается только при смене ЖК, а не при
  ///   каждом обновлении (например, после сохранения сделки).
  Future<void> loadComplexDetails(int id, {bool showLoading = true}) async {
    final generation = ++_complexLoadGeneration;
    _selectedComplexId = id;
    if (showLoading) {
      isLoadingComplex = true;
      notifyListeners();
    }

    bool stale() => generation != _complexLoadGeneration;

    try {
      // 1. Корпуса ЖК (GET /api/buildings?residential_complex_id={id})
      List<Building> fetchedBuildings = [];
      Object? buildingsError;
      try {
        fetchedBuildings = await _apiService.getBuildings(residentialComplexId: id);
      } catch (e) {
        buildingsError = e;
        debugPrint('ChessGridController.loadComplexDetails getBuildings error: $e');
      }

      // 2. Сам ЖК (GET /api/residential-complexes/{id})
      ResidentialComplex? fetchedComplex;
      try {
        fetchedComplex = await _apiService.getResidentialComplexById(id);
      } catch (e) {
        debugPrint('ChessGridController.loadComplexDetails getResidentialComplexById error: $e');
      }
      if (stale()) return;

      final combinedBuildings = fetchedBuildings.isNotEmpty
          ? fetchedBuildings
          : (fetchedComplex != null && fetchedComplex.buildings.isNotEmpty
              ? fetchedComplex.buildings
              : <Building>[]);

      // Корпуса не получены из-за ошибки — это не «пустой ЖК».
      // Ничего не стираем, показываем ошибку с повтором.
      if (buildingsError != null && combinedBuildings.isEmpty) {
        complexLoadError = _readableLoadError(buildingsError);
        return;
      }

      final current = findComplexById(id) ?? fetchedComplex;
      if (current == null) {
        complexLoadError = ChessException('chess_grid_err_complex_load', 'Не удалось загрузить жилой комплекс');
        return;
      }

      // 3. Квартиры и парковки всех корпусов — собираем отдельно и
      // подменяем одним шагом, чтобы не было полупустой шахматки.
      final newApartments = <Apartment>[];
      final newParking = <ParkingSpot>[];
      var failedBuildings = 0;
      for (final b in combinedBuildings) {
        if (b.id == null) continue;
        try {
          final goods = await _apiService.getBuildingGoods(
            buildingId: b.id!,
            residentialComplexId: id,
            buildingKey: b.key,
            buildingName: b.name,
          );
          newApartments.addAll(goods.apartments);
          newParking.addAll(goods.parking);
        } catch (e) {
          failedBuildings++;
          debugPrint('ChessGridController.loadComplexDetails error loading b#${b.id}: $e');
          // Оставляем то, что уже было загружено по этому корпусу.
          newApartments.addAll(apartments.where((a) =>
              a.complexId == id && (a.buildingId == b.id || a.buildingKey == b.key)));
          newParking.addAll(parkingSpots.where((p) =>
              p.complexId == id && (p.buildingId == b.id || p.buildingKey == b.key)));
        }
        if (stale()) return;
      }
      if (stale()) return;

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

      if (_filterComplexId != id) {
        _filter = ChessGridFilter(buildingKey: _selectedBuildingKey);
        _filterComplexId = id;
        _selectedBuildingKeys = {};
      } else if (_filter.buildingKey != _selectedBuildingKey) {
        _filter = _filter.copyWith(buildingKey: _selectedBuildingKey);
      }

      // Удалённые корпуса убираем из выбора.
      _selectedBuildingKeys.removeWhere((k) => !combinedBuildings.any((b) => b.key == k));

      apartments.removeWhere((a) => a.complexId == id);
      parkingSpots.removeWhere((p) => p.complexId == id);
      apartments.addAll(newApartments);
      parkingSpots.addAll(newParking);

      complexLoadError = failedBuildings > 0
          ? ChessException('chess_grid_err_partial_load', 'Не удалось обновить данные по {count} корп. Показаны последние загруженные.', {'count': failedBuildings})
          : null;
      if (failedBuildings == 0) _statsLoadedComplexIds.add(id);
    } catch (e) {
      debugPrint('ChessGridController.loadComplexDetails error: $e');
      if (!stale()) complexLoadError = _readableLoadError(e);
    } finally {
      if (!stale()) {
        isLoadingComplex = false;
        notifyListeners();
      }
    }
  }

  /// Текст ошибки для пользователя без «Exception:» и HTML ответа сервера.
  static ChessException _readableLoadError(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '');
    final lower = text.toLowerCase();
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('timeout') ||
        lower.contains('host lookup') ||
        lower.contains('clientexception')) {
      return ChessException('chess_grid_err_no_connection', 'Нет соединения с сервером. Проверьте интернет и повторите.');
    }
    if (text.contains('<html') || text.length > 200) {
      return ChessException('chess_grid_err_server_unavailable', 'Сервер временно недоступен. Повторите попытку позже.');
    }
    return ChessException('chess_grid_err_generic', '{error}', {'error': text});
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
        buildingName: b?.name ?? chessTr('chess_grid_building', 'Корпус'),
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
    final keys = visibleBuildings.map((b) => b.key).toSet();
    if (keys.isEmpty) keys.add(_selectedBuildingKey);
    return apartments.where((a) {
      if (a.complexId != _selectedComplexId) return false;
      if (!keys.contains(a.buildingKey)) return false;
      return _filter.matches(a);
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
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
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
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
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

  Future<ChessException?> addApartment(
    Apartment apt, {
    List<int>? copyToFloors,
    ApartmentExtras extras = ApartmentExtras.none,
  }) async {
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
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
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
        localFiles: extras.localFiles,
        customFields: extras.customFields,
        directoryValues: extras.directoryValues,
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
    return ChessException('chess_grid_warn_copy_floors_failed', 'Квартира создана. Не удалось скопировать на этажи: {floors}', {'floors': failed.join(', ')});
  }

  /// Только локальная замена (например, после загрузки свежих данных).
  /// Для сохранения изменений пользователя используйте [saveApartment].
  void updateApartment(Apartment apt) {
    final idx = apartments.indexWhere((a) => a.id == apt.id);
    if (idx != -1) {
      apartments[idx] = apt;
      notifyListeners();
    }
  }

  /// Сохраняет изменения квартиры на сервере. Локальный список меняется
  /// только после успешного ответа; при ошибке бросает исключение с текстом,
  /// пригодным для показа пользователю.
  Future<void> saveApartment(
    Apartment apt, {
    ApartmentExtras extras = ApartmentExtras.none,
  }) async {
    if (!access.canUpdateApartment) {
      throw ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    }
    final building = complex.buildings.firstWhereOrNull((b) => b.key == apt.buildingKey);
    final buildingId = building?.id ?? apt.buildingId;
    if (buildingId == null) {
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
    }
    final previous = apartments.firstWhereOrNull((a) => a.id == apt.id);
    final moved = previous != null &&
        (previous.floor != apt.floor ||
            previous.entrance != apt.entrance ||
            previous.buildingKey != apt.buildingKey);
    final placed = apt.copyWith(
      buildingId: buildingId,
      position: moved ? _freePosition(apt) : apt.position,
    );

    await _apiService.updateApartmentGood(
      goodId: placed.id,
      buildingId: buildingId,
      entranceId: placed.entranceId,
      entrance: placed.entrance,
      number: placed.number,
      floor: placed.floor,
      rooms: placed.rooms,
      totalArea: placed.totalArea,
      livingArea: placed.livingArea,
      kitchenArea: placed.kitchenArea,
      totalPrice: placed.totalPrice,
      pricePerSqm: placed.pricePerSqm,
      type: placed.type,
      status: placed.status,
      residentialComplexId: placed.complexId,
      position: placed.position,
      localFiles: extras.localFiles,
      customFields: extras.customFields,
      directoryValues: extras.directoryValues,
      keepFileIds: extras.keepFileIds,
    );
    updateApartment(placed);

    // Убранные фото удаляем после успешного сохранения квартиры.
    final failed = <int>[];
    for (final fileId in extras.removedFileIds) {
      try {
        await _apiService.deleteChessGoodFile(fileId);
      } catch (e) {
        debugPrint('ChessGridController.saveApartment deleteFile #$fileId: $e');
        failed.add(fileId);
      }
    }
    if (failed.isNotEmpty) {
      throw ChessException('chess_grid_err_photos_not_deleted', 'Квартира сохранена, но фото ({count}) удалить не удалось. Попробуйте ещё раз.', {'count': failed.length});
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

  /// Причина, по которой квартиру нельзя удалять, или null.
  ChessException? apartmentDeleteBlocker(Apartment apt) {
    if (!access.canDeleteApartment) return ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    final hasDeal = apt.orderId != null ||
        apt.order != null ||
        _ordersByGoodId.containsKey(apt.id) ||
        apt.status == ApartmentStatus.booked ||
        apt.status == ApartmentStatus.sold;
    if (hasDeal) {
      return ChessException('chess_grid_err_apartment_has_deal', 'Нельзя удалить: квартира забронирована, продана или по ней есть сделка');
    }
    return null;
  }

  /// Удаляет квартиру на сервере; из списка убирает только после успеха.
  Future<void> deleteApartment(int id) async {
    final apt = apartments.firstWhereOrNull((a) => a.id == id);
    if (apt == null) return;
    final blocker = apartmentDeleteBlocker(apt);
    if (blocker != null) throw blocker;
    await _apiService.deleteChessGood(id, what: 'квартиру');
    apartments.removeWhere((a) => a.id == id);
    _ordersByGoodId.remove(id);
    notifyListeners();
  }

  Future<void> addParkingSpot(ParkingSpot spot) async {
    if (!access.canCreateApartment) {
      throw ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    }
    final building = complex.buildings.firstWhereOrNull((item) => item.key == spot.buildingKey);
    final buildingId = building?.id ?? spot.buildingId;
    if (buildingId == null) {
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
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

  /// Сохраняет изменения парковочного места на сервере, затем обновляет
  /// локальный список. При ошибке бросает исключение.
  Future<void> saveParkingSpot(ParkingSpot spot) async {
    if (!access.canUpdateApartment) {
      throw ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    }
    final building = complex.buildings.firstWhereOrNull((b) => b.key == spot.buildingKey);
    final buildingId = building?.id ?? spot.buildingId;
    if (buildingId == null) {
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
    }
    await _apiService.updateParkingGood(
      goodId: spot.id,
      buildingId: buildingId,
      name: spot.number,
      parkingType: spot.type,
      price: spot.price,
      totalArea: spot.area,
      status: spot.status,
    );
    final idx = parkingSpots.indexWhere((p) => p.id == spot.id);
    if (idx != -1) {
      parkingSpots[idx] = spot.copyWith(buildingId: buildingId);
      notifyListeners();
    }
  }

  /// Причина, по которой парковку нельзя удалять, или null.
  ChessException? parkingDeleteBlocker(ParkingSpot spot) {
    if (!access.canDeleteApartment) return ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    if (spot.status == ApartmentStatus.booked || spot.status == ApartmentStatus.sold) {
      return ChessException('chess_grid_err_parking_busy', 'Нельзя удалить: место забронировано или продано');
    }
    return null;
  }

  /// Удаляет парковочное место на сервере; из списка убирает после успеха.
  Future<void> deleteParkingSpot(int id) async {
    final spot = parkingSpots.firstWhereOrNull((p) => p.id == id);
    if (spot == null) return;
    final blocker = parkingDeleteBlocker(spot);
    if (blocker != null) throw blocker;
    await _apiService.deleteChessGood(id, what: 'парковочное место');
    parkingSpots.removeWhere((p) => p.id == id);
    notifyListeners();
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
      // Координаты, почту и телефон не выдумываем: пустое не отправляем.
      if (lat != null) 'latitude': lat.toString(),
      if (lng != null) 'longitude': lng.toString(),
      'number_of_buildings': buildings.isNotEmpty ? buildings.length : buildingCount,
      'sales_department_address': (salesAddress != null && salesAddress.isNotEmpty)
          ? salesAddress
          : address,
      if (email != null && email.trim().isNotEmpty)
        'sales_department_mail': email.trim(),
      if (phone != null && phone.trim().isNotEmpty)
        'sales_department_phone': phone.trim(),
      // Рабочие дни: start/end хранят только время, дни — в working_hours
      // (модель ЖК уже читает это поле с сервера).
      if (workingHours != null && workingHours.trim().isNotEmpty)
        'working_hours': workingHours.trim(),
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
      return chessTr('chess_grid_core_complex_created_buildings_failed', 'ЖК создан. Не удалось добавить корпуса: {buildings}', {'buildings': failedBuildings.join(', ')});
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
      // Координаты, почту и телефон не выдумываем: пустое не отправляем.
      if (lat != null) 'latitude': lat.toString(),
      if (lng != null) 'longitude': lng.toString(),
      'number_of_buildings': buildingCount,
      'sales_department_address': (salesAddress != null && salesAddress.isNotEmpty)
          ? salesAddress
          : address,
      if (email != null && email.trim().isNotEmpty)
        'sales_department_mail': email.trim(),
      if (phone != null && phone.trim().isNotEmpty)
        'sales_department_phone': phone.trim(),
      // Рабочие дни: start/end хранят только время, дни — в working_hours
      // (модель ЖК уже читает это поле с сервера).
      if (workingHours != null && workingHours.trim().isNotEmpty)
        'working_hours': workingHours.trim(),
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
      return chessTr('chess_grid_core_complex_saved_buildings_failed', 'ЖК сохранён. Не удалось добавить корпуса: {buildings}', {'buildings': failedBuildings.join(', ')});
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
      return chessTr('chess_grid_core_order_select_object', 'Выберите помещение или паркинг для создания сделки');
    }
    if (!fromServer && !access.canBookApartment) {
      return chessTr('chess_grid_core_order_no_booking_rights', 'Недостаточно прав для бронирования');
    }

    // Strict TZ rule. A server-created order is already accepted.
    if (!fromServer && apartment != null) {
      if (apartment.status != ApartmentStatus.available) {
        return chessTr('chess_grid_core_order_only_free_apartments', 'Сделка доступна только для свободных квартир!');
      }

      if (apartment.bookingCountMonth >= monthlyBookingLimit) {
        return chessTr('chess_grid_core_order_booking_limit', 'Лимит исчерпан: одну квартиру нельзя бронировать более {limit} раз в месяц', {'limit': monthlyBookingLimit});
      }
    }

    if (!fromServer && parking != null && apartment == null) {
      if (parking.status != ApartmentStatus.available) {
        return chessTr('chess_grid_core_order_only_free_parking', 'Сделка доступна только для свободных парковочных мест!');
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

  /// Ставит квартиру в резерв или снимает с него — на сервере.
  /// Возвращает новый статус; при ошибке бросает исключение.
  Future<ApartmentStatus> toggleApartmentReserve(Apartment apt) async {
    if (!access.canBookApartment) {
      throw ChessException('chess_grid_err_no_rights', 'Недостаточно прав для этого действия');
    }
    if (apt.status != ApartmentStatus.available && apt.status != ApartmentStatus.reserved) {
      throw ChessException('chess_grid_err_reserve_only_free', 'Резерв доступен только для свободной квартиры');
    }
    final nextStatus = apt.status == ApartmentStatus.reserved
        ? ApartmentStatus.available
        : ApartmentStatus.reserved;
    final current = apartments.firstWhereOrNull((a) => a.id == apt.id) ?? apt;
    final building = complex.buildings.firstWhereOrNull((b) => b.key == current.buildingKey);
    final buildingId = building?.id ?? current.buildingId;
    if (buildingId == null) {
      throw ChessException('chess_grid_err_building_no_id', 'У корпуса нет идентификатора — обновите шахматку и повторите');
    }
    await _apiService.updateApartmentGood(
      goodId: current.id,
      buildingId: buildingId,
      entranceId: current.entranceId,
      entrance: current.entrance,
      number: current.number,
      floor: current.floor,
      rooms: current.rooms,
      totalArea: current.totalArea,
      livingArea: current.livingArea,
      kitchenArea: current.kitchenArea,
      totalPrice: current.totalPrice,
      pricePerSqm: current.pricePerSqm,
      type: current.type,
      status: nextStatus,
      residentialComplexId: current.complexId,
      position: current.position,
    );
    updateApartment(current.copyWith(status: nextStatus));
    return nextStatus;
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
