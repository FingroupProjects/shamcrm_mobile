import 'package:crm_task_manager/core/theme/background/app_background_overlay.dart';
import 'package:crm_task_manager/core/theme/background/app_background_preset.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/user/organization_model.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/biometric.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/biometric_toggle.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/change_password_button.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/http_inspector_toggle.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/profile_button_1c.dart';
// import 'package:crm_task_manager/screens/profile/profile_widget/shake_action_button_widget.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/switch_button.dart';
import 'package:crm_task_manager/widgets/pin_adaptive_contrast.dart';
import 'package:flutter/material.dart';

/// Второстепенные настройки профиля, чтобы главный экран профиля
/// оставался коротким.
class OtherSettingsScreen extends StatefulWidget {
  const OtherSettingsScreen({
    super.key,
    required this.canImportContacts,
    this.oneCOrganization,
  });

  final bool canImportContacts;

  /// Не null, когда у пользователя есть доступ к обновлению из 1С.
  final Organization? oneCOrganization;

  @override
  State<OtherSettingsScreen> createState() => _OtherSettingsScreenState();
}

class _OtherSettingsScreenState extends State<OtherSettingsScreen> {
  final PinAdaptiveContrastController _adaptiveContrast =
      PinAdaptiveContrastController();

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

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final adaptivePalette = _adaptiveContrast.resolve(context, isDark: isDark);
    final headerInk =
        adaptivePalette.foregroundFor(adaptivePalette.headerLuminance);
    final headerShadows =
        adaptivePalette.shadowsFor(adaptivePalette.headerLuminance);
    final oneCOrganization = widget.oneCOrganization;

    return WallpaperAdaptiveScope(
      palette: adaptivePalette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            t.translate('other_settings_title'),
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
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                // const ShakeActionButtonWidget(),
                PinChangeWidget(),
                const ChangePasswordButton(),
                BiometricToggleWidget(),
                if (widget.canImportContacts) ToggleFeatureButton(),
                if (oneCOrganization != null)
                  UpdateWidget1C(organization: oneCOrganization),
                const HttpInspectorToggleWidget(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
