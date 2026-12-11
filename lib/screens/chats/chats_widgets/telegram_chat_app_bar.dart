import 'dart:ui';

import 'package:crm_task_manager/bloc/chat_dialog/chat_dialog_cubit.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/chat/chat_dialog.dart';
import 'package:crm_task_manager/screens/chats/chat_appearance.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/hold_to_read_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Telegram-style AppBar with frosted glass effect.
///
/// Layout: [back] | [avatar] | [name + status] | [search | phone | video]
///
/// Each action item sits in its own column with subtle dividers, like Telegram.
class TelegramChatAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  static const double _kOrbSize = 52;
  static const double _kCapsuleRadius = 26;

  final String name;
  final String avatar;
  final bool isGroupChat;
  final bool isSearching;
  final bool isSupportChat;
  final ChatAppearanceData? appearance;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final VoidCallback onBack;
  final VoidCallback? onAppearanceTap;
  final VoidCallback? onProfileTap;
  final VoidCallback onSearchToggle;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onPhoneTap;

  /// «Закрыть диалог» под именем, как на вебе. null — функция не нужна.
  final ChatDialogCubit? dialogCubit;
  final VoidCallback? onCloseDialogTap;

  const TelegramChatAppBar({
    super.key,
    required this.name,
    required this.avatar,
    this.isGroupChat = false,
    this.isSearching = false,
    this.isSupportChat = false,
    this.appearance,
    this.searchController,
    this.searchFocusNode,
    required this.onBack,
    this.onAppearanceTap,
    this.onProfileTap,
    required this.onSearchToggle,
    this.onSearchChanged,
    this.onPhoneTap,
    this.dialogCubit,
    this.onCloseDialogTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 14);

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final chatAppearance = appearance ?? ChatAppearanceData.defaults();
    final showPhoneAction =
        !isSearching && onPhoneTap != null && !isSupportChat;
    final showAppearanceAction = !isSearching && onAppearanceTap != null;
    final actionCount =
        1 + (showAppearanceAction ? 1 : 0) + (showPhoneAction ? 1 : 0);
    final actionWidth =
        isSearching ? _kOrbSize : (_kOrbSize * actionCount) + (actionCount - 1);

    return SizedBox(
      height: kToolbarHeight + 14 + topPadding,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, topPadding + 6, 10, 8),
        child: SizedBox(
          height: _kOrbSize,
          child: Row(
            children: [
              _buildGlassCapsule(
                context: context,
                appearance: chatAppearance,
                width: _kOrbSize,
                height: _kOrbSize,
                padding: EdgeInsets.zero,
                child: IconButton(
                  splashRadius: 22,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 24,
                    color: context.appColors.iconPrimary,
                  ),
                  onPressed: onBack,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildGlassCapsule(
                  context: context,
                  appearance: chatAppearance,
                  // Высота как у соседних капсул; без вертикального отступа
                  // нажатия доходят до самого края (профиль и «Закрыть диалог»).
                  height: _kOrbSize,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: isSearching ? null : onProfileTap,
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.appColors.borderSubtle
                                  .withValues(alpha: 0.28),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: context.appColors.shadow
                                    .withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: _buildAvatarWidget(context),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: isSearching
                              ? TextField(
                                  controller: searchController,
                                  focusNode: searchFocusNode,
                                  onChanged: onSearchChanged,
                                  autofocus: false,
                                  cursorColor:
                                      context.appColors.buttonPrimaryBg,
                                  style: context.appTextStyles.bodyMd.copyWith(
                                    color: context.appColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: AppLocalizations.of(context)
                                            ?.translate('search') ??
                                        'Поиск',
                                    hintStyle:
                                        context.appTextStyles.bodyMd.copyWith(
                                      color: context.appColors.textSecondary
                                          .withValues(alpha: 0.8),
                                    ),
                                    filled: false,
                                    fillColor: Colors.transparent,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                )
                              : _buildTitleWithDialogStatus(
                                  context,
                                  HoldToReadText(
                                    text: name,
                                    style:
                                        context.appTextStyles.bodyLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: context.appColors.textPrimary,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _buildGlassCapsule(
                context: context,
                appearance: chatAppearance,
                width: actionWidth,
                height: _kOrbSize,
                padding: EdgeInsets.zero,
                child: Row(
                  children: [
                    Expanded(
                      child: IconButton(
                        splashRadius: 22,
                        icon: Icon(
                          isSearching
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          size: 22,
                          color: context.appColors.iconPrimary,
                        ),
                        onPressed: onSearchToggle,
                      ),
                    ),
                    if (showAppearanceAction) ...[
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        color: context.appColors.borderSubtle
                            .withValues(alpha: 0.26),
                      ),
                      Expanded(
                        child: IconButton(
                          splashRadius: 22,
                          tooltip: AppLocalizations.of(context)!
                              .translate('chat_appearance'),
                          icon: Icon(
                            Icons.palette_outlined,
                            size: 21,
                            color: chatAppearance.accentColor(context),
                          ),
                          onPressed: onAppearanceTap,
                        ),
                      ),
                    ],
                    if (showPhoneAction) ...[
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        color: context.appColors.borderSubtle
                            .withValues(alpha: 0.26),
                      ),
                      Expanded(
                        child: IconButton(
                          splashRadius: 22,
                          icon: Icon(
                            Icons.phone_rounded,
                            size: 21,
                            color: context.appColors.buttonPrimaryBg,
                          ),
                          onPressed: onPhoneTap,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Имя и под ним статус диалога: зелёная кнопка «✓ Закрыть диалог»
  /// для открытого и серая плашка «Диалог закрыт» для закрытого.
  Widget _buildTitleWithDialogStatus(BuildContext context, Widget title) {
    final cubit = dialogCubit;
    final plainTitle = Align(alignment: Alignment.centerLeft, child: title);
    if (cubit == null || isSupportChat) return plainTitle;

    return BlocBuilder<ChatDialogCubit, ChatDialogState>(
      bloc: cubit,
      builder: (context, dialogState) {
        final Widget? badge;
        if (!dialogState.isFeatureEnabled) {
          badge = null;
        } else if (dialogState.canClose || dialogState.isClosing) {
          badge = _buildCloseDialogButton(context, dialogState.isClosing);
        } else if (dialogState.status == ChatDialogStatus.closed) {
          badge = _buildDialogClosedBadge(context);
        } else {
          badge = null;
        }
        if (badge == null) return plainTitle;

        // Кнопка маленькая, а нажимается вся нижняя строка капсулы:
        // от кнопки до правого края и на всю высоту строки.
        // Аватар и имя по-прежнему открывают профиль.
        final canTapClose = dialogState.canClose && !dialogState.isClosing;
        final badgeRow = Align(alignment: Alignment.centerLeft, child: badge);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Align(alignment: Alignment.bottomLeft, child: title),
            ),
            Expanded(
              child: canTapClose
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onCloseDialogTap,
                      child: badgeRow,
                    )
                  : dialogState.isClosing
                      // Пока идёт запрос — строка не уходит в профиль.
                      ? AbsorbPointer(child: badgeRow)
                      : badgeRow,
            ),
          ],
        );
      },
    );
  }

  Widget _buildCloseDialogButton(BuildContext context, bool isClosing) {
    // Зелёный как на вебе. appColors.success зависит от палитры
    // (в некоторых темах он розовый), поэтому цвет фиксированный.
    final green = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF34D399)
        : const Color(0xFF16A34A);
    final label =
        AppLocalizations.of(context)?.translate('chat_close_dialog') ??
            'Закрыть диалог';
    return _buildDialogPill(
      context,
      color: green,
      background: green.withValues(alpha: 0.10),
      onTap: isClosing ? null : onCloseDialogTap,
      leading: isClosing
          ? SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(strokeWidth: 1.5, color: green),
            )
          : Icon(Icons.check_rounded, size: 12, color: green),
      label: label,
    );
  }

  Widget _buildDialogClosedBadge(BuildContext context) {
    final grey = context.appColors.textSecondary;
    final label =
        AppLocalizations.of(context)?.translate('chat_dialog_event_closed') ??
            'Диалог закрыт';
    return _buildDialogPill(
      context,
      color: grey,
      background: grey.withValues(alpha: 0.10),
      label: label,
    );
  }

  Widget _buildDialogPill(
    BuildContext context, {
    required Color color,
    required Color background,
    required String label,
    Widget? leading,
    VoidCallback? onTap,
  }) {
    return Semantics(
      button: onTap != null,
      label: label,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: color.withValues(alpha: 0.55)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading, const SizedBox(width: 4)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCapsule({
    required BuildContext context,
    ChatAppearanceData? appearance,
    double? width,
    double? height,
    required Widget child,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
  }) {
    final resolvedAppearance = appearance ?? ChatAppearanceData.defaults();
    final blurSigma = resolvedAppearance.chromeBlurSigma();

    return ClipRRect(
      borderRadius: BorderRadius.circular(_kCapsuleRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: SizedBox(
          width: width,
          height: height,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: resolvedAppearance.chromeSurfaceColor(context),
              borderRadius: BorderRadius.circular(_kCapsuleRadius),
              border: Border.all(
                color: context.appColors.borderSubtle.withValues(alpha: 0.28),
              ),
              boxShadow: [
                BoxShadow(
                  color: context.appColors.shadow.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarWidget(BuildContext context) {
    Widget? avatarWidget;

    if (avatar.contains('<svg')) {
      avatarWidget = null;
    } else if (avatar.startsWith('http://') || avatar.startsWith('https://')) {
      avatarWidget = ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Image.network(
          avatar,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const SizedBox(
            width: 42,
            height: 42,
          ),
        ),
      );
    } else if (avatar.startsWith('assets/')) {
      avatarWidget = ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Image.asset(
          avatar,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const SizedBox(
            width: 42,
            height: 42,
          ),
        ),
      );
    }

    if (avatarWidget != null) {
      return avatarWidget;
    }

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.appColors.buttonPrimaryBg.withValues(alpha: 0.25),
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: context.appTextStyles.titleMd.copyWith(
            color: context.appColors.buttonPrimaryBg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
