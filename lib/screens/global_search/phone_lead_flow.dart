import 'package:crm_task_manager/screens/global_search/global_search_service.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_add_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/phone_seed.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';

/// Лид по номеру: если клиент с таким номером уже есть — открываем его,
/// иначе форма создания с заполненным номером.
abstract final class PhoneLeadFlow {
  static Future<void> start(
    BuildContext context,
    GlobalSearchService service,
    String phone,
  ) async {
    final existing = await service.findLeadByPhone(phone);
    if (!context.mounted) return;
    final translate = AppLocalizations.of(context)!.translate;

    if (existing != null) {
      showCustomSnackBar(
        context: context,
        message: translate('clipboard_lead_exists'),
        isSuccess: true,
      );
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LeadDetailsScreen(
            leadId: existing.id.toString(),
            leadName: existing.title,
            leadStatus: existing.status,
            statusId: existing.statusId,
          ),
        ),
      );
      return;
    }

    final statusId = await service.newLeadStatusId();
    final seed = await PhoneSeed.prepare(phone);
    if (!context.mounted) return;
    if (statusId == null || seed == null) {
      showCustomSnackBar(
        context: context,
        message: translate('shake_action_unavailable'),
        isSuccess: false,
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LeadAddScreen(
          statusId: statusId,
          initialPhone: seed.$2,
          initialCountry: seed.$1,
        ),
      ),
    );
  }
}
