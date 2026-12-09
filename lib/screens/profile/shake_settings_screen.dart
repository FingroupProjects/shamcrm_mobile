import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/background/app_background_overlay.dart';
import 'package:crm_task_manager/core/theme/background/app_background_preset.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:crm_task_manager/widgets/pin_adaptive_contrast.dart';
import 'package:flutter/material.dart';

class ShakeSettingsScreen extends StatefulWidget {
  const ShakeSettingsScreen({super.key});

  @override
  State<ShakeSettingsScreen> createState() => _ShakeSettingsScreenState();
}

class _ShakeSettingsScreenState extends State<ShakeSettingsScreen> {
  final PinAdaptiveContrastController _adaptiveContrast =
      PinAdaptiveContrastController();
  final ShakeActionService _service = ShakeActionService.instance;
  final Set<ShakeCategory> _expanded = {};

  Map<ShakeCategory, List<ShakeAction>>? _groups;

  @override
  void initState() {
    super.initState();
    _loadAvailableActions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _adaptiveContrast.syncWithContext(
      context,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _loadAvailableActions() async {
    final permissions = await ApiService().getPermissions();
    final groups = <ShakeCategory, List<ShakeAction>>{};
    for (final action in ShakeAction.values) {
      final category = action.category;
      if (category == null ||
          !action.isShakeable ||
          !action.isAllowed(permissions)) {
        continue;
      }
      groups.putIfAbsent(category, () => []).add(action);
    }
    final ordered = {
      for (final category in ShakeCategory.values)
        if (groups[category] != null) category: groups[category]!,
    };
    if (!mounted) return;
    setState(() {
      _groups = ordered;
      final selectedCategory = _service.action.value.category;
      if (selectedCategory != null) _expanded.add(selectedCategory);
    });
  }

  List<ShakeAction> get _availableActions =>
      _groups?.values.expand((actions) => actions).toList() ?? const [];

  Future<void> _toggleEnabled(bool enabled) async {
    if (!enabled) {
      await _service.setAction(ShakeAction.none);
      return;
    }
    final available = _availableActions;
    if (available.isEmpty) return;
    final restored = available.contains(_service.lastEnabled)
        ? _service.lastEnabled
        : available.first;
    await _service.setAction(restored);
    final category = restored.category;
    if (category != null && mounted) {
      setState(() => _expanded.add(category));
    }
  }

  void _toggleCategory(ShakeCategory category) {
    setState(() {
      if (!_expanded.remove(category)) _expanded.add(category);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final adaptivePalette = _adaptiveContrast.resolve(context, isDark: isDark);
    final headerInk =
        adaptivePalette.foregroundFor(adaptivePalette.headerLuminance);
    final headerShadows =
        adaptivePalette.shadowsFor(adaptivePalette.headerLuminance);

    return WallpaperAdaptiveScope(
      palette: adaptivePalette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            t.translate('shake_action_title'),
            style: context.appTextStyles.titleLg.copyWith(
              color: headerInk,
              shadows: headerShadows,
            ),
          ),
          iconTheme: IconThemeData(color: headerInk),
          backgroundColor: Colors.transparent,
          elevation: 0,
          forceMaterialTransparency: true,
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AppBackgroundOverlay(
              preset: AppBackgroundPreset.aurora,
              forceRender: true,
            ),
            ValueListenableBuilder<ShakeAction>(
              valueListenable: _service.action,
              builder: (context, selected, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    _StatusCard(
                      selected: selected,
                      canEnable: _availableActions.isNotEmpty,
                      onChanged: _toggleEnabled,
                    ),
                    const SizedBox(height: 16),
                    _GlassCard(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.translate('shake_sections_title'),
                            style: context.appTextStyles.titleMd.copyWith(
                              color: context.appColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.translate('shake_sections_subtitle'),
                            style: context.appTextStyles.bodySm.copyWith(
                              color: context.appColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._buildCategories(selected),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCategories(ShakeAction selected) {
    final groups = _groups;
    if (groups == null) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      ];
    }
    if (groups.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            AppLocalizations.of(context)!.translate('shake_no_actions'),
            style: context.appTextStyles.bodyMd.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ),
      ];
    }

    final entries = groups.entries.toList();
    return [
      for (var i = 0; i < entries.length; i++) ...[
        if (i > 0)
          Divider(
            height: 1,
            color: context.appColors.borderSubtle.withValues(alpha: 0.5),
          ),
        _CategoryTile(
          category: entries[i].key,
          actions: entries[i].value,
          selected: selected,
          expanded: _expanded.contains(entries[i].key),
          onToggle: () => _toggleCategory(entries[i].key),
          onSelect: _service.setAction,
        ),
      ],
    ];
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appColors.surfacePrimary.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.appColors.borderSubtle.withValues(alpha: 0.42),
        ),
        boxShadow: context.appShadows.card,
      ),
      child: child,
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.selected,
    required this.canEnable,
    required this.onChanged,
  });

  final ShakeAction selected;
  final bool canEnable;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = context.appColors;
    final enabled = selected != ShakeAction.none;
    final category = selected.category;

    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.buttonPrimaryBg, colors.surfaceAccent],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.vibration_rounded, color: colors.textInverse),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.translate('shake_quick_action'),
                      style: context.appTextStyles.titleMd.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.translate('shake_action_hint'),
                      style: context.appTextStyles.bodySm.copyWith(
                        color: colors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: enabled,
                onChanged: enabled || canEnable ? onChanged : null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: enabled
                  ? colors.surfaceAccent.withValues(alpha: 0.3)
                  : colors.backgroundSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: enabled ? colors.buttonPrimaryBg : colors.borderSubtle,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  enabled ? selected.icon : Icons.do_not_disturb_alt_outlined,
                  size: 20,
                  color: enabled ? colors.buttonPrimaryBg : colors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    enabled && category != null
                        ? '${t.translate(category.titleKey)} · '
                            '${t.translate(selected.titleKey)}'
                        : t.translate('shake_action_none'),
                    style: context.appTextStyles.bodyMd.copyWith(
                      color: enabled ? colors.textPrimary : colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.actions,
    required this.selected,
    required this.expanded,
    required this.onToggle,
    required this.onSelect,
  });

  final ShakeCategory category;
  final List<ShakeAction> actions;
  final ShakeAction selected;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<ShakeAction> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = context.appColors;
    final hasSelected = actions.contains(selected);

    return Column(
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: hasSelected
                        ? colors.buttonPrimaryBg
                        : colors.surfaceAccent.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    category.icon,
                    size: 22,
                    color: hasSelected
                        ? colors.buttonPrimaryFg
                        : colors.buttonPrimaryBg,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.translate(category.titleKey),
                        style: context.appTextStyles.bodyLg.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (hasSelected) ...[
                        const SizedBox(height: 2),
                        Text(
                          t.translate(selected.titleKey),
                          style: context.appTextStyles.bodySm.copyWith(
                            color: colors.buttonPrimaryBg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: colors.iconSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.only(left: 54, bottom: 10),
                  child: Column(
                    children: [
                      for (final action in actions)
                        _ActionRow(
                          action: action,
                          selected: action == selected,
                          onTap: () => onSelect(action),
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.action,
    required this.selected,
    required this.onTap,
  });

  final ShakeAction action;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? colors.surfaceAccent.withValues(alpha: 0.3)
                : colors.backgroundSecondary.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.buttonPrimaryBg : colors.borderSubtle,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                action.icon,
                size: 20,
                color: selected ? colors.buttonPrimaryBg : colors.iconSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.translate(action.titleKey),
                  style: context.appTextStyles.bodyMd.copyWith(
                    color: colors.textPrimary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? colors.buttonPrimaryBg : colors.borderSubtle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
