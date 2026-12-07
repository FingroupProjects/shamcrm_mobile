import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/profile_nav_button.dart';
import 'package:crm_task_manager/screens/profile/shake_settings_screen.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/material.dart';

class ShakeActionButtonWidget extends StatelessWidget {
  const ShakeActionButtonWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return ValueListenableBuilder<ShakeAction>(
      valueListenable: ShakeActionService.instance.action,
      builder: (context, action, _) {
        final category = action.category;
        final subtitle = category == null
            ? t.translate('shake_action_none')
            : '${t.translate(category.titleKey)} · '
                '${t.translate(action.titleKey)}';
        return ProfileNavButton(
          icon: Icons.vibration_rounded,
          title: t.translate('shake_action_title'),
          subtitle: subtitle,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ShakeSettingsScreen()),
          ),
        );
      },
    );
  }
}
