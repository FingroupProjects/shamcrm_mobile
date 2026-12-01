import 'dart:math' as math;

import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/painters/poly_3d.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/vector_3d.dart';
import 'package:flutter/material.dart';

class Apartment3DRenderInfo {
  final Apartment apartment;
  final Offset badgePosition;
  final Rect hitBounds;
  final bool isSelected;

  /// Верхняя грань квартиры на экране: грани не перекрываются, тап точный.
  final Path? hitPath;

  /// Можно ли показать подпись номера (ячейка на экране достаточно широкая).
  final bool showLabel;

  const Apartment3DRenderInfo({
    required this.apartment,
    required this.badgePosition,
    required this.hitBounds,
    required this.isSelected,
    this.hitPath,
    this.showLabel = true,
  });
}

class Parking3DRenderInfo {
  final ParkingSpot spot;
  final Rect hitBounds;

  const Parking3DRenderInfo({
    required this.spot,
    required this.hitBounds,
  });
}

/// Сетка плана этажа: при большом числе квартир плита растёт, а ячейка не
/// становится меньше [minCell] (раньше от ~120 квартир размер уходил в минус).
class FloorPlanLayout {
  static const double baseSlabWidth = 148.0;
  static const double baseSlabDepth = 138.0;
  static const double gap = 6.0;
  static const double minCell = 24.0;

  final int cols;
  final int rows;
  final double aptW;
  final double aptD;
  final double slabWidth;
  final double slabDepth;

  const FloorPlanLayout._(this.cols, this.rows, this.aptW, this.aptD,
      this.slabWidth, this.slabDepth);

  factory FloorPlanLayout.forCount(int count) {
    if (count <= 0) {
      return const FloorPlanLayout._(1, 1, 58, 52, baseSlabWidth, baseSlabDepth);
    }
    final cols = count <= 2
        ? count
        : count <= 8
            ? 4
            : count <= 36
                ? 6
                : (math.sqrt(count * 1.1)).ceil();
    final rows = (count / cols).ceil();
    var aptW = ((baseSlabWidth - 20) - gap * (cols - 1)) / cols;
    var aptD = ((baseSlabDepth - 20) - gap * (rows - 1)) / rows;
    if (aptW < minCell) aptW = minCell;
    if (aptD < minCell) aptD = minCell;
    final slabWidth = math.max(baseSlabWidth, cols * aptW + gap * (cols - 1) + 20);
    final slabDepth = math.max(baseSlabDepth, rows * aptD + gap * (rows - 1) + 20);
    return FloorPlanLayout._(cols, rows, aptW, aptD, slabWidth, slabDepth);
  }

  /// Во сколько раз отдалить камеру, чтобы план целиком влез в экран.
  double get fitScale {
    final k = math.max(slabWidth / baseSlabWidth, slabDepth / baseSlabDepth);
    return k <= 1 ? 1 : 1 / k;
  }
}

/// Renders Level 4: 3D Volumetric Architectural Floor Plan (Media 4 in Web)
class FloorPlan3DPainter {
  static List<Apartment3DRenderInfo> render({
    required Canvas canvas,
    required Size size,
    required Camera3D camera,
    required Building building,
    required int entrance,
    required int floor,
    required List<Apartment> floorApartments,
    Apartment? selectedApartment,
    List<ParkingSpot> parkingSpots = const [],
    List<Parking3DRenderInfo>? parkingHits,
  }) {
    if (floor <= 0 && parkingSpots.isNotEmpty) {
      _renderParkingPlan(
        canvas: canvas,
        size: size,
        camera: camera,
        parkingSpots: parkingSpots,
        parkingHits: parkingHits,
      );
      return [];
    }
    final result = <Apartment3DRenderInfo>[];
    final allPolys = <Poly3D>[];

    final layout = FloorPlanLayout.forCount(floorApartments.length);
    // Main floor foundation plate dimensions matching Three.js Web (Media 4)
    final double slabWidth = layout.slabWidth;
    final double slabDepth = layout.slabDepth;
    const double slabThickness = 8.5;

    // 1. Foundation Slab (White horizontal architectural concrete plate with chamfer)
    allPolys.addAll(Poly3D.createBox(
      center: const Vector3D(0, slabThickness / 2, 0),
      width: slabWidth,
      height: slabThickness,
      depth: slabDepth,
      topColor: const Color(0xFFF7FAF9),
      frontColor: const Color(0xFFE0E7E5),
      sideColor: const Color(0xFFD2DBD9),
      strokeColor: const Color(0xFFBCC7C4),
      strokeWidth: 0.8,
      camera: camera,
    ));

    final displayUnits = List<Apartment>.from(floorApartments)
      ..sort((a, b) {
        final byPosition = a.position.compareTo(b.position);
        if (byPosition != 0) return byPosition;
        return a.number.compareTo(b.number);
      });
    final positions = <Vector3D>[];
    const double aptH = 15.0;
    var aptW = 58.0;
    var aptD = 52.0;

    if (displayUnits.isNotEmpty) {
      final count = displayUnits.length;
      final cols = layout.cols;
      final rows = layout.rows;
      const gap = FloorPlanLayout.gap;
      aptW = layout.aptW;
      aptD = layout.aptD;
      for (var i = 0; i < count; i++) {
        final col = i % cols;
        final row = i ~/ cols;
        final x = -((cols - 1) * (aptW + gap)) / 2 + col * (aptW + gap);
        final z = -((rows - 1) * (aptD + gap)) / 2 + row * (aptD + gap);
        positions.add(Vector3D(x, slabThickness + (aptH / 2), z));
      }
    }

    for (int i = 0; i < displayUnits.length; i++) {
      final apt = displayUnits[i];
      final pos = positions[i];
      final isSelected = selectedApartment?.id == apt.id;

      // Solid architectural colors from Three.js Web (Media 4)
      Color topColor;
      Color frontColor;
      Color sideColor;

      switch (apt.status) {
        case ApartmentStatus.available:
          // Emerald Green
          topColor = const Color(0xFF10B981);
          frontColor = const Color(0xFF059669);
          sideColor = const Color(0xFF047857);
          break;
        case ApartmentStatus.booked:
          // Warm Amber Orange
          topColor = const Color(0xFFF59E0B);
          frontColor = const Color(0xFFD97706);
          sideColor = const Color(0xFFB45309);
          break;
        case ApartmentStatus.sold:
          // Slate Cool Gray
          topColor = const Color(0xFF94A3B8);
          frontColor = const Color(0xFF64748B);
          sideColor = const Color(0xFF475569);
          break;
        case ApartmentStatus.reserved:
          // Royal Blue
          topColor = const Color(0xFF3B82F6);
          frontColor = const Color(0xFF2563EB);
          sideColor = const Color(0xFF1D4ED8);
          break;
      }

      allPolys.addAll(Poly3D.createBox(
        center: pos,
        width: aptW,
        height: aptH,
        depth: aptD,
        topColor: topColor,
        frontColor: frontColor,
        sideColor: sideColor,
        strokeColor: isSelected
            ? const Color(0xFF7C4DFF) // Purple neon highlight line (Media 4)
            : Colors.black.withValues(alpha: 0.12),
        strokeWidth: isSelected ? 2.4 : 0.8,
        camera: camera,
      ));

      // Screen coordinate for the apartment badge (centered on top face)
      final badgePoint = Vector3D(pos.x, slabThickness + aptH + 0.5, pos.z);
      final badgeScreenPos = camera.project(badgePoint, size);

      // Зона тапа — спроецированная верхняя грань (учитывает наклон и
      // перспективу; соседние грани не перекрываются).
      final topY = slabThickness + aptH;
      final c0 = camera.project(Vector3D(pos.x - aptW / 2, topY, pos.z - aptD / 2), size);
      final c1 = camera.project(Vector3D(pos.x + aptW / 2, topY, pos.z - aptD / 2), size);
      final c2 = camera.project(Vector3D(pos.x + aptW / 2, topY, pos.z + aptD / 2), size);
      final c3 = camera.project(Vector3D(pos.x - aptW / 2, topY, pos.z + aptD / 2), size);
      final hitPath = Path()..addPolygon([c0, c1, c2, c3], true);
      final hitRect = hitPath.getBounds();

      result.add(Apartment3DRenderInfo(
        apartment: apt,
        badgePosition: badgeScreenPos,
        hitBounds: hitRect,
        isSelected: isSelected,
        hitPath: hitPath,
        showLabel: isSelected || hitRect.width >= 40,
      ));
    }

    // Sort polygons by depth
    allPolys.sort((a, b) => b.depth.compareTo(a.depth));

    // Render solid mesh
    for (final poly in allPolys) {
      poly.render(canvas, size, camera);
    }

    // 3. Render Neon Outline around selected Apartment (Media 4)
    for (final info in result) {
      if (info.isSelected) {
        _renderSelectedApartmentGlow(
          canvas: canvas,
          size: size,
          camera: camera,
          aptIndex: displayUnits.indexOf(info.apartment),
          positions: positions,
          aptW: aptW,
          aptD: aptD,
          aptH: aptH,
        );
      }
    }

    return result;
  }

  static void _renderSelectedApartmentGlow({
    required Canvas canvas,
    required Size size,
    required Camera3D camera,
    required int aptIndex,
    required List<Vector3D> positions,
    required double aptW,
    required double aptD,
    required double aptH,
  }) {
    if (aptIndex < 0 || aptIndex >= positions.length) return;
    final pos = positions[aptIndex];

    final hw = (aptW / 2) + 1.5;
    final hd = (aptD / 2) + 1.5;
    final topY = pos.y + (aptH / 2) + 0.5;
    final bottomY = pos.y - (aptH / 2) - 0.2;

    final b0 = camera.project(Vector3D(pos.x - hw, bottomY, pos.z - hd), size);
    final b1 = camera.project(Vector3D(pos.x + hw, bottomY, pos.z - hd), size);
    final b2 = camera.project(Vector3D(pos.x + hw, bottomY, pos.z + hd), size);
    final b3 = camera.project(Vector3D(pos.x - hw, bottomY, pos.z + hd), size);

    final t0 = camera.project(Vector3D(pos.x - hw, topY, pos.z - hd), size);
    final t1 = camera.project(Vector3D(pos.x + hw, topY, pos.z - hd), size);
    final t2 = camera.project(Vector3D(pos.x + hw, topY, pos.z + hd), size);
    final t3 = camera.project(Vector3D(pos.x - hw, topY, pos.z + hd), size);

    // Purple/Indigo Neon Highlight (Media 4)
    final glowPaint = Paint()
      ..color = const Color(0xFF7C4DFF)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final softGlow = Paint()
      ..color = const Color(0xFF7C4DFF).withValues(alpha: 0.3)
      ..strokeWidth = 5.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    for (final p in [softGlow, glowPaint]) {
      // Top loop
      canvas.drawPath(Path()..moveTo(t0.dx, t0.dy)..lineTo(t1.dx, t1.dy)..lineTo(t2.dx, t2.dy)..lineTo(t3.dx, t3.dy)..close(), p);
      // Vertical pillars
      canvas.drawLine(b0, t0, p);
      canvas.drawLine(b1, t1, p);
      canvas.drawLine(b2, t2, p);
      canvas.drawLine(b3, t3, p);
    }
  }

  static void _renderParkingPlan({
    required Canvas canvas,
    required Size size,
    required Camera3D camera,
    required List<ParkingSpot> parkingSpots,
    List<Parking3DRenderInfo>? parkingHits,
  }) {
    final allPolys = <Poly3D>[];
    const double slabWidth = 148.0;
    const double slabDepth = 138.0;
    const double slabThickness = 8.5;
    allPolys.addAll(Poly3D.createBox(
      center: const Vector3D(0, slabThickness / 2, 0),
      width: slabWidth,
      height: slabThickness,
      depth: slabDepth,
      topColor: const Color(0xFFE8F3F7),
      frontColor: const Color(0xFFD0DEE6),
      sideColor: const Color(0xFFC3D3DC),
      strokeColor: const Color(0xFFA9BEC8),
      strokeWidth: 0.8,
      camera: camera,
    ));
    allPolys.sort((a, b) => b.depth.compareTo(a.depth));
    for (final poly in allPolys) {
      poly.render(canvas, size, camera);
    }

    final spots = parkingSpots.take(8).toList();
    const columns = 4;
    const stallW = 28.0;
    const stallD = 46.0;
    const stallH = 6.0;
    for (var i = 0; i < spots.length; i++) {
      final spot = spots[i];
      final col = i % columns;
      final row = i ~/ columns;
      final x = -48.0 + col * 32.0;
      final z = row == 0 ? -28.0 : 28.0;
      final color = switch (spot.status) {
        ApartmentStatus.available => const Color(0xFF10B981),
        ApartmentStatus.booked => const Color(0xFFF59E0B),
        ApartmentStatus.sold => const Color(0xFF94A3B8),
        ApartmentStatus.reserved => const Color(0xFF3B82F6),
      };
      final boxes = Poly3D.createBox(
        center: Vector3D(x, slabThickness + stallH / 2, z),
        width: stallW,
        height: stallH,
        depth: stallD,
        topColor: color,
        frontColor: color.withValues(alpha: 0.85),
        sideColor: color.withValues(alpha: 0.7),
        strokeColor: Colors.white.withValues(alpha: 0.45),
        strokeWidth: 0.7,
        camera: camera,
      );
      for (final poly in boxes) {
        poly.render(canvas, size, camera);
      }
      final labelPoint = camera.project(Vector3D(x, slabThickness + stallH + 1, z), size);
      final painter = TextPainter(
        text: TextSpan(
          text: spot.number,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(0xFF102027),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, labelPoint - Offset(painter.width / 2, painter.height / 2));
      parkingHits?.add(Parking3DRenderInfo(
        spot: spot,
        hitBounds: Rect.fromCenter(
          center: labelPoint,
          width: 54,
          height: 42,
        ),
      ));
    }
  }
}
