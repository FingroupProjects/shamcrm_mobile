import 'dart:ui';

import 'package:crm_task_manager/core/theme/background/rasterized_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({required Object key, required Size size}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: RasterizedLayer(
            cacheKey: key,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: const ColoredBox(color: Color(0xFF2E9E63)),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('bakes the blurred child into a static image', (tester) async {
    await tester.pumpWidget(_host(key: 1, size: const Size(200, 400)));
    expect(find.byType(ImageFiltered), findsOneWidget); // первый кадр — живой
    await tester.pump();
    await tester.pump();
    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.byType(RawImage), findsOneWidget);

    // Новая тема/пресет — переснимаем.
    await tester.pumpWidget(_host(key: 2, size: const Size(200, 400)));
    expect(find.byType(ImageFiltered), findsOneWidget);
    await tester.pump();
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);

    // Смена размера (клавиатура): остаётся картинка, пересъёмка после паузы.
    await tester.pumpWidget(_host(key: 2, size: const Size(200, 300)));
    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.widget<RawImage>(find.byType(RawImage)).fit, BoxFit.cover);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<RawImage>(find.byType(RawImage)).fit, BoxFit.fill);
    expect(tester.takeException(), isNull);
  });
}
