import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Рисует [child] один раз, снимает его в текстуру и дальше показывает
/// статичную картинку.
///
/// Нужен для тяжёлых, но неподвижных слоёв (фон с blur). Impeller не
/// кэширует растр, поэтому `ImageFiltered`/`Opacity` фона пересчитывались
/// на КАЖДОМ кадре любой анимации на экране — прокрутка нижней панели,
/// списков, переходы. После «запекания» кадр стоит одну отрисовку текстуры.
///
/// Слой пересъёмки:
///  * меняется [cacheKey] (тема, пресет, обои) — переснимаем;
///  * меняется размер (клавиатура, поворот) — показываем старую картинку,
///    растянутую `cover`, и переснимаем после паузы [resizeDebounce].
class RasterizedLayer extends StatefulWidget {
  final Widget child;
  final Object? cacheKey;

  /// Дождаться, пока содержимое готово (например, загрузка обоев).
  final Future<void> Function(BuildContext context)? prepare;

  final Duration resizeDebounce;

  /// Верхний предел плотности снимка (экономия памяти).
  final double maxPixelRatio;

  const RasterizedLayer({
    super.key,
    required this.child,
    this.cacheKey,
    this.prepare,
    this.resizeDebounce = const Duration(milliseconds: 300),
    this.maxPixelRatio = 2.0,
  });

  @override
  State<RasterizedLayer> createState() => _RasterizedLayerState();
}

class _RasterizedLayerState extends State<RasterizedLayer> {
  final GlobalKey _boundaryKey = GlobalKey();

  ui.Image? _image;
  Size? _imageSize;
  Object? _imageKey;

  /// Показать живое дерево (нужно на кадр перед съёмкой).
  bool _live = true;
  int _generation = 0;
  Timer? _resizeTimer;
  Size? _lastSize;

  @override
  void initState() {
    super.initState();
    // prepare() может читать inherited-виджеты — не раньше первого кадра.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startCapture();
    });
  }

  @override
  void didUpdateWidget(covariant RasterizedLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey) {
      // Старый снимок больше не соответствует содержимому.
      _live = true;
      _startCapture();
    }
  }

  @override
  void dispose() {
    _resizeTimer?.cancel();
    _generation++;
    _image?.dispose();
    super.dispose();
  }

  Future<void> _startCapture() async {
    final generation = ++_generation;
    final prepare = widget.prepare;
    if (prepare != null) {
      try {
        await prepare(context);
      } catch (_) {
        // Снимаем то, что есть: хуже не станет.
      }
    }
    if (!mounted || generation != _generation) return;
    if (!_live) setState(() => _live = true);
    _captureAfterFrame(generation, attempt: 0);
  }

  void _captureAfterFrame(int generation, {required int attempt}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _generation) return;
      final ro = _boundaryKey.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary || !ro.hasSize || ro.size.isEmpty) {
        if (attempt < 10) _captureAfterFrame(generation, attempt: attempt + 1);
        return;
      }
      ui.Image image;
      try {
        final dpr = math.min(
          MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0,
          widget.maxPixelRatio,
        );
        image = ro.toImageSync(pixelRatio: dpr);
      } catch (_) {
        // Слой ещё не дорисован в этом кадре — пробуем в следующем.
        if (attempt < 10) {
          _captureAfterFrame(generation, attempt: attempt + 1);
          WidgetsBinding.instance.scheduleFrame();
        }
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
        _imageSize = ro.size;
        _imageKey = widget.cacheKey;
        _live = false;
      });
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _onSize(Size size) {
    if (_lastSize == size) return;
    _lastSize = size;
    if (_image == null || _imageSize == size) {
      _resizeTimer?.cancel();
      return;
    }
    _resizeTimer?.cancel();
    _resizeTimer = Timer(widget.resizeDebounce, () {
      if (mounted && _lastSize != _imageSize) _startCapture();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        _onSize(size);

        final image = _image;
        final canShowImage =
            !_live && image != null && _imageKey == widget.cacheKey;
        if (canShowImage) {
          return RawImage(
            image: image,
            width: size.width,
            height: size.height,
            fit: _imageSize == size ? BoxFit.fill : BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.low,
          );
        }
        return RepaintBoundary(key: _boundaryKey, child: widget.child);
      },
    );
  }
}
