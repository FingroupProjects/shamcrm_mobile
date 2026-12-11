import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Просмотр документа внутри приложения (как в Acrobat / Office):
/// сначала документ открывается, а «Поделиться», «Сохранить» и «Печать»
/// — кнопки сверху, а не сразу системное окно «Поделиться».
///
/// - PDF — листается и масштабируется прямо здесь (PdfPreview из printing).
/// - Картинки — просмотр с масштабированием.
/// - Остальное (Word, Excel…) — карточка файла и «Открыть в приложении».
///
/// «Сохранить» — системный диалог сохранения: на Android выбор папки
/// (Загрузки и т.д.), на iPhone — приложение «Файлы».
class DocumentViewer {
  DocumentViewer._();

  /// Открыть файл с диска.
  static Future<void> openFile(
    BuildContext context, {
    required String path,
    String? fileName,
  }) {
    final name = (fileName == null || fileName.trim().isEmpty)
        ? path.split(Platform.pathSeparator).last
        : fileName.trim();
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => DocumentViewerScreen(path: path, fileName: name),
      ),
    );
  }

  /// Открыть сгенерированный PDF (байты): сохраняем во временную папку,
  /// чтобы «Поделиться» и «Сохранить» работали с настоящим файлом.
  static Future<void> openPdfBytes(
    BuildContext context, {
    required Uint8List bytes,
    required String fileName,
  }) async {
    final name =
        fileName.toLowerCase().endsWith('.pdf') ? fileName : '$fileName.pdf';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    if (!context.mounted) return;
    await openFile(context, path: file.path, fileName: name);
  }
}

enum _DocKind { pdf, image, other }

class DocumentViewerScreen extends StatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.path,
    required this.fileName,
  });

  final String path;
  final String fileName;

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  static const _imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'webp',
    'heic',
    'heif',
  };

  late final String _extension = widget.fileName.contains('.')
      ? widget.fileName.split('.').last.toLowerCase()
      : widget.path.split('.').last.toLowerCase();

  late final _DocKind _kind = _extension == 'pdf'
      ? _DocKind.pdf
      : (_imageExtensions.contains(_extension)
          ? _DocKind.image
          : _DocKind.other);

  Future<Uint8List>? _pdfBytes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_kind == _DocKind.pdf) _pdfBytes = File(widget.path).readAsBytes();
  }

  Future<void> _share() async {
    final box = context.findRenderObject() as RenderBox?;
    await Share.shareXFiles(
      [XFile(widget.path, name: widget.fileName)],
      // iPad: окно «Поделиться» нужно к чему-то привязать
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final saved = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(
          sourceFilePath: widget.path,
          fileName: widget.fileName,
        ),
      );
      if (!mounted) return;
      if (saved != null) {
        showCustomSnackBar(
          context: context,
          message: _t('document_viewer_file_saved', 'Файл сохранён'),
          isSuccess: true,
        );
      }
    } on MissingPluginException {
      // В сборках без нативной части flutter_file_dialog сохраняем через
      // системное окно «Поделиться».
      if (!mounted) return;
      setState(() => _busy = false);
      await _share();
    } catch (_) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: _t('document_viewer_save_failed', 'Не удалось сохранить файл'),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _t(String key, String fallback) =>
      AppLocalizations.of(context)?.translate(key) ?? fallback;

  Future<void> _print() async {
    final bytes = await _pdfBytes;
    if (bytes == null) return;
    await Printing.layoutPdf(
        onLayout: (_) async => bytes, name: widget.fileName);
  }

  Future<void> _openExternal() async {
    final result = await OpenFile.open(widget.path);
    if (!mounted) return;
    if (result.type != ResultType.done) {
      showCustomSnackBar(
        context: context,
        message: result.type == ResultType.noAppToOpen
            ? _t('document_viewer_no_app',
                'Нет приложения, чтобы открыть этот файл')
            : _t('document_viewer_open_failed', 'Не удалось открыть файл'),
        isSuccess: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: colors.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        title: Text(
          widget.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: colors.textPrimary,
          ),
        ),
        actions: [
          if (_kind == _DocKind.pdf)
            IconButton(
              tooltip: _t('document_viewer_print', 'Печать'),
              icon: const Icon(Icons.print_outlined),
              onPressed: _print,
            ),
          IconButton(
            tooltip: _t('save', 'Сохранить'),
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            onPressed: _busy ? null : _save,
          ),
          IconButton(
            tooltip: _t('document_viewer_share', 'Поделиться'),
            icon: Icon(Platform.isIOS ? Icons.ios_share : Icons.share_outlined),
            onPressed: _share,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: switch (_kind) {
        _DocKind.pdf => _buildPdf(colors),
        _DocKind.image => _buildImage(),
        _DocKind.other => _buildOther(colors),
      },
    );
  }

  Widget _buildPdf(dynamic colors) {
    return FutureBuilder<Uint8List>(
      future: _pdfBytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildOther(colors,
              error: _t(
                  'document_viewer_pdf_open_failed', 'Не удалось открыть PDF'));
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _PdfPagesView(
          bytes: bytes,
          background: colors.backgroundPrimary,
          onError: () => _buildOther(colors,
              error: _t(
                  'document_viewer_pdf_open_failed', 'Не удалось открыть PDF')),
        );
      },
    );
  }

  Widget _buildImage() {
    return InteractiveViewer(
      maxScale: 6,
      child: Center(
        child: Image.file(
          File(widget.path),
          errorBuilder: (_, __, ___) => _buildOther(context.appColors),
        ),
      ),
    );
  }

  /// Word, Excel и др.: показать файл и открыть его в установленном
  /// приложении (Office, WPS, Google Документы, «Просмотр» на iPhone).
  Widget _buildOther(dynamic colors, {String? error}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icons/files/$_extension.png',
              width: 96,
              height: 96,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/icons/files/file.png',
                width: 96,
                height: 96,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.fileName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: colors.textPrimary,
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error,
                style: TextStyle(
                    fontFamily: 'Gilroy', color: colors.textSecondary),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(
                    _t('document_viewer_open_in_app', 'Открыть в приложении')),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.buttonPrimaryBg,
                  foregroundColor: colors.buttonPrimaryFg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(_t('save', 'Сохранить')),
                    style: _outlined(colors),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.share_outlined),
                    label: Text(_t('document_viewer_share', 'Поделиться')),
                    style: _outlined(colors),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _outlined(dynamic colors) => OutlinedButton.styleFrom(
        foregroundColor: colors.buttonPrimaryBg,
        side: BorderSide(color: colors.buttonPrimaryBg),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );
}

/// Страницы PDF с нормальным увеличением: щипок двумя пальцами,
/// двойное касание (2.5× в точку касания / обратно), прокрутка пальцем.
/// PdfPreview из printing так не умеет — там зум только двойным касанием
/// и только одной страницы.
class _PdfPagesView extends StatefulWidget {
  const _PdfPagesView({
    required this.bytes,
    required this.background,
    required this.onError,
  });

  final Uint8List bytes;
  final Color background;
  final Widget Function() onError;

  @override
  State<_PdfPagesView> createState() => _PdfPagesViewState();
}

class _PdfPagesViewState extends State<_PdfPagesView> {
  final _controller = TransformationController();
  final List<ui.Image> _pages = [];
  bool _started = false;
  bool _done = false;
  bool _failed = false;
  TapDownDetails? _doubleTap;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final media = MediaQuery.of(context);
    // Ширина страницы в пикселях ≈ ширина экрана × плотность × 1.25
    // (запас для чёткости при увеличении), но не больше 1300 px — память.
    final targetPx =
        (media.size.width * media.devicePixelRatio * 1.25).clamp(600.0, 1300.0);
    final dpi = targetPx / (595 / 72); // 595 pt — ширина A4
    _render(dpi);
  }

  Future<void> _render(double dpi) async {
    try {
      await for (final page in Printing.raster(widget.bytes, dpi: dpi)) {
        final image = await page.toImage();
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() => _pages.add(image));
      }
      if (mounted) setState(() => _done = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onDoubleTap() {
    final scale = _controller.value.getMaxScaleOnAxis();
    if (scale > 1.01) {
      _controller.value = Matrix4.identity();
      return;
    }
    // Точка под пальцем остаётся на месте (учитываем текущую прокрутку)
    final position = _doubleTap?.localPosition ?? Offset.zero;
    final scene = _controller.toScene(position);
    const zoom = 2.5;
    _controller.value = Matrix4.identity()
      ..translateByDouble(
        position.dx - scene.dx * zoom,
        position.dy - scene.dy * zoom,
        0,
        1,
      )
      ..scaleByDouble(zoom, zoom, 1, 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final image in _pages) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed && _pages.isEmpty) return widget.onError();
    if (_pages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return ColoredBox(
      color: widget.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return GestureDetector(
            onDoubleTapDown: (details) => _doubleTap = details,
            onDoubleTap: _onDoubleTap,
            child: InteractiveViewer(
              transformationController: _controller,
              constrained: false,
              minScale: 1,
              maxScale: 5,
              boundaryMargin: EdgeInsets.zero,
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    for (final image in _pages)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: AspectRatio(
                            aspectRatio: image.width / image.height,
                            child: RawImage(image: image, fit: BoxFit.fill),
                          ),
                        ),
                      ),
                    if (!_done)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 24),
                        child: CircularProgressIndicator(),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
