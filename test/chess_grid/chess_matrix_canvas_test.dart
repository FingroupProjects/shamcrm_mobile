import 'package:crm_task_manager/core/theme/app_theme.dart';
import 'package:crm_task_manager/core/theme/theme_extensions.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_matrix_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Apartment _apt(int id, int floor, int pos) => Apartment(
      id: id,
      number: '$id',
      status: ApartmentStatus.values[id % 4],
      type: '',
      rooms: 1 + id % 3,
      totalArea: 40 + id % 30,
      livingArea: 20,
      kitchenArea: 10,
      pricePerSqm: 1000,
      totalPrice: 450000.0 + id * 1000,
      currency: 'USD',
      floor: floor,
      entrance: 1,
      position: pos,
      buildingKey: 'b1',
      buildingName: 'B1',
    );

ChessMatrixScene _scene({int floors = 100, int perFloor = 4}) {
  final labels = <ChessMatrixRowLabel>[];
  final slots = <ChessMatrixSlot>[];
  var id = 1;
  for (var f = floors; f >= 1; f--) {
    labels.add(ChessMatrixRowLabel('$f', 'эт'));
    for (var p = 0; p < perFloor; p++) {
      slots.add(p == 3 && f % 7 == 0
          ? ChessMatrixSlot.empty
          : ChessMatrixSlot.apartment(_apt(id++, f, p), ChessZoomLevel.standard100));
    }
  }
  return ChessMatrixScene(
    zoom: ChessZoomLevel.standard100,
    entranceLabels: const ['Подъезд 1'],
    slotsPerEntrance: perFloor,
    columns: perFloor,
    rowLabels: labels,
    slots: slots,
  );
}

void main() {
  testWidgets('renders 100 floors / 400 apartments and hit-tests taps', (tester) async {
    final theme = AppTheme.light();
    final colors = theme.extension<AppThemeColors>()!;
    final scene = _scene();
    final controller = TransformationController();
    Apartment? tapped;

    final sw = Stopwatch()..start();
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: ChessMatrixCanvas(
          scene: scene,
          transformationController: controller,
          colors: colors,
          onApartmentTap: (a) => tapped = a,
          onApartmentLongPress: (_) {},
          onParkingTap: (_) {},
        ),
      ),
    ));
    sw.stop();
    // ignore: avoid_print
    print('first frame: ${sw.elapsedMilliseconds} ms, scene ${scene.size}');
    expect(tester.takeException(), isNull);

    // Тап в первую ячейку верхнего этажа (100 эт., позиция 0).
    final r = scene.cellRect(0, 0);
    await tester.tapAt(r.center);
    expect(tapped?.floor, 100);
    expect(tapped?.position, 0);

    // Отдаление до минимума — рисуется всё, без исключений.
    controller.value = Matrix4.identity()..scale(0.35);
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Hit-test в зазор между ячейками ничего не находит.
    expect(scene.hitTest(Offset(scene.gridLeft - 1, scene.gridTop + 5)), isNull);
  });
}
