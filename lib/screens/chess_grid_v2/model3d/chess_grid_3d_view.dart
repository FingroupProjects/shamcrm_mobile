import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart' as deal;
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/controllers/chess_grid_v2_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/apartment_detail_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/complex_map_picker_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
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
  final Function(Apartment)? onToggleReserve;

  const ChessGrid3DView({
    super.key,
    required this.complex,
    this.onSwitchTo2D,
    this.apartments,
    this.parkingSpots = const [],
    this.onToggleReserve,
  });

  @override
  State<ChessGrid3DView> createState() => _ChessGrid3DViewState();
}

class _ChessGrid3DViewState extends State<ChessGrid3DView>
    with TickerProviderStateMixin {
  late final ChessGridV2Controller _controller;
  late Scene3DState _state;

  late final AnimationController _animController;
  Camera3D? _animStartCamera;
  Camera3D? _animTargetCamera;

  Ticker? _rotationTicker;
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

  ResidentialComplex get _effectiveComplex {
    if (widget.complex.buildings.isNotEmpty) return widget.complex;
    final c1 = ChessGridController.instance.complex;
    if (c1.id == widget.complex.id && c1.buildings.isNotEmpty) return c1;
    final c2 = _controller.complex;
    if (c2.id == widget.complex.id && c2.buildings.isNotEmpty) return c2;
    return widget.complex;
  }

  List<Apartment> get _allApartments {
    if (widget.apartments != null && widget.apartments!.isNotEmpty) {
      return widget.apartments!;
    }
    final v2Apts = _controller.getApartmentsForComplex(widget.complex.id);
    if (v2Apts.isNotEmpty) return v2Apts;
    return ChessGridController.instance.getApartmentsForComplex(widget.complex.id);
  }

  void _handleToggleReserve(Apartment apt) {
    if (widget.onToggleReserve != null) {
      widget.onToggleReserve!(apt);
    } else {
      _controller.toggleApartmentReserve(apt);
      ChessGridController.instance.toggleApartmentReserve(apt);
    }
    setState(() {});
  }

  void _onControllersChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _controller = ChessGridV2Controller.instance;

    ChessGridController.instance.addListener(_onControllersChanged);
    _controller.addListener(_onControllersChanged);

    if (_allApartments.isEmpty) {
      ChessGridController.instance.loadComplexDetails(widget.complex.id, showLoading: false);
      _controller.loadComplexDetails(widget.complex.id, showLoading: false);
    }

    final effComplex = _effectiveComplex;
    final initialBuilding = effComplex.buildings.isNotEmpty
        ? effComplex.buildings.first
        : null;

    _state = Scene3DState(
      level: Scene3DLevel.complex,
      selectedBuilding: initialBuilding,
      selectedEntrance: 1,
      selectedFloor: initialBuilding != null
          ? (initialBuilding.floorCount >= 7 ? 7 : initialBuilding.floorCount)
          : 7,
      camera: Scene3DState.defaultCameraForLevel(Scene3DLevel.complex),
    );

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addListener(_onCameraAnimTick);

    _rotationTicker = createTicker((elapsed) {
      if (_state.isAutoRotating &&
          !_animController.isAnimating &&
          _draggedBuilding == null) {
        setState(() {
          _state = _state.copyWith(
            camera: _state.camera.copyWith(
              yaw: _state.camera.yaw + 0.006,
            ),
          );
        });
      }
    });
    _rotationTicker?.start();

    _loadSavedSettings();
  }

  Future<void> _loadSavedSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isNight = prefs.getBool('chess_grid_3d_night_mode') ?? false;

      final rawPositions =
          prefs.getString('chess_3d_building_pos_${widget.complex.id}');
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
          'chess_3d_building_pos_${widget.complex.id}', jsonEncode(map));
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
      await prefs.remove('chess_3d_building_pos_${widget.complex.id}');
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

    final newYaw = _animStartCamera!.yaw +
        (_animTargetCamera!.yaw - _animStartCamera!.yaw) * t;
    final newPitch = _animStartCamera!.pitch +
        (_animTargetCamera!.pitch - _animStartCamera!.pitch) * t;
    final newZoom = _animStartCamera!.zoom +
        (_animTargetCamera!.zoom - _animStartCamera!.zoom) * t;

    setState(() {
      _state = _state.copyWith(
        camera: _state.camera.copyWith(
          yaw: newYaw,
          pitch: newPitch,
          zoom: newZoom,
        ),
      );
    });
  }

  void _animateCameraTo(Camera3D target) {
    _animStartCamera = _state.camera;
    _animTargetCamera = target;
    _animController.forward(from: 0.0);
  }

  @override
  void dispose() {
    ChessGridController.instance.removeListener(_onControllersChanged);
    _controller.removeListener(_onControllersChanged);
    _rotationTicker?.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _navigateLevel(Scene3DLevel newLevel) {
    HapticFeedback.mediumImpact();
    setState(() {
      _state = _state.copyWith(
        level: newLevel,
        isAutoRotating: false,
      );
    });
    _animateCameraTo(Scene3DState.defaultCameraForLevel(newLevel));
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
    _animateCameraTo(Scene3DState.defaultCameraForLevel(_state.level));
  }

  void _orientToNorth() {
    HapticFeedback.lightImpact();
    _animateCameraTo(_state.camera.copyWith(yaw: 0.58));
  }

  void _openGoogleSatelliteMap() {
    HapticFeedback.lightImpact();
    ComplexMapPickerScreen.show(
      context: context,
      initialLat: widget.complex.lat,
      initialLng: widget.complex.lng,
      initialAddress: widget.complex.address,
      complexName: widget.complex.name,
      buildingCount: widget.complex.buildingCount,
      buildings: widget.complex.buildings,
      isReadOnly: true,
    );
  }

  void _onToggleAutoRotate() {
    HapticFeedback.selectionClick();
    setState(() {
      _state = _state.copyWith(isAutoRotating: !_state.isAutoRotating);
    });
  }

  // --- Long Press Building Drag & Drop ---
  void _onLongPressStart(LongPressStartDetails details) {
    if (_state.level != Scene3DLevel.complex) return;

    for (final info in _buildingInfos) {
      if (info.hitBounds.contains(details.localPosition)) {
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
        return;
      }
    }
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
          content: Text('Положение $bName сохранено 📍'),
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
    _lastScale = 1.0;
    _lastFocalPoint = details.focalPoint;
    if (_state.isAutoRotating) {
      setState(() => _state = _state.copyWith(isAutoRotating: false));
    }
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
      // Two finger pinch -> Zoom
      final scaleFactor = details.scale / _lastScale;
      _lastScale = details.scale;

      final newZoom = _state.camera.zoom * scaleFactor;
      setState(() {
        _state = _state.copyWith(
          camera: _state.camera.copyWith(zoom: newZoom),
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
        for (final info in _buildingInfos) {
          if (info.hitBounds.contains(tapPos)) {
            HapticFeedback.mediumImpact();
            setState(() {
              _state = _state.copyWith(selectedBuilding: info.building);
            });
            _navigateLevel(Scene3DLevel.building);
            return;
          }
        }
        break;

      case Scene3DLevel.building:
        for (final info in _entranceInfos) {
          if (info.hitBounds.contains(tapPos)) {
            HapticFeedback.mediumImpact();
            setState(() {
              _state = _state.copyWith(selectedEntrance: info.entranceNumber);
            });
            _navigateLevel(Scene3DLevel.section);
            return;
          }
        }
        break;

      case Scene3DLevel.section:
        FloorRenderInfo? tappedFloor;
        var closest = double.infinity;
        for (final info in _floorInfos) {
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
            OrderCreateSheet.show(context: context, parking: parking.spot);
            return;
          }
        }
        for (final info in _apartmentInfos) {
          if (info.hitBounds.contains(tapPos)) {
            HapticFeedback.mediumImpact();
            setState(() {
              _state = _state.copyWith(
                selectedApartment: info.apartment,
                camera: _state.camera.copyWith(
                  panOffset: const Offset(0, -120),
                ),
              );
            });
            return;
          }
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
          onDoubleTap: _onResetCamera,
          onTapUp: _handleTapUp,
          onLongPressStart: _onLongPressStart,
          onLongPressMoveUpdate: _onLongPressMoveUpdate,
          onLongPressEnd: _onLongPressEnd,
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
              },
            ),
            size: Size.infinite,
          ),
        ),

        // 2. Interactive 3D Overlay Badges
        ..._buildInteractiveFloatingBadges(),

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
                _state = _state.copyWith(
                  clearApartment: true,
                  camera:
                      _state.camera.copyWith(panOffset: const Offset(0, -30)),
                );
              }),
              onOpenDetail: () async {
                final selected = _state.selectedApartment;
                if (selected == null) return;
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const Center(child: CircularProgressIndicator()),
                );
                Apartment fresh;
                try {
                  fresh = await ChessGridController.instance.loadApartmentById(selected);
                } catch (_) {
                  if (context.mounted) {
                    Navigator.of(context, rootNavigator: true).pop();
                  }
                  return;
                }
                if (!context.mounted) return;
                Navigator.of(context, rootNavigator: true).pop();
                ApartmentDetailSheet.show(
                  context: context,
                  apartment: fresh,
                  onCreateOrder: () {
                    if (fresh.status == ApartmentStatus.booked ||
                        fresh.status == ApartmentStatus.reserved) {
                      _openDealForApartment(fresh);
                    } else {
                      OrderCreateSheet.show(
                        context: context,
                        apartment: fresh,
                      );
                    }
                  },
                  onToggleReserve: () {
                    _handleToggleReserve(fresh);
                  },
                );
              },
              onToggleReserve: () {
                _handleToggleReserve(_state.selectedApartment!);
              },
              onCreateOrder: () {
                final apt = _state.selectedApartment!;
                if (apt.status == ApartmentStatus.booked ||
                    apt.status == ApartmentStatus.reserved) {
                  _openDealForApartment(apt);
                } else {
                  OrderCreateSheet.show(
                    context: context,
                    apartment: apt,
                  );
                }
              },
            ),
          ),
      ],
    );
  }

  Future<void> _openDealForApartment(Apartment apartment) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final api = ApiService();
      deal.Order? order = apartment.order ??
          ChessGridController.instance.getOrderByGoodId(apartment.id);
      order ??= await api.getOrderByGoodId(apartment.id);

      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (order == null) {
        if (mounted) {
          showCustomSnackBar(
            context: context,
            message: 'Сделка по этой квартире не найдена',
            isSuccess: false,
          );
        }
        return;
      }

      if (!mounted) return;

      final navResult = await OrderCreateSheet.show(
        context: context,
        apartment: apartment,
        existingOrder: order,
      );

      if (navResult is Map && navResult['success'] == true) {
        if (mounted) {
          final updated =
              await ChessGridController.instance.loadApartmentById(apartment);
          if (mounted && _state.selectedApartment?.id == updated.id) {
            setState(() {
              _state = _state.copyWith(selectedApartment: updated);
            });
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        showCustomSnackBar(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
          isSuccess: false,
        );
      }
    }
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
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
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
    final entApts = allApts
        .where((a) =>
            (a.buildingKey == building.key || (building.id != null && a.buildingId == building.id)) &&
            a.entrance == _state.selectedEntrance)
        .toList();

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
                  setState(() =>
                      _state = _state.copyWith(selectedBuilding: info.building));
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
        for (final info in _floorInfos) {
          final pos = info.badgePosition;
          widgets.add(
            Positioned(
              left: pos.dx - 13,
              top: pos.dy - 11,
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
          final floorApts = allApartments
              .where((a) =>
                  (a.buildingKey == building!.key || (building!.id != null && a.buildingId == building!.id)) &&
                  a.entrance == state.selectedEntrance &&
                  a.floor == state.selectedFloor)
              .toList();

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
