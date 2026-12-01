import 'dart:math' as math;

import 'package:crm_task_manager/core/theme/theme_extensions.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Высокопроизводительная шахматка.
///
/// Вместо сотен виджетов (по 6–10 на ячейку) вся сетка рисуется одним
/// [CustomPainter] прямо на canvas:
///  * рисуются только ячейки, попавшие в видимую область (culling);
///  * текст раскладывается один раз и кэшируется ([TextPainter] cache);
///  * при pan/zoom не происходит ни одного rebuild — только repaint
///    одного слоя, поэтому 100+ этажей и тысячи квартир крутятся на 120 Гц;
///  * тапы определяются математически по координате (O(1)), без
///    сотен GestureDetector в арене жестов.

// ─────────────────────────────────────────────────────────────────────────────
// Scene (данные, готовые к отрисовке)
// ─────────────────────────────────────────────────────────────────────────────

enum ChessSlotKind { apartment, parking, ghost, empty }

/// Подписи единиц в ячейках на языке пользователя (у сцены нет context).
class ChessUnits {
  final String million;
  final String thousand;
  final String roomsShort;
  final String sqm;

  const ChessUnits({
    this.million = 'млн',
    this.thousand = 'тыс',
    this.roomsShort = 'к',
    this.sqm = 'м²',
  });

  static const ru = ChessUnits();
}

class ChessMatrixSlot {
  final ChessSlotKind kind;
  final Apartment? apartment;
  final ParkingSpot? parking;
  final String title;
  final String subtitle;
  final String price;
  final Color statusColor;
  final Color bgColor;

  const ChessMatrixSlot._({
    required this.kind,
    this.apartment,
    this.parking,
    this.title = '',
    this.subtitle = '',
    this.price = '',
    this.statusColor = const Color(0x00000000),
    this.bgColor = const Color(0x00000000),
  });

  static const empty = ChessMatrixSlot._(kind: ChessSlotKind.empty);

  factory ChessMatrixSlot.apartment(
    Apartment apt,
    ChessZoomLevel zoom, [
    ChessUnits units = ChessUnits.ru,
  ]) {
    final m2 = units.sqm;
    final rooms = apt.rooms > 0 ? '${apt.rooms}${units.roomsShort}' : '';
    final hasArea = apt.totalArea > 0;
    final String subtitle;
    switch (zoom) {
      case ChessZoomLevel.large125:
        subtitle = hasArea ? '${apt.totalArea.toStringAsFixed(1)} $m2' : '—';
        break;
      case ChessZoomLevel.compact75:
        final area = hasArea ? '${apt.totalArea.toStringAsFixed(0)}$m2' : '—';
        subtitle = rooms.isEmpty ? area : '$rooms · $area';
        break;
      default:
        final area = hasArea ? '${apt.totalArea.toStringAsFixed(0)} $m2' : '—';
        subtitle = rooms.isEmpty ? area : '$rooms · $area';
    }
    return ChessMatrixSlot._(
      kind: ChessSlotKind.apartment,
      apartment: apt,
      title: zoom == ChessZoomLevel.micro50
          ? chessDisplayNumber(apt)
          : '№${chessDisplayNumber(apt)}',
      subtitle: subtitle,
      price: apt.totalPrice > 0 ? chessFormatPrice(apt.totalPrice, units) : '—',
      statusColor: apt.status.color,
      bgColor: apt.status.bgColor,
    );
  }

  factory ChessMatrixSlot.parking(ParkingSpot spot, [ChessUnits units = ChessUnits.ru]) {
    return ChessMatrixSlot._(
      kind: ChessSlotKind.parking,
      parking: spot,
      title: '№${spot.number}',
      subtitle: spot.area > 0 ? '${spot.area.toStringAsFixed(0)} ${units.sqm}' : spot.type,
      price: spot.price > 0 ? chessFormatPrice(spot.price, units) : '',
      statusColor: spot.status.color,
      bgColor: spot.status.bgColor,
    );
  }

  factory ChessMatrixSlot.ghost(Apartment apt) {
    return ChessMatrixSlot._(
      kind: ChessSlotKind.ghost,
      apartment: apt,
      title: '№${apt.number}',
    );
  }
}

class ChessMatrixRowLabel {
  final String main;
  final String sub;
  final bool isParking;

  const ChessMatrixRowLabel(this.main, this.sub, {this.isParking = false});
}

/// Геометрия и содержимое шахматки. Строится за O(N) один раз на build,
/// при жестах не пересоздаётся.
class ChessMatrixScene {
  final ChessZoomLevel zoom;
  final List<String> entranceLabels;
  final int slotsPerEntrance;
  final int columns;
  final List<ChessMatrixRowLabel> rowLabels;

  /// Плоский массив rows × columns.
  final List<ChessMatrixSlot> slots;

  // Геометрия (повторяет прежнюю вёрстку на виджетах один в один).
  static const double padH = 10;
  static const double padV = 12;
  static const double rowGap = 4;
  static const double floorColGap = 4;

  late final double cellW = zoom.cellWidth;
  late final double cellH = zoom.cellHeight;
  late final double margin = zoom == ChessZoomLevel.micro50 ? 2.0 : 3.0;
  late final double floorW = zoom.floorWidth;
  late final double headerH = zoom.headerHeight;
  late final double pitchX = cellW + margin * 2;
  late final double pitchY = cellH + margin * 2 + rowGap;
  late final double floorColW = 2 + floorW + 6;
  late final double gridLeft = padH + floorColW;
  late final double gridTop = padV + headerH;
  late final double gridW = columns * pitchX;
  late final double rightFloorColLeft = gridLeft + gridW + floorColGap;
  late final Size size = Size(
    rightFloorColLeft + floorColW + padH,
    gridTop + rows * pitchY + padV,
  );

  int get rows => rowLabels.length;

  ChessMatrixScene({
    required this.zoom,
    required this.entranceLabels,
    required this.slotsPerEntrance,
    required this.columns,
    required this.rowLabels,
    required this.slots,
  }) : assert(slots.length == rowLabels.length * columns);

  ChessMatrixSlot slotAt(int row, int col) => slots[row * columns + col];

  Rect cellRect(int row, int col) => Rect.fromLTWH(
        gridLeft + col * pitchX + margin,
        gridTop + row * pitchY + margin,
        cellW,
        cellH,
      );

  /// Ячейка под точкой (в координатах контента) или null.
  ChessMatrixSlot? hitTest(Offset p) {
    final col = ((p.dx - gridLeft) / pitchX).floor();
    final row = ((p.dy - gridTop) / pitchY).floor();
    if (col < 0 || col >= columns || row < 0 || row >= rows) return null;
    if (!cellRect(row, col).inflate(margin).contains(p)) return null;
    return slotAt(row, col);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

final Expando<String> _displayNumberCache = Expando<String>('chessDisplayNumber');

/// [Apartment.displayNumber] гоняет ~6 RegExp — кэшируем на экземпляр.
String chessDisplayNumber(Apartment apt) =>
    _displayNumberCache[apt] ??= apt.displayNumber;

String chessFormatPrice(double price, [ChessUnits units = ChessUnits.ru]) {
  if (price >= 1e6) return '${(price / 1e6).toStringAsFixed(1)} ${units.million}';
  if (price >= 1e3) return '${(price / 1e3).toStringAsFixed(0)} ${units.thousand}';
  return price.toStringAsFixed(0);
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget
// ─────────────────────────────────────────────────────────────────────────────

class ChessMatrixCanvas extends StatefulWidget {
  final ChessMatrixScene scene;
  final TransformationController transformationController;
  final AppThemeColors colors;
  final ValueChanged<Apartment> onApartmentTap;
  final ValueChanged<Apartment> onApartmentLongPress;
  final ValueChanged<ParkingSpot> onParkingTap;
  final double minScale;
  final double maxScale;

  const ChessMatrixCanvas({
    super.key,
    required this.scene,
    required this.transformationController,
    required this.colors,
    required this.onApartmentTap,
    required this.onApartmentLongPress,
    required this.onParkingTap,
    this.minScale = 0.35,
    this.maxScale = 2.5,
  });

  @override
  State<ChessMatrixCanvas> createState() => _ChessMatrixCanvasState();
}

class _ChessMatrixCanvasState extends State<ChessMatrixCanvas> {
  final _ChessTextCache _textCache = _ChessTextCache();

  @override
  void didUpdateWidget(covariant ChessMatrixCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.colors != widget.colors ||
        oldWidget.scene.zoom != widget.scene.zoom) {
      _textCache.clear();
    }
  }

  @override
  void dispose() {
    _textCache.clear();
    super.dispose();
  }

  void _handleTap(TapUpDetails d) {
    final slot = widget.scene.hitTest(d.localPosition);
    if (slot == null) return;
    switch (slot.kind) {
      case ChessSlotKind.apartment:
        HapticFeedback.lightImpact();
        widget.onApartmentTap(slot.apartment!);
        break;
      case ChessSlotKind.parking:
        widget.onParkingTap(slot.parking!);
        break;
      case ChessSlotKind.ghost:
      case ChessSlotKind.empty:
        break;
    }
  }

  void _handleLongPress(LongPressStartDetails d) {
    final slot = widget.scene.hitTest(d.localPosition);
    if (slot?.kind != ChessSlotKind.apartment) return;
    HapticFeedback.mediumImpact();
    widget.onApartmentLongPress(slot!.apartment!);
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    _textCache.textScaler = textScaler;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        return InteractiveViewer(
          transformationController: widget.transformationController,
          minScale: widget.minScale,
          maxScale: widget.maxScale,
          boundaryMargin: const EdgeInsets.all(80),
          constrained: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _handleTap,
            onLongPressStart: _handleLongPress,
            child: RepaintBoundary(
              child: CustomPaint(
                size: widget.scene.size,
                isComplex: true,
                willChange: true,
                painter: _ChessMatrixPainter(
                  scene: widget.scene,
                  colors: widget.colors,
                  transform: widget.transformationController,
                  viewport: viewport,
                  text: _textCache,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Text cache
// ─────────────────────────────────────────────────────────────────────────────

class _ChessTextCache {
  final Map<String, TextPainter> _cache = <String, TextPainter>{};
  TextScaler _textScaler = TextScaler.noScaling;

  set textScaler(TextScaler value) {
    if (value != _textScaler) {
      _textScaler = value;
      clear();
    }
  }

  /// [styleKey] должен однозначно описывать [style] (включая цвет).
  TextPainter get(String text, String styleKey, TextStyle style, double maxWidth) {
    final key = '$styleKey|${maxWidth.toStringAsFixed(1)}|$text';
    final cached = _cache[key];
    if (cached != null) return cached;
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
      textScaler: _textScaler,
    )..layout(maxWidth: math.max(0, maxWidth));
    // Защита от бесконечного роста при очень больших ЖК.
    if (_cache.length > 20000) clear();
    _cache[key] = tp;
    return tp;
  }

  void clear() {
    for (final tp in _cache.values) {
      tp.dispose();
    }
    _cache.clear();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Painter
// ─────────────────────────────────────────────────────────────────────────────

class _ChessMatrixPainter extends CustomPainter {
  final ChessMatrixScene scene;
  final AppThemeColors colors;
  final TransformationController transform;
  final Size viewport;
  final _ChessTextCache text;

  _ChessMatrixPainter({
    required this.scene,
    required this.colors,
    required this.transform,
    required this.viewport,
    required this.text,
  }) : super(repaint: transform);

  final Paint _fill = Paint()..style = PaintingStyle.fill;
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;

  static const Color _parkingBlue = Color(0xFF1D9BF0);

  @override
  void paint(Canvas canvas, Size size) {
    final matrix = transform.value;
    final scale = matrix.getMaxScaleOnAxis();
    final inverse = Matrix4.tryInvert(matrix);
    final visible = (inverse == null
            ? Offset.zero & size
            : MatrixUtils.transformRect(inverse, Offset.zero & viewport))
        .inflate(scene.pitchX);

    // Level of detail: при сильном отдалении мелкий текст всё равно
    // нечитаем — не тратим на него кадр.
    final lod = scale < 0.42 ? 0 : (scale < 0.65 ? 1 : 2);

    final s = scene;
    final firstRow = math.max(0, ((visible.top - s.gridTop) / s.pitchY).floor());
    final lastRow = math.min(s.rows - 1, ((visible.bottom - s.gridTop) / s.pitchY).ceil());
    final firstCol = math.max(0, ((visible.left - s.gridLeft) / s.pitchX).floor());
    final lastCol = math.min(s.columns - 1, ((visible.right - s.gridLeft) / s.pitchX).ceil());

    // Заголовки подъездов
    if (visible.top < s.gridTop) {
      _paintEntranceHeaders(canvas, visible, lod);
    }

    if (firstRow > lastRow) return;

    // Ярлыки этажей слева и справа
    final leftX = ChessMatrixScene.padH + 2;
    final rightX = s.rightFloorColLeft + 2;
    final paintLeft = visible.left < leftX + s.floorW;
    final paintRight = visible.right > rightX;
    for (int r = firstRow; r <= lastRow; r++) {
      final y = s.gridTop + r * s.pitchY + s.margin;
      if (paintLeft) _paintRowLabel(canvas, Rect.fromLTWH(leftX, y, s.floorW, s.cellH), s.rowLabels[r], lod);
      if (paintRight) _paintRowLabel(canvas, Rect.fromLTWH(rightX, y, s.floorW, s.cellH), s.rowLabels[r], lod);
    }

    // Ячейки
    if (firstCol > lastCol) return;
    for (int r = firstRow; r <= lastRow; r++) {
      for (int c = firstCol; c <= lastCol; c++) {
        final slot = s.slotAt(r, c);
        final rect = s.cellRect(r, c);
        switch (slot.kind) {
          case ChessSlotKind.apartment:
          case ChessSlotKind.parking:
            _paintCell(canvas, rect, slot, lod);
            break;
          case ChessSlotKind.ghost:
            _paintGhost(canvas, rect, slot, lod);
            break;
          case ChessSlotKind.empty:
            _paintEmpty(canvas, rect);
            break;
        }
      }
    }
  }

  // ── primitives ────────────────────────────────────────────────────────────

  void _box(Canvas canvas, Rect rect, double radius, Color fill,
      {Color? border, double borderWidth = 1}) {
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    _fill.color = fill;
    canvas.drawRRect(rrect, _fill);
    if (border != null && border.a > 0) {
      // Border.all рисуется внутрь коробки.
      _stroke
        ..color = border
        ..strokeWidth = borderWidth;
      canvas.drawRRect(rrect.deflate(borderWidth / 2), _stroke);
    }
  }

  void _dot(Canvas canvas, Offset center, double d, Color color) {
    _fill.color = color;
    canvas.drawCircle(center, d / 2, _fill);
  }

  TextStyle _style(String family, FontWeight w, double size, Color color, double? height) =>
      TextStyle(fontFamily: family, fontWeight: w, fontSize: size, color: color, height: height);

  // ── cells ─────────────────────────────────────────────────────────────────

  void _paintEmpty(Canvas canvas, Rect rect) {
    _box(canvas, rect, scene.zoom == ChessZoomLevel.micro50 ? 8 : 12,
        colors.surfaceElevated.withValues(alpha: 0.12));
  }

  void _paintGhost(Canvas canvas, Rect rect, ChessMatrixSlot slot, int lod) {
    final isMicro = scene.zoom == ChessZoomLevel.micro50;
    _box(canvas, rect, isMicro ? 8 : 12,
        colors.surfaceElevated.withValues(alpha: 0.22),
        border: colors.borderSubtle.withValues(alpha: 0.18));
    if (lod == 0) return;
    final color = colors.textSecondary.withValues(alpha: 0.35);
    final tp = text.get(slot.title, 'ghost${color.toARGB32()}',
        _style('Gilroy', FontWeight.w400, isMicro ? 9.5 : 11, color, null), rect.width);
    tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintCell(Canvas canvas, Rect rect, ChessMatrixSlot slot, int lod) {
    final zoom = scene.zoom;
    final isMicro = zoom == ChessZoomLevel.micro50;
    final isParking = slot.kind == ChessSlotKind.parking;
    final status = slot.statusColor;

    _box(canvas, rect, isMicro ? 8 : 11, slot.bgColor,
        border: status.withValues(alpha: 0.55), borderWidth: 1.2);

    final pad = isMicro ? 2.0 : 5.0;
    final inner = rect.deflate(pad);

    if (lod == 0) {
      _dot(canvas, inner.center, isMicro ? 5.5 : 7, status);
      return;
    }

    // Микро-режим квартиры: номер + точка по центру
    if (isMicro && !isParking) {
      final tp = text.get(slot.title, 'mNum',
          _style('Gilroy', FontWeight.w700, 11.5, colors.textPrimary, 1.0), inner.width);
      const dot = 5.5;
      final total = tp.height + 3 + dot;
      final top = inner.center.dy - total / 2;
      tp.paint(canvas, Offset(inner.center.dx - tp.width / 2, top));
      _dot(canvas, Offset(inner.center.dx, top + tp.height + 3 + dot / 2), dot, status);
      return;
    }

    final m = _metrics(zoom, isParking);

    // Строка 1: точка + номер (по центру)
    final numTp = text.get(slot.title, 'num${zoom.index}$isParking',
        _style('Gilroy', m.numWeight, m.numSize, colors.textPrimary, 1.1),
        inner.width - m.dot - m.dotGap);
    final row1H = math.max(m.dot, numTp.height);

    TextPainter? subTp;
    TextPainter? priceTp;
    if (lod == 2) {
      if (slot.subtitle.isNotEmpty) {
        subTp = text.get(slot.subtitle, 'sub${zoom.index}$isParking',
            _style('Golos', m.subWeight, m.subSize, colors.textSecondary, 1.1), inner.width);
      }
      if (slot.price.isNotEmpty && m.showPrice) {
        priceTp = text.get(slot.price, 'price${zoom.index}$isParking${status.toARGB32()}',
            _style('Gilroy', m.priceWeight, m.subSize, status, 1.1), inner.width);
      }
    }

    // Column(mainAxisAlignment: spaceBetween)
    final double row1Top;
    if (subTp == null && priceTp == null) {
      row1Top = inner.center.dy - row1H / 2;
    } else {
      row1Top = inner.top;
    }

    final rowW = m.dot + m.dotGap + numTp.width;
    final rowLeft = inner.center.dx - rowW / 2;
    _dot(canvas, Offset(rowLeft + m.dot / 2, row1Top + row1H / 2), m.dot, status);
    numTp.paint(canvas, Offset(rowLeft + m.dot + m.dotGap, row1Top + (row1H - numTp.height) / 2));

    if (subTp != null && priceTp != null) {
      final gap = (inner.height - row1H - subTp.height - priceTp.height) / 2;
      subTp.paint(canvas, Offset(inner.center.dx - subTp.width / 2, inner.top + row1H + gap));
      priceTp.paint(canvas, Offset(inner.center.dx - priceTp.width / 2, inner.bottom - priceTp.height));
    } else {
      final last = subTp ?? priceTp;
      last?.paint(canvas, Offset(inner.center.dx - last.width / 2, inner.bottom - last.height));
    }
  }

  _CellMetrics _metrics(ChessZoomLevel zoom, bool isParking) {
    if (isParking) {
      final micro = zoom == ChessZoomLevel.micro50;
      return _CellMetrics(
        dot: 6, dotGap: 4,
        numSize: micro ? 11.5 : 13.5, numWeight: FontWeight.w700,
        subSize: micro ? 9 : 11, subWeight: FontWeight.w500,
        priceWeight: FontWeight.w700, showPrice: true,
      );
    }
    switch (zoom) {
      case ChessZoomLevel.compact75:
        return const _CellMetrics(
          dot: 5, dotGap: 3,
          numSize: 12, numWeight: FontWeight.w700,
          subSize: 10, subWeight: FontWeight.w600,
          priceWeight: FontWeight.w700, showPrice: false,
        );
      case ChessZoomLevel.large125:
        return const _CellMetrics(
          dot: 7, dotGap: 5,
          numSize: 15, numWeight: FontWeight.w800,
          subSize: 12.5, subWeight: FontWeight.w600,
          priceWeight: FontWeight.w800, showPrice: true,
        );
      case ChessZoomLevel.micro50:
      case ChessZoomLevel.standard100:
        return const _CellMetrics(
          dot: 6, dotGap: 4,
          numSize: 13.5, numWeight: FontWeight.w700,
          subSize: 11, subWeight: FontWeight.w500,
          priceWeight: FontWeight.w700, showPrice: true,
        );
    }
  }

  // ── labels ────────────────────────────────────────────────────────────────

  void _paintRowLabel(Canvas canvas, Rect rect, ChessMatrixRowLabel label, int lod) {
    if (label.isParking) {
      _box(canvas, rect, 10, colors.buttonPrimaryBg.withValues(alpha: 0.12),
          border: colors.buttonPrimaryBg.withValues(alpha: 0.35));
    } else {
      _box(canvas, rect, 10, colors.surfaceElevated.withValues(alpha: 0.85),
          border: colors.borderSubtle.withValues(alpha: 0.5));
    }
    if (lod == 0) return;
    final mainColor = label.isParking ? _parkingBlue : colors.textPrimary;
    final subColor = label.isParking ? _parkingBlue : colors.textSecondary;
    final mainTp = text.get(label.main, 'rowMain${label.isParking}',
        _style('Gilroy', FontWeight.w800, 15, mainColor, null), rect.width);
    final subTp = text.get(label.sub, 'rowSub${label.isParking}',
        _style('Golos', FontWeight.w400, 9.5, subColor, null), rect.width);
    final top = rect.center.dy - (mainTp.height + subTp.height) / 2;
    mainTp.paint(canvas, Offset(rect.center.dx - mainTp.width / 2, top));
    subTp.paint(canvas, Offset(rect.center.dx - subTp.width / 2, top + mainTp.height));
  }

  void _paintEntranceHeaders(Canvas canvas, Rect visible, int lod) {
    final s = scene;
    final blockW = s.slotsPerEntrance * s.pitchX;
    final area = Rect.fromLTWH(0, ChessMatrixScene.padV, 0, s.headerH - 6);
    for (int i = 0; i < s.entranceLabels.length; i++) {
      final left = s.gridLeft + i * blockW;
      if (left > visible.right || left + blockW < visible.left) continue;
      final tp = text.get(s.entranceLabels[i], 'entrance',
          _style('Gilroy', FontWeight.w700, 12, colors.textPrimary, null), blockW - 24);
      final pill = Rect.fromCenter(
        center: Offset(left + blockW / 2, area.center.dy),
        width: tp.width + 24,
        height: tp.height + 6,
      );
      _box(canvas, pill, 7, colors.surfaceElevated,
          border: colors.borderSubtle.withValues(alpha: 0.5));
      if (lod > 0) tp.paint(canvas, pill.center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _ChessMatrixPainter old) =>
      old.scene != scene ||
      old.colors != colors ||
      old.viewport != viewport ||
      old.transform != transform;
}

class _CellMetrics {
  final double dot;
  final double dotGap;
  final double numSize;
  final FontWeight numWeight;
  final double subSize;
  final FontWeight subWeight;
  final FontWeight priceWeight;
  final bool showPrice;

  const _CellMetrics({
    required this.dot,
    required this.dotGap,
    required this.numSize,
    required this.numWeight,
    required this.subSize,
    required this.subWeight,
    required this.priceWeight,
    required this.showPrice,
  });
}
