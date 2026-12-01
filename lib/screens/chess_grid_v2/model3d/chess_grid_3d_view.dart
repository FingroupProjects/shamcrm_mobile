import 'dart:convert';
import 'dart:math' as math;
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/complex_map_picker_screen.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/apartment_index_3d.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/building_3d_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/complex_3d_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/floor_plan_3d_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/ground_grid_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/section_3d_painter.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/scene_3d_state.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/vector_3d.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/widgets/floating_3d_badge.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/widgets/scene_3d_breadcrumbs.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/widgets/scene_3d_hud_controls.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/widgets/apartment_quick_dock_v2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full Interactive 3D Real Estate Chessboard Visualizer (Media 1, 2, 3, 4)
class ChessGrid3DView extends StatefulWidget {
  final ResidentialComplex complex;
  final VoidCallback? onSwitchTo2D;
  final List<Apartment>? apartments;
  final List<ParkingSpot> parkingSpots;
  /// Действия берёт на себя экран шахматки (те же права и проверки, что в 2D).
  /// null — у пользователя нет права, кнопка выключена.
  final Future<void> Function(Apartment)? onToggleReserve;
  final Future<void> Function(Apartment)? onCreateOrder;
  final Future<void> Function(Apartment)? onOpenApartmentDetail;
  final void Function(ParkingSpot)? onParkingTap;

  const ChessGrid3DView({
    super.key,
    required this.complex,
    this.onSwitchTo2D,
    this.apartments,
    this.parkingSpots = const [],
    this.onToggleReserve,
    this.onCreateOrder,
    this.onOpenApartmentDetail,
    this.onParkingTap,
  });

  @override
  State<ChessGrid3DView> createState() => _ChessGrid3DViewState();
}

class _ChessGrid3DViewState extends State<ChessGrid3DView>
    with TickerProviderStateMixin {
  late Scene3DState _state;

  late final AnimationController _animController;
  Camera3D? _animStartCamera;
  Camera3D? _animTargetCamera;

  Ticker? _rotationTicker;
  Ticker? _flingTicker;
  final ValueNotifier<int> _badgeTick = ValueNotifier<int>(0);
  bool _badgeRefreshScheduled = false;

  void _scheduleBadgeRefresh() {
    if (_badgeRefreshScheduled) return;
    _badgeRefreshScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _badgeRefreshScheduled = false;
      if (mounted) _badgeTick.value++;
    });
  }
  Offset _flingVelocity = Offset.zero;
  Duration _lastFlingTick = Duration.zero;
  Duration _lastRotationTick = Duration.zero;
  double _lastScale = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  // Drag & drop building positioning on Level 1 (Complex ground plane)
  Building? _draggedBuilding;
  Offset? _dragStartLocalPoint;
  Offset? _dragStartBuildingOffset;

  // Cached render info from custom painters for overlay interaction
  List<BuildingRenderInfo> _buildingInfos = [];
  List<EntranceRenderInfo> _entranceInfos = [];
  List<FloorRenderInfo> _floorInfos = [];
  List<Apartment3DRenderInfo> _apartmentInfos = [];
  List<Parking3DRenderInfo> _parkingInfos = [];

  // Единственный источник данных — ChessGridController (как в 2D).
  ResidentialComplex get _effectiveComplex {
    if (widget.complex.buildings.isNotEmpty) return widget.complex;
    final c1 = ChessGridController.instance.complex;
    if (c1.id == widget.complex.id && c1.buildings.isNotEmpty) return c1;
    return widget.complex;
  }

  /// Список квартир кэшируется: painters строят по нему индекс
  /// (ApartmentIndex3D) один раз, а не фильтруют всё в каждом кадре.
  /// Сбрасывается при изменении данных контроллера или виджета.
  List<Apartment>? _apartmentsCache;

  List<Apartment> get _allApartments {
    final cached = _apartmentsCache;
    if (cached != null) return cached;
    final fromWidget = widget.apartments;
    return _apartmentsCache = (fromWidget != null && fromWidget.isNotEmpty)
        ? fromWidget
        : ChessGridController.instance.getApartmentsForComplex(widget.complex.id);
  }

  @override
  void didUpdateWidget(covariant ChessGrid3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.apartments, widget.apartments) ||
        oldWidget.complex.id != widget.complex.id) {
      _apartmentsCache = null;
    }
  }

  /// Расстановка корпусов хранится отдельно для каждой организации:
  /// у разных организаций могут быть ЖК с одинаковым id.
  String _buildingPosKey(SharedPreferences prefs) {
    final org = prefs.getString('selectedOrganization') ?? '';
    return 'chess_3d_building_pos_${org}_${widget.complex.id}';
  }

  Future<void> _handleToggleReserve(Apartment apt) async {
    final toggle = widget.onToggleReserve;
    if (toggle == null) return;
    await toggle(apt);
    if (mounted) _refreshSelectedApartment();
  }

  /// Док показывает актуальную версию выбранной квартиры, а не снимок.
  void _refreshSelectedApartment() {
    final selected = _state.selectedApartment;
    if (selected == null) {
      setState(() {});
      return;
    }
    Apartment? fresh;
    for (final a in _allApartments) {
      if (a.id == selected.id) {
        fresh = a;
        break;
      }
    }
    setState(() {
      if (fresh != null && !identical(fresh, selected)) {
        _state = _state.copyWith(selectedApartment: fresh);
      }
    });
  }

  void _onControllersChanged() {
    if (!mounted) return;
    _apartmentsCache = null;
    _refreshSelectedApartment();
  }

  @override
  void initState() {
    super.initState();
    ChessGridController.instance.addListener(_onControllersChanged);

    final effComplex = _effectiveComplex;
    final initialBuilding = effComplex.buildings.isNotEmpty
        ? effComplex.buildings.first
        : null;

    _state = Scene3DState(
      level: Scene3DLevel.complex,
      selectedBuilding: initialBuilding,
      selectedEntrance: 1,
      // Этаж по умолчанию — не выше реального и не 0 (0 — это паркинг).
      selectedFloor: initialBuilding != null
          ? ApartmentIndex3D.of(_allApartments)
              .effectiveFloorCount(initialBuilding)
              .clamp(1, 7)
          : 1,
      camera: Scene3DState.defaultCameraForLevel(Scene3DLevel.complex),
    );

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addListener(_onCameraAnimTick);

    _flingTicker = createTicker(_onFlingTick);

    // Тикер работает только во время автоповорота: в простое кадры не
    // планируются. Шаг зависит от времени, а не от частоты экрана.
    _rotationTicker = createTicker((elapsed) {
      final dt = (elapsed - _lastRotationTick).inMicroseconds / 1e6;
      _lastRotationTick = elapsed;
      if (!_state.isAutoRotating) {
        _rotationTicker?.stop();
        return;
      }
      if (!_animController.isAnimating && _draggedBuilding == null) {
        setState(() {
          _state = _state.copyWith(
            camera: _state.camera.copyWith(
              yaw: _state.camera.yaw + 0.36 * dt.clamp(0.0, 0.1),
            ),
          );
        });
      }
    });

    _loadSavedSettings();
  }

  Future<void> _loadSavedSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isNight = prefs.getBool('chess_grid_3d_night_mode') ?? false;

      final rawPositions =
          prefs.getString(_buildingPosKey(prefs));
      Map<String, Offset> customOffsets = {};
      if (rawPositions != null && rawPositions.isNotEmpty) {
        final decoded = jsonDecode(rawPositions) as Map<String, dynamic>;
        decoded.forEach((key, val) {
          if (val is Map) {
            customOffsets[key] = Offset(
              (val['x'] as num).toDouble(),
              (val['z'] as num).toDouble(),
            );
          }
        });
      }

      if (mounted) {
        setState(() {
          _state = _state.copyWith(
            isNightMode: isNight,
            customBuildingOffsets: customOffsets,
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading 3D settings: $e');
    }
  }

  Future<void> _saveBuildingPositions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{};
      _state.customBuildingOffsets.forEach((key, offset) {
        map[key] = {'x': offset.dx, 'z': offset.dy};
      });
      await prefs.setString(
          _buildingPosKey(prefs), jsonEncode(map));
    } catch (e) {
      debugPrint('Error saving building positions: $e');
    }
  }

  Future<void> _toggleNightMode() async {
    final next = !_state.isNightMode;
    HapticFeedback.lightImpact();
    setState(() {
      _state = _state.copyWith(isNightMode: next);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('chess_grid_3d_night_mode', next);
    } catch (e) {
      debugPrint('Error saving night mode: $e');
    }
  }

  Future<void> _resetBuildingPositions() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _state = _state.copyWith(customBuildingOffsets: const {});
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_buildingPosKey(prefs));
    } catch (e) {
      debugPrint('Error removing building positions: $e');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('chess_grid_layout_reset_done', fallback: 'Расстановка корпусов сброшена по умолчанию')),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Offset _getDefaultBuildingPos(Building b) {
    final buildings = _effectiveComplex.buildings;
    final i = buildings.indexOf(b);
    final double progress =
        buildings.length > 1 ? i / (buildings.length - 1) : 0.5;
    return Offset(
      115.0 - (progress * 230.0),
      -120.0 + (progress * 220.0),
    );
  }

  void _onCameraAnimTick() {
    if (_animStartCamera == null || _animTargetCamera == null) return;
    final t = Curves.easeInOutCubic.transform(_animController.value);

    final from = _animStartCamera!;
    final to = _animTargetCamera!;
    // Поворот по кратчайшей дуге: после автоповорота yaw мог накопить
    // несколько оборотов, и переход крутил сцену много раз.
    var dYaw = (to.yaw - from.yaw) % (2 * math.pi);
    if (dYaw > math.pi) dYaw -= 2 * math.pi;
    final newYaw = from.yaw + dYaw * t;
    final newPitch = from.pitch + (to.pitch - from.pitch) * t;
    final newZoom = from.zoom + (to.zoom - from.zoom) * t;
    // Камера уровня задаёт и точку фокуса, и сдвиг — раньше они не
    // применялись, и высокая секция оказывалась не по центру.
    final newTarget = from.target + (to.target - from.target) * t;
    final newPan = Offset.lerp(from.panOffset, to.panOffset, t)!;

    setState(() {
      _state = _state.copyWith(
        camera: _state.camera.copyWith(
          yaw: t >= 1 ? _normalizeYaw(newYaw) : newYaw,
          pitch: newPitch,
          zoom: newZoom,
          target: newTarget,
          panOffset: newPan,
        ),
      );
    });
  }

  static double _normalizeYaw(double yaw) {
    final twoPi = 2 * math.pi;
    var y = yaw % twoPi;
    if (y < 0) y += twoPi;
    return y;
  }

  /// Камера уровня с учётом размеров сцены: высокая секция — фокус по
  /// центру высоты, большой план этажа — отдаление, чтобы он влез в экран.
  Camera3D _cameraForLevel(Scene3DLevel level) {
    final base = Scene3DState.defaultCameraForLevel(level);
    final building = _state.selectedBuilding;
    if (building == null) return base;
    final idx = ApartmentIndex3D.of(_allApartments);
    switch (level) {
      case Scene3DLevel.section:
        final floors = idx.effectiveFloorCount(building);
        final floorHeight = floors * 15.5 <= 248 ? 15.5 : 248 / floors;
        final height = floors * floorHeight;
        return base.copyWith(target: Vector3D(0, height / 2, 0));
      case Scene3DLevel.floor:
        final count = idx
            .onFloor(building, _state.selectedFloor, entrance: _state.selectedEntrance)
            .length;
        final fit = FloorPlanLayout.forCount(count).fitScale;
        return base.copyWith(zoom: base.zoom * fit);
      case Scene3DLevel.complex:
      case Scene3DLevel.building:
        return base;
    }
  }

  void _animateCameraTo(Camera3D target) {
    _animStartCamera = _state.camera;
    _animTargetCamera = target;
    _animController.forward(from: 0.0);
  }

  @override
  void dispose() {
    ChessGridController.instance.removeListener(_onControllersChanged);
    _rotationTicker?.dispose();
    _flingTicker?.dispose();
    _badgeTick.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _navigateLevel(Scene3DLevel newLevel) {
    HapticFeedback.mediumImpact();
    setState(() {
      _state = _state.copyWith(
        level: newLevel,
        isAutoRotating: false,
        clearApartment: true,
      );
    });
    _animateCameraTo(_cameraForLevel(newLevel));
  }

  void _navigateBack() {
    HapticFeedback.lightImpact();
    switch (_state.level) {
      case Scene3DLevel.complex:
        widget.onSwitchTo2D?.call();
        break;
      case Scene3DLevel.building:
        _navigateLevel(Scene3DLevel.complex);
        break;
      case Scene3DLevel.section:
        _navigateLevel(Scene3DLevel.building);
        break;
      case Scene3DLevel.floor:
        _navigateLevel(Scene3DLevel.section);
        break;
    }
  }

  void _onNextLevel() {
    switch (_state.level) {
      case Scene3DLevel.complex:
        _navigateLevel(Scene3DLevel.building);
        break;
      case Scene3DLevel.building:
        _navigateLevel(Scene3DLevel.section);
        break;
      case Scene3DLevel.section:
        _navigateLevel(Scene3DLevel.floor);
        break;
      case Scene3DLevel.floor:
        break;
    }
  }

  void _onResetCamera() {
    HapticFeedback.selectionClick();
    _animateCameraTo(_cameraForLevel(_state.level));
  }

  void _orientToNorth() {
    HapticFeedback.lightImpact();
    _animateCameraTo(_state.camera.copyWith(yaw: 0.58));
  }

  void _openGoogleSatelliteMap() {
    HapticFeedback.lightImpact();
    final complex = _effectiveComplex;
    ComplexMapPickerScreen.show(
      context: context,
      initialLat: complex.lat,
      initialLng: complex.lng,
      initialAddress: complex.address,
      complexName: complex.name,
      buildingCount: complex.buildingCount,
      buildings: complex.buildings,
      isReadOnly: true,
    );
  }

  void _onToggleAutoRotate() {
    HapticFeedback.selectionClick();
    setState(() {
      _state = _state.copyWith(isAutoRotating: !_state.isAutoRotating);
    });
    final ticker = _rotationTicker;
    if (ticker != null && _state.isAutoRotating && !ticker.isActive) {
      _lastRotationTick = Duration.zero;
      ticker.start();
    }
  }

  /// Корпус под пальцем; при перекрытии — ближайший к камере.
  BuildingRenderInfo? _buildingAt(Offset p) {
    BuildingRenderInfo? best;
    for (final info in _buildingInfos) {
      if (!info.hitBounds.contains(p)) continue;
      if (best == null || info.depth < best.depth) best = info;
    }
    return best;
  }

  /// Выбор корпуса: подъезд и этаж приводятся к существующим в этом корпусе.
  void _selectBuilding(Building building) {
    final idx = ApartmentIndex3D.of(_allApartments);
    final entrances = idx.effectiveEntranceCount(building);
    final floors = idx.effectiveFloorCount(building);
    setState(() {
      _state = _state.copyWith(
        selectedBuilding: building,
        selectedEntrance: _state.selectedEntrance.clamp(1, entrances < 1 ? 1 : entrances),
        selectedFloor: _state.selectedFloor.clamp(1, floors < 1 ? 1 : floors),
        clearApartment: true,
      );
    });
  }

  // --- Long Press Building Drag & Drop ---
  void _onLongPressStart(LongPressStartDetails details) {
    if (_state.level != Scene3DLevel.complex) return;

    final info = _buildingAt(details.localPosition);
    if (info == null) return;
    HapticFeedback.heavyImpact();
    _draggedBuilding = info.building;
    _dragStartLocalPoint = details.localPosition;
    _dragStartBuildingOffset =
        _state.customBuildingOffsets[info.building.key] ??
            _getDefaultBuildingPos(info.building);

    setState(() {
      _state = _state.copyWith(
        draggingBuildingKey: info.building.key,
        isAutoRotating: false,
      );
    });
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_draggedBuilding == null ||
        _dragStartLocalPoint == null ||
        _dragStartBuildingOffset == null) {
      return;
    }

    final delta = details.localPosition - _dragStartLocalPoint!;
    final cam = _state.camera;

    // Projection of screen delta onto world X/Z plane
    final rightVec = Offset(cam.rightDir.x, cam.rightDir.z);
    final forwardVec = Offset(-cam.cameraDir.x, -cam.cameraDir.z);
    final sinPitch = math.sin(cam.pitch).clamp(0.2, 1.0);

    final worldDeltaX = (rightVec.dx * delta.dx / cam.zoom) +
        (forwardVec.dx * delta.dy / (cam.zoom * sinPitch));
    final worldDeltaZ = (rightVec.dy * delta.dx / cam.zoom) +
        (forwardVec.dy * delta.dy / (cam.zoom * sinPitch));

    final newPosX =
        (_dragStartBuildingOffset!.dx + worldDeltaX).clamp(-350.0, 350.0);
    final newPosZ =
        (_dragStartBuildingOffset!.dy + worldDeltaZ).clamp(-350.0, 350.0);

    final updated = Map<String, Offset>.from(_state.customBuildingOffsets);
    updated[_draggedBuilding!.key] = Offset(newPosX, newPosZ);

    setState(() {
      _state = _state.copyWith(customBuildingOffsets: updated);
    });
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_draggedBuilding != null) {
      HapticFeedback.mediumImpact();
      _saveBuildingPositions();
      final bName = _draggedBuilding!.name;
      setState(() {
        _draggedBuilding = null;
        _dragStartLocalPoint = null;
        _dragStartBuildingOffset = null;
        _state = _state.copyWith(clearDraggingBuilding: true);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.trArgs('chess_grid_3d_position_saved', fallback: 'Положение «{name}» сохранено', args: {'name': bName})),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E2830),
        ),
      );
    }
  }

  // Gesture handling for Orbit & Zoom
  void _onScaleStart(ScaleStartDetails details) {
    if (_draggedBuilding != null) return;
    _flingTicker?.stop();
    _lastScale = 1.0;
    _lastFocalPoint = details.focalPoint;
    if (_state.isAutoRotating) {
      setState(() => _state = _state.copyWith(isAutoRotating: false));
    }
  }

  /// Сдвиг не даёт увести сцену целиком за экран.
  Offset _clampPan(Offset pan, Size box) {
    final mx = box.width * 0.8;
    final my = box.height * 0.8;
    return Offset(pan.dx.clamp(-mx, mx), pan.dy.clamp(-my, my));
  }

  /// Инерция вращения после отпускания пальца.
  void _onScaleEnd(ScaleEndDetails details) {
    if (_draggedBuilding != null || details.pointerCount > 0) return;
    final v = details.velocity.pixelsPerSecond;
    if (v.distance < 250) return;
    _flingVelocity = v;
    _lastFlingTick = Duration.zero;
    if (!(_flingTicker?.isActive ?? true)) _flingTicker?.start();
  }

  void _onFlingTick(Duration elapsed) {
    final dt = ((elapsed - _lastFlingTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastFlingTick = elapsed;
    // Затухание ~ за полсекунды.
    _flingVelocity *= math.pow(0.02, dt).toDouble();
    if (_flingVelocity.distance < 20 || !mounted) {
      _flingTicker?.stop();
      return;
    }
    const sensitivity = 0.007;
    setState(() {
      _state = _state.copyWith(
        camera: _state.camera.copyWith(
          yaw: _state.camera.yaw - _flingVelocity.dx * dt * sensitivity,
          pitch: _state.camera.pitch + _flingVelocity.dy * dt * sensitivity,
        ),
      );
    });
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_draggedBuilding != null) return;
    final delta = details.focalPoint - _lastFocalPoint;
    _lastFocalPoint = details.focalPoint;

    // Single finger drag -> Orbit rotation (Yaw & Pitch)
    if (details.pointerCount == 1) {
      const sensitivity = 0.007;
      final newYaw = _state.camera.yaw - (delta.dx * sensitivity);
      final newPitch = _state.camera.pitch + (delta.dy * sensitivity);

      setState(() {
        _state = _state.copyWith(
          camera: _state.camera.copyWith(
            yaw: newYaw,
            pitch: newPitch,
          ),
        );
      });
    } else if (details.pointerCount >= 2) {
      // Два пальца: масштаб к точке между пальцами + сдвиг сцены.
      final scaleFactor = details.scale / _lastScale;
      _lastScale = details.scale;

      final cam = _state.camera;
      final newZoom = (cam.zoom * scaleFactor).clamp(0.35, 4.0);
      final k = newZoom / cam.zoom;
      final box = context.size ?? Size.zero;
      final center = Offset(box.width / 2, box.height / 2);
      final focal = details.localFocalPoint;
      // Точка под пальцами остаётся на месте при масштабе.
      final pan = focal - center - (focal - center - cam.panOffset) * k + delta;
      setState(() {
        _state = _state.copyWith(
          camera: cam.copyWith(zoom: newZoom, panOffset: _clampPan(pan, box)),
        );
      });
    }
  }

  void _handleTapUp(TapUpDetails details) {
    if (_draggedBuilding != null) return;
    final tapPos = details.localPosition;

    // Hit-testing based on level
    switch (_state.level) {
      case Scene3DLevel.complex:
        final info = _buildingAt(tapPos);
        if (info != null) {
          HapticFeedback.mediumImpact();
          _selectBuilding(info.building);
          _navigateLevel(Scene3DLevel.building);
          return;
        }
        break;

      case Scene3DLevel.building:
        // Зоны соседних подъездов могут касаться — берём ближайший по X.
        EntranceRenderInfo? hit;
        for (final info in _entranceInfos) {
          if (!info.hitBounds.contains(tapPos)) continue;
          if (hit == null ||
              (info.hitBounds.center.dx - tapPos.dx).abs() <
                  (hit.hitBounds.center.dx - tapPos.dx).abs()) {
            hit = info;
          }
        }
        if (hit != null) {
          HapticFeedback.mediumImpact();
          final entrance = hit.entranceNumber;
          setState(() {
            _state = _state.copyWith(selectedEntrance: entrance);
          });
          _navigateLevel(Scene3DLevel.section);
          return;
        }
        break;

      case Scene3DLevel.section:
        FloorRenderInfo? tappedFloor;
        // Сначала точное попадание в грань этажа; бейдж этажа тоже считается.
        for (final info in _floorInfos) {
          if (info.containsPrecise(tapPos) ||
              (info.badgePosition - tapPos).distance <= 18) {
            tappedFloor = info;
            break;
          }
        }
        var closest = double.infinity;
        if (tappedFloor == null) for (final info in _floorInfos) {
          if (!info.hitBounds.contains(tapPos)) continue;
          final distance = (info.hitBounds.center - tapPos).distance;
          if (distance < closest) {
            closest = distance;
            tappedFloor = info;
          }
        }
        if (tappedFloor != null) {
          HapticFeedback.mediumImpact();
          setState(() {
            _state = _state.copyWith(selectedFloor: tappedFloor!.floorNumber);
          });
          _navigateLevel(Scene3DLevel.floor);
        }
        break;

      case Scene3DLevel.floor:
        for (final parking in _parkingInfos) {
          if (parking.hitBounds.contains(tapPos)) {
            HapticFeedback.mediumImpact();
            widget.onParkingTap?.call(parking.spot);
            return;
          }
        }
        Apartment3DRenderInfo? hitApt;
        for (final info in _apartmentInfos) {
          if (info.hitPath?.contains(tapPos) ?? false) {
            hitApt = info;
            break;
          }
        }
        var bestDist = double.infinity;
        if (hitApt == null) {
          for (final info in _apartmentInfos) {
            if (!info.hitBounds.contains(tapPos)) continue;
            final d = (info.hitBounds.center - tapPos).distance;
            if (d < bestDist) {
              bestDist = d;
              hitApt = info;
            }
          }
        }
        if (hitApt != null) {
          final apartment = hitApt.apartment;
          HapticFeedback.mediumImpact();
          setState(() {
            _state = _state.copyWith(selectedApartment: apartment);
          });
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final allApts = _allApartments;
    final complex = _effectiveComplex;
    final building = _state.selectedBuilding ??
        (complex.buildings.isNotEmpty
            ? complex.buildings.first
            : null);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Interactive 3D Canvas
        GestureDetector(
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          onScaleEnd: _onScaleEnd,
          // Двойной тап не слушаем: иначе каждый одиночный тап ждёт ~300 мс.
          // Сброс камеры — кнопкой в панели управления.
          onTapUp: _handleTapUp,
          onLongPressStart: _onLongPressStart,
          onLongPressMoveUpdate: _onLongPressMoveUpdate,
          onLongPressEnd: _onLongPressEnd,
          // Сцена — отдельный слой: перерисовка панелей и меток её не трогает.
          child: RepaintBoundary(
           child: CustomPaint(
            painter: _Master3DScenePainter(
              state: _state,
              complex: complex,
              allApartments: allApts,
              parkingSpots: widget.parkingSpots,
              building: building,
              onRenderFinished: (bInfos, eInfos, fInfos, aInfos, pInfos) {
                _buildingInfos = bInfos;
                _entranceInfos = eInfos;
                _floorInfos = fInfos;
                _apartmentInfos = aInfos;
                _parkingInfos = pInfos;
                _scheduleBadgeRefresh();
              },
            ),
            size: Size.infinite,
           ),
          ),
        ),

        // 2. Interactive 3D Overlay Badges — перестраиваются сразу после
        // отрисовки сцены по её свежим координатам (раньше брались
        // координаты прошлого кадра и метки «плыли» после остановки).
        Positioned.fill(
          child: ValueListenableBuilder<int>(
            valueListenable: _badgeTick,
            builder: (context, _, __) => Stack(
              clipBehavior: Clip.none,
              children: _buildInteractiveFloatingBadges(),
            ),
          ),
        ),

        // 3. Top Breadcrumb Bar
        Positioned(
          top: 10,
          left: 14,
          right: 14,
          child: Center(
            child: Scene3DBreadcrumbs(
              state: _state,
              complex: complex,
              onBack: _navigateBack,
              onSelectLevel: _navigateLevel,
            ),
          ),
        ),

        // 3b. Geolocation & 3D Compass HUD Badge
        Positioned(
          top: 54,
          left: 14,
          child: _buildGeoCompassBadge(),
        ),

        // 4. Entrance Strip for Level 2 (Docked above the bottom bar, no collision)
        if (_state.level == Scene3DLevel.building)
          Positioned(
            bottom: 78,
            left: 20,
            right: 20,
            child: Center(
              child: _buildMedia2EntranceDock(),
            ),
          ),

        // 5. Right HUD Controls (Camera reset, auto-rotate 360, Day/Night toggle)
        Positioned(
          right: 16,
          bottom: _state.level == Scene3DLevel.floor &&
                  _state.selectedApartment != null
              ? 185
              : 80,
          child: Scene3DHudControls(
            state: _state,
            onResetCamera: _onResetCamera,
            onToggleAutoRotate: _onToggleAutoRotate,
            onToggleNightMode: _toggleNightMode,
            onResetBuildingPositions: _resetBuildingPositions,
            onOpenGoogleMap: _openGoogleSatelliteMap,
          ),
        ),

        // 6. Unified Non-Overlapping Bottom Bar (Status Legend + Action Button)
        Positioned(
          left: 14,
          right: 14,
          bottom: _state.level == Scene3DLevel.floor &&
                  _state.selectedApartment != null
              ? 165
              : (MediaQuery.paddingOf(context).bottom > 0
                  ? MediaQuery.paddingOf(context).bottom + 4
                  : 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Scene3DStatusLegend(isNightMode: _state.isNightMode),
              ),
              const SizedBox(width: 8),
              Scene3DNextLevelButton(
                state: _state,
                onNextLevel: _onNextLevel,
              ),
            ],
          ),
        ),

        // 7. Quick Dock on Apartment Selection (Level 4)
        if (_state.level == Scene3DLevel.floor &&
            _state.selectedApartment != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.paddingOf(context).bottom + 4,
            child: ApartmentQuickDockV2(
              apartment: _state.selectedApartment!,
              onClose: () => setState(() {
                // Камеру не сдвигаем: закрытие дока не должно двигать план.
                _state = _state.copyWith(clearApartment: true);
              }),
              onOpenDetail: () {
                final selected = _state.selectedApartment;
                if (selected == null) return;
                widget.onOpenApartmentDetail?.call(selected);
              },
              onToggleReserve: widget.onToggleReserve == null
                  ? null
                  : () => _handleToggleReserve(_state.selectedApartment!),
              onCreateOrder: widget.onCreateOrder == null
                  ? null
                  : () async {
                      await widget.onCreateOrder!(_state.selectedApartment!);
                      if (mounted) _refreshSelectedApartment();
                    },
            ),
          ),
      ],
    );
  }

  /// Real Geolocation Aura & Rotating 3D Compass HUD Badge
  Widget _buildGeoCompassBadge() {
    final complex = _effectiveComplex;
    final lat = complex.lat;
    final lng = complex.lng;
    final address = complex.address.isNotEmpty
        ? complex.address
        : complex.name;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: RepaintBoundary(
        // Без BackdropFilter: размытие под панелью пересчитывалось каждый
        // кадр при вращении сцены; подложка и так почти непрозрачная.
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF202B33).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rotating Compass Rose (Tapping reorients to North)
              GestureDetector(
                onTap: _orientToNorth,
                child: Tooltip(
                  message: context.tr('chess_grid_north_orientation', fallback: 'Ориентация на Север (Нажмите для сброса)'),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Transform.rotate(
                      angle: -_state.camera.yaw + 0.58,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // North pointer (red)
                          Positioned(
                            top: 3,
                            child: Container(
                              width: 3.0,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF5252),
                                borderRadius: BorderRadius.vertical(top: Radius.circular(2)),
                              ),
                            ),
                          ),
                          // South pointer (white)
                          Positioned(
                            bottom: 3,
                            child: Container(
                              width: 3.0,
                              height: 7,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.85),
                                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(2)),
                              ),
                            ),
                          ),
                          // Center pin
                          Container(
                            width: 3.5,
                            height: 3.5,
                            decoration: const BoxDecoration(
                              color: Color(0xFF202B33),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Geo Coordinates & Scale (Tapping opens Google Satellite Map with Complex footprint)
              GestureDetector(
                onTap: _openGoogleSatelliteMap,
                child: Tooltip(
                  message: context.tr('chess_grid_view_on_satellite', fallback: 'Посмотреть ЖК на реальной спутниковой карте Google'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on, size: 11, color: Color(0xFF2979FF)),
                          const SizedBox(width: 3),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 155),
                            child: Text(
                              address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Gilroy',
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(Icons.open_in_new_rounded, size: 10, color: Color(0xFF64B5F6)),
                        ],
                      ),
                      Text(
                        '${lat.toStringAsFixed(4)}°N, ${lng.toStringAsFixed(4)}°E • ${context.tr('chess_grid_google_map', fallback: 'Карта Google')}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 9.0,
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Gilroy',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Media 2 Bottom Badge: "Подъезд 1 · свободно 18 из 36"
  Widget _buildMedia2EntranceDock() {
    final building = _state.selectedBuilding;
    if (building == null) return const SizedBox.shrink();

    final allApts = _allApartments;
    final entApts = ApartmentIndex3D.of(allApts)
        .forEntrance(building, _state.selectedEntrance);

    final total = entApts.length;
    final free = entApts.where((a) => a.status == ApartmentStatus.available).length;

    return GestureDetector(
      onTap: () => _navigateLevel(Scene3DLevel.section),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1E2830).withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2979FF), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFF2ECC71),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${context.tr('chess_grid_entrance', fallback: 'Подъезд')} ${_state.selectedEntrance} · ${context.tr('chess_grid_available', fallback: 'свободно').toLowerCase()} $free ${context.tr('chess_grid_of', fallback: 'из')} $total',
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF2979FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('chess_grid_floors', fallback: 'Этажи'),
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_forward_rounded,
                      size: 12, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Interactive floating labels positioned precisely on 3D coordinates
  List<Widget> _buildInteractiveFloatingBadges() {
    final widgets = <Widget>[];

    switch (_state.level) {
      case Scene3DLevel.complex:
        for (final info in _buildingInfos) {
          final pos = info.badgePosition;
          final isBeingDragged =
              _state.draggingBuildingKey == info.building.key;

          widgets.add(
            Positioned(
              left: pos.dx - 65,
              top: pos.dy - (isBeingDragged ? 55 : 40),
              child: FloatingBuildingBadge(
                title: info.building.name,
                subtitle: isBeingDragged
                    ? context.tr('chess_grid_moving', fallback: 'Перемещение 📍')
                    : '${context.tr('chess_grid_available', fallback: 'свободно').toLowerCase()} ${info.freeApts} ${context.tr('chess_grid_of', fallback: 'из')} ${info.totalApts}',
                isSelected: _state.selectedBuilding?.key == info.building.key ||
                    isBeingDragged,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _selectBuilding(info.building);
                  _navigateLevel(Scene3DLevel.building);
                },
              ),
            ),
          );
        }
        break;

      case Scene3DLevel.building:
        for (final info in _entranceInfos) {
          final pos = info.badgePosition;
          widgets.add(
            Positioned(
              left: pos.dx - 55,
              top: pos.dy - 40,
              child: FloatingEntranceBadge(
                entranceNumber: info.entranceNumber,
                subtitle: '${context.tr('chess_grid_available', fallback: 'свободно').toLowerCase()} ${info.freeApts} ${context.tr('chess_grid_of', fallback: 'из')} ${info.totalApts}',
                isSelected: _state.selectedEntrance == info.entranceNumber,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _state =
                      _state.copyWith(selectedEntrance: info.entranceNumber));
                  _navigateLevel(Scene3DLevel.section);
                },
              ),
            ),
          );
        }
        break;

      case Scene3DLevel.section:
        // При большом числе этажей бейджи слипаются — показываем каждый N-й
        // (и всегда выбранный, первый, последний и паркинг).
        var badgeStep = 1;
        final floorsOnly = _floorInfos.where((i) => i.floorNumber > 0).toList();
        if (floorsOnly.length > 1) {
          final spacing = (floorsOnly.first.badgePosition.dy -
                      floorsOnly.last.badgePosition.dy)
                  .abs() /
              (floorsOnly.length - 1);
          if (spacing > 0 && spacing < 24) badgeStep = (24 / spacing).ceil();
        }
        final topFloor = floorsOnly.isEmpty ? 0 : floorsOnly.last.floorNumber;
        for (final info in _floorInfos) {
          final n = info.floorNumber;
          if (badgeStep > 1 &&
              n > 1 &&
              n != topFloor &&
              n != _state.selectedFloor &&
              n % badgeStep != 0) {
            continue;
          }
          final pos = info.badgePosition;
          widgets.add(
            Positioned(
              // -8: невидимый запас вокруг бейджа этажа.
              left: pos.dx - 13 - 8,
              top: pos.dy - 11 - 8,
                child: FloatingFloorBadge(
                floorNumber: info.floorNumber,
                label: info.floorNumber == 0 ? 'P' : '${info.floorNumber}',
                isSelected: _state.selectedFloor == info.floorNumber,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() =>
                      _state = _state.copyWith(selectedFloor: info.floorNumber));
                  _navigateLevel(Scene3DLevel.floor);
                },
              ),
            ),
          );
        }
        break;

      case Scene3DLevel.floor:
        for (final info in _apartmentInfos) {
          // Мелкие ячейки (много квартир на этаже) — без подписи, чтобы
          // подписи не накрывали друг друга; номер виден в доке при выборе.
          if (!info.showLabel) continue;
          final pos = info.badgePosition;
          widgets.add(
            Positioned(
              left: pos.dx - 32,
              top: pos.dy - 12,
              child: FloatingApartmentUnitBadge(
                number: info.apartment.displayNumber,
                isSelected: info.isSelected,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _state =
                      _state.copyWith(selectedApartment: info.apartment));
                  if (info.apartment.status == ApartmentStatus.booked ||
                      info.apartment.status == ApartmentStatus.reserved) {
                    ChessGridController.instance
                        .loadApartmentById(info.apartment)
                        .then((fresh) {
                      if (mounted &&
                          _state.selectedApartment?.id == fresh.id) {
                        setState(() {
                          _state =
                              _state.copyWith(selectedApartment: fresh);
                        });
                      }
                    }).catchError((Object e) {
                      // Остаётся последняя известная версия квартиры.
                      debugPrint('3D: не удалось обновить квартиру: $e');
                    });
                  }
                },
              ),
            ),
          );
        }
        break;
    }

    return widgets;
  }
}

/// Master 3D Scene Painter routing to specific level renderer
class _Master3DScenePainter extends CustomPainter {
  final Scene3DState state;
  final ResidentialComplex complex;
  final List<Apartment> allApartments;
  final List<ParkingSpot> parkingSpots;
  final Building? building;
  final Function(
    List<BuildingRenderInfo>,
    List<EntranceRenderInfo>,
    List<FloorRenderInfo>,
    List<Apartment3DRenderInfo>,
    List<Parking3DRenderInfo>,
  ) onRenderFinished;

  _Master3DScenePainter({
    required this.state,
    required this.complex,
    required this.allApartments,
    this.parkingSpots = const [],
    required this.building,
    required this.onRenderFinished,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Render Ground Plane & Atmospheric Grid
    GroundGridPainter.render(
      canvas: canvas,
      size: size,
      camera: state.camera,
      complex: complex,
      isNightMode: state.isNightMode,
    );

    var bInfos = <BuildingRenderInfo>[];
    var eInfos = <EntranceRenderInfo>[];
    var fInfos = <FloorRenderInfo>[];
    var aInfos = <Apartment3DRenderInfo>[];
    var pInfos = <Parking3DRenderInfo>[];

    // 2. Render 3D Model by active level
    switch (state.level) {
      case Scene3DLevel.complex:
        bInfos = Complex3DPainter.render(
          canvas: canvas,
          size: size,
          camera: state.camera,
          complex: complex,
          allApartments: allApartments,
          highlightedBuilding: state.selectedBuilding,
          isNightMode: state.isNightMode,
          customOffsets: state.customBuildingOffsets,
          draggingBuildingKey: state.draggingBuildingKey,
        );
        break;

      case Scene3DLevel.building:
        if (building != null) {
          eInfos = Building3DPainter.render(
            canvas: canvas,
            size: size,
            camera: state.camera,
            building: building!,
            allApartments: allApartments,
            selectedEntrance: state.selectedEntrance,
            isNightMode: state.isNightMode,
          );
        }
        break;

      case Scene3DLevel.section:
        if (building != null) {
          fInfos = Section3DPainter.render(
            canvas: canvas,
            size: size,
            camera: state.camera,
            building: building!,
            entrance: state.selectedEntrance,
            selectedFloor: state.selectedFloor,
            allApartments: allApartments,
            parkingSpots: parkingSpots,
            isNightMode: state.isNightMode,
          );
        }
        break;

      case Scene3DLevel.floor:
        if (building != null) {
          final floorApts = ApartmentIndex3D.of(allApartments).onFloor(
                building!,
                state.selectedFloor,
                entrance: state.selectedEntrance,
              );

          final floorParking = state.selectedFloor <= 0
              ? parkingSpots.where((spot) {
                  return spot.buildingKey == building!.key ||
                      (building!.id != null && spot.buildingId == building!.id);
                }).toList()
              : const <ParkingSpot>[];

          aInfos = FloorPlan3DPainter.render(
            canvas: canvas,
            size: size,
            camera: state.camera,
            building: building!,
            entrance: state.selectedEntrance,
            floor: state.selectedFloor,
            floorApartments: floorApts,
            selectedApartment: state.selectedApartment,
            parkingSpots: floorParking,
            parkingHits: pInfos,
          );
        }
        break;
    }

    onRenderFinished(bInfos, eInfos, fInfos, aInfos, pInfos);
  }

  @override
  bool shouldRepaint(covariant _Master3DScenePainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.complex != complex ||
        oldDelegate.allApartments != allApartments ||
        oldDelegate.parkingSpots != parkingSpots ||
        oldDelegate.building != building;
  }
}
