import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/screens/absence/absence_screen.dart';
import 'package:crm_task_manager/screens/auth/pin_change_screen.dart';
import 'package:crm_task_manager/screens/profile/appearance_settings_screen.dart';
import 'package:crm_task_manager/screens/profile/change_password/change_password_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/languages.dart';
import 'package:crm_task_manager/screens/profile/other_settings_screen.dart';
import 'package:crm_task_manager/screens/profile/profile_screen.dart';
import 'package:crm_task_manager/screens/profile/profile_widget/profile_details.dart';
import 'package:crm_task_manager/screens/profile/shake_settings_screen.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/material.dart';

/// Открывает разделы настроек из поиска теми же экранами, что и профиль.
abstract final class QuickSettings {
  /// `false` — раздел недоступен пользователю или это не настройка.
  static Future<bool> open(
    BuildContext context,
    ShakeAction action,
    ApiService api,
  ) async {
    switch (action) {
      case ShakeAction.openSettings:
        return _push(context, const ProfileScreen());
      case ShakeAction.openMyProfile:
        return _push(context, const ProfileDetailsPage());
      case ShakeAction.openAppearance:
        return _push(context, const AppearanceSettingsScreen());
      case ShakeAction.openLanguage:
        LanguageButtonWidget.showPicker(context);
        return true;
      case ShakeAction.openAbsence:
        // Профиль показывает заявки не всем, а по настройкам организации.
        if (!await api.canOpenAbsenceRequests()) return false;
        if (!context.mounted) return true;
        return _push(context, const AbsenceScreen());
      case ShakeAction.openPinChange:
        return _push(context, const PinChangeScreen());
      case ShakeAction.openPasswordChange:
        return _push(context, const ChangePasswordScreen());
      case ShakeAction.openShakeSettings:
        return _push(context, const ShakeSettingsScreen());
      case ShakeAction.openBiometrics:
      case ShakeAction.openOtherSettings:
      case ShakeAction.openContactImport:
        final canImportContacts = await api.hasPermission('lead.create');
        if (!context.mounted) return true;
        return _push(
          context,
          OtherSettingsScreen(canImportContacts: canImportContacts),
        );
      case ShakeAction.none:
      case ShakeAction.globalSearch:
      case ShakeAction.openDashboard:
      case ShakeAction.openLeads:
      case ShakeAction.createLead:
      case ShakeAction.createNotice:
      case ShakeAction.openDeals:
      case ShakeAction.createDeal:
      case ShakeAction.openTasks:
      case ShakeAction.createTask:
      case ShakeAction.openChats:
      case ShakeAction.openChessGrid:
      case ShakeAction.createChessDeal:
      case ShakeAction.openOrders:
      case ShakeAction.createOrder:
      case ShakeAction.clientSale:
      case ShakeAction.clientReturn:
      case ShakeAction.incomeGoods:
      case ShakeAction.transfer:
      case ShakeAction.writeOff:
      case ShakeAction.supplierReturn:
      case ShakeAction.createClientSale:
      case ShakeAction.createClientReturn:
      case ShakeAction.createIncomeGoods:
      case ShakeAction.createTransfer:
      case ShakeAction.createWriteOff:
      case ShakeAction.createSupplierReturn:
      case ShakeAction.moneyIncome:
      case ShakeAction.moneyOutcome:
      case ShakeAction.createIncomeFromClient:
      case ShakeAction.createIncomeOther:
      case ShakeAction.createIncomeCashTransfer:
      case ShakeAction.createIncomeSupplierReturn:
      case ShakeAction.createOutcomeSupplierPayment:
      case ShakeAction.createOutcomeOther:
      case ShakeAction.createOutcomeClientReturn:
      case ShakeAction.createOutcomeCashTransfer:
      case ShakeAction.createOutcomeSalary:
      case ShakeAction.referenceProduct:
      case ShakeAction.referenceCategory:
      case ShakeAction.referenceWarehouse:
      case ShakeAction.referenceSupplier:
      case ShakeAction.referenceCashDesk:
      case ShakeAction.referenceIncomeArticle:
      case ShakeAction.referenceExpenseArticle:
      case ShakeAction.createProduct:
      case ShakeAction.createWarehouse:
      case ShakeAction.createSupplier:
      case ShakeAction.createCashDesk:
      case ShakeAction.createIncomeArticle:
      case ShakeAction.createExpenseArticle:
      case ShakeAction.sipDial:
      case ShakeAction.sipJournal:
        return false;
    }
  }

  static bool _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    return true;
  }
}
