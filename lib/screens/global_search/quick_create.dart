import 'package:crm_task_manager/bloc/cash_desk/add/add_cash_desk_bloc.dart';
import 'package:crm_task_manager/bloc/expense/add/add_expense_bloc.dart';
import 'package:crm_task_manager/bloc/income/add/add_income_bloc.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/money_income/money_income_bloc.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/money_outcome/money_outcome_bloc.dart';
import 'package:crm_task_manager/page_2/goods/goods_add_screen.dart';
import 'package:crm_task_manager/page_2/money/money_income/add/add_money_income_from_another_cash_register.dart';
import 'package:crm_task_manager/page_2/money/money_income/add/add_money_income_from_client.dart';
import 'package:crm_task_manager/page_2/money/money_income/add/add_money_income_other_income.dart';
import 'package:crm_task_manager/page_2/money/money_income/add/add_money_income_supplier_return.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/add/add_money_outcome_from_another_cash_register.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/add/add_money_outcome_from_client.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/add/add_money_outcome_other_outcome.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/add/add_money_outcome_salary_payment.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/add/add_money_outcome_supplier_return.dart';
import 'package:crm_task_manager/page_2/money/money_references/cash_desk/add_cash_desk_screen.dart';
import 'package:crm_task_manager/page_2/money/money_references/expense/add_expense_screen.dart';
import 'package:crm_task_manager/page_2/money/money_references/income/add_income_screen.dart';
import 'package:crm_task_manager/page_2/order/order_details/new_chess_deal_screen.dart';
import 'package:crm_task_manager/page_2/order/order_details/order_add.dart';
import 'package:crm_task_manager/page_2/warehouse/client_return/client_return_create.dart';
import 'package:crm_task_manager/page_2/warehouse/client_sale/create_clien_sales_document_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/incoming_document_create_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/movement/movement_create.dart';
import 'package:crm_task_manager/page_2/warehouse/supplier/add_supplier_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/supplier_return_document/supplier_return_document_create_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/ware_house/add_warehouse_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/write_off/write_off_create.dart';
import 'package:crm_task_manager/screens/event/event_details/event_add_screen.dart';
import 'package:crm_task_manager/services/shake_action_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Формы создания, которые не требуют статуса воронки: документы склада,
/// деньги, справочники, заказы. Лиды, сделки и задачи создаёт HomeScreen —
/// им нужен первый статус.
///
/// Блоки денег и справочников живут только внутри своих списков,
/// поэтому здесь каждый экран получает свой.
abstract final class QuickCreate {
  /// `null` — действие не открывает форму из этого набора.
  static Widget? screenFor(ShakeAction action, {int? organizationId}) {
    switch (action) {
      case ShakeAction.createNotice:
        return NoticeAddScreen();
      case ShakeAction.createChessDeal:
        return const NewChessDealScreen();
      case ShakeAction.createOrder:
        return OrderAddScreen(organizationId: organizationId);

      case ShakeAction.createClientSale:
        return CreateClienSalesDocumentScreen(organizationId: organizationId);
      case ShakeAction.createClientReturn:
        return CreateClientReturnDocumentScreen(organizationId: organizationId);
      case ShakeAction.createIncomeGoods:
        return IncomingDocumentCreateScreen(organizationId: organizationId);
      case ShakeAction.createTransfer:
        return CreateMovementDocumentScreen(organizationId: organizationId);
      case ShakeAction.createWriteOff:
        return CreateWriteOffDocumentScreen(organizationId: organizationId);
      case ShakeAction.createSupplierReturn:
        return SupplierReturnDocumentCreateScreen(
          organizationId: organizationId,
        );

      case ShakeAction.createIncomeFromClient:
        return _income(const AddMoneyIncomeFromClient());
      case ShakeAction.createIncomeOther:
        return _income(const AddMoneyIncomeOtherIncome());
      case ShakeAction.createIncomeCashTransfer:
        return _income(const AddMoneyIncomeAnotherCashRegister());
      case ShakeAction.createIncomeSupplierReturn:
        return _income(const AddMoneyIncomeSupplierReturn());
      case ShakeAction.createOutcomeSupplierPayment:
        return _outcome(const AddMoneyOutcomeSupplierReturn());
      case ShakeAction.createOutcomeOther:
        return _outcome(const AddMoneyOutcomeOtherOutcome());
      case ShakeAction.createOutcomeClientReturn:
        return _outcome(const AddMoneyOutcomeFromClient());
      case ShakeAction.createOutcomeCashTransfer:
        return _outcome(const AddMoneyOutcomeAnotherCashRegister());
      case ShakeAction.createOutcomeSalary:
        return _outcome(const AddMoneyOutcomeSalaryPayment());

      case ShakeAction.createProduct:
        return GoodsAddScreen();
      case ShakeAction.createWarehouse:
        return const AddWarehouseScreen();
      case ShakeAction.createSupplier:
        return const AddSupplierScreen();
      case ShakeAction.createCashDesk:
        return BlocProvider(
          create: (_) => AddCashDeskBloc(),
          child: const AddCashDesk(),
        );
      case ShakeAction.createIncomeArticle:
        return BlocProvider(
          create: (_) => AddIncomeBloc(),
          child: const AddIncomeScreen(),
        );
      case ShakeAction.createExpenseArticle:
        return BlocProvider(
          create: (_) => AddExpenseBloc(),
          child: const AddExpenseScreen(),
        );

      case ShakeAction.none:
      case ShakeAction.globalSearch:
      case ShakeAction.openDashboard:
      case ShakeAction.openLeads:
      case ShakeAction.createLead:
      case ShakeAction.openDeals:
      case ShakeAction.createDeal:
      case ShakeAction.openTasks:
      case ShakeAction.createTask:
      case ShakeAction.openChats:
      case ShakeAction.openChessGrid:
      case ShakeAction.openOrders:
      case ShakeAction.clientSale:
      case ShakeAction.clientReturn:
      case ShakeAction.incomeGoods:
      case ShakeAction.transfer:
      case ShakeAction.writeOff:
      case ShakeAction.supplierReturn:
      case ShakeAction.moneyIncome:
      case ShakeAction.moneyOutcome:
      case ShakeAction.referenceProduct:
      case ShakeAction.referenceCategory:
      case ShakeAction.referenceWarehouse:
      case ShakeAction.referenceSupplier:
      case ShakeAction.referenceCashDesk:
      case ShakeAction.referenceIncomeArticle:
      case ShakeAction.referenceExpenseArticle:
      case ShakeAction.sipDial:
      case ShakeAction.sipJournal:
      case ShakeAction.openSettings:
      case ShakeAction.openMyProfile:
      case ShakeAction.openAppearance:
      case ShakeAction.openLanguage:
      case ShakeAction.openAbsence:
      case ShakeAction.openPinChange:
      case ShakeAction.openPasswordChange:
      case ShakeAction.openBiometrics:
      case ShakeAction.openShakeSettings:
      case ShakeAction.openOtherSettings:
      case ShakeAction.openContactImport:
        return null;
    }
  }

  static Widget _income(Widget child) =>
      BlocProvider(create: (_) => MoneyIncomeBloc(), child: child);

  static Widget _outcome(Widget child) =>
      BlocProvider(create: (_) => MoneyOutcomeBloc(), child: child);
}
