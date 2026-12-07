import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/common/file_helper.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

/// Единый вид прикрепления файлов во всём приложении — как в «Новой задаче»:
/// плитка 100×120 с большой иконкой файла и подписью «Загрузить файл».
///
/// Размеры и цвета держим здесь, чтобы формы не расходились.
class FileTileStyle {
  FileTileStyle._();

  static const double width = 100;
  static const double listHeight = 120;
  static const double radius = 18;
  static const double addIconSize = 54;
  static const double gap = 16;
}

/// Плитка «Загрузить файл». onTap может быть null, если нажатие
/// обрабатывает внешний GestureDetector. enabled: false — плитка приглушена.
class AddFileTile extends StatelessWidget {
  const AddFileTile({super.key, this.onTap, this.enabled = true});

  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cardColor = colors.fieldBg;
    final textColor = colors.textPrimary;
    final iconAsset =
        ThemeData.estimateBrightnessForColor(cardColor) == Brightness.dark
            ? 'assets/icons/files/add_for_dark.png'
            : 'assets/icons/files/add.png';

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          width: FileTileStyle.width,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(FileTileStyle.radius),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ColorFiltered(
                colorFilter: ColorFilter.mode(textColor, BlendMode.srcIn),
                child: Image.asset(
                  iconAsset,
                  width: FileTileStyle.addIconSize,
                  height: FileTileStyle.addIconSize,
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  AppLocalizations.of(context)?.translate('add_file') ??
                      'Загрузить файл',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: 'Gilroy',
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Плитка выбранного файла с крестиком удаления (как в «Новой задаче»).
class PickedFileTile extends StatelessWidget {
  const PickedFileTile({
    super.key,
    required this.files,
    required this.index,
    this.onRemove,
    this.onTap,
  });

  final List<FileHelper> files;
  final int index;
  final VoidCallback? onRemove;

  /// Нажатие на плитку (например, открыть уже прикреплённый файл).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textColor = colors.textPrimary;
    final name = files[index].name;
    final extension = name.split('.').last.toLowerCase();

    return Stack(
      children: [
        GestureDetector(
         onTap: onTap,
         child: Container(
          width: FileTileStyle.width,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: colors.fieldBg,
            borderRadius: BorderRadius.circular(FileTileStyle.radius),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Center(child: buildFileIcon(files, name, extension)),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: 'Gilroy',
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
         ),
        ),
        if (onRemove != null)
          Positioned(
            right: -2,
            top: -6,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colors.surfacePrimary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: colors.shadow.withValues(alpha: 0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(Icons.close, size: 16, color: textColor),
              ),
            ),
          ),
      ],
    );
  }
}

/// Готовый блок «Файл»: заголовок + горизонтальный ряд плиток.
class AttachFilesField extends StatelessWidget {
  const AttachFilesField({
    super.key,
    required this.files,
    required this.onAdd,
    required this.onRemove,
    this.label,
    this.enabled = true,
    this.onTapFile,
    this.canRemove,
  });

  final List<FileHelper> files;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final String? label;
  final bool enabled;

  /// Нажатие на файл (открыть). null — файлы не нажимаются.
  final ValueChanged<int>? onTapFile;

  /// Можно ли удалить файл по индексу. null — можно удалить любой.
  final bool Function(int index)? canRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label ??
              AppLocalizations.of(context)?.translate('file') ??
              'Файл',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            fontFamily: 'Gilroy',
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: FileTileStyle.listHeight,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: files.length + 1,
            itemBuilder: (context, index) {
              if (index == files.length) {
                return Padding(
                  padding: const EdgeInsets.only(right: FileTileStyle.gap),
                  child: AddFileTile(onTap: onAdd, enabled: enabled),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(right: FileTileStyle.gap),
                child: PickedFileTile(
                  files: files,
                  index: index,
                  onTap: onTapFile == null ? null : () => onTapFile!(index),
                  onRemove: enabled && (canRemove?.call(index) ?? true)
                      ? () => onRemove(index)
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
