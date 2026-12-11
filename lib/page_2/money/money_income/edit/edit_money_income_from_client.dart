import '../../../../bloc/page_2_BLOC/money_income/money_income_bloc.dart';
import 'package:crm_task_manager/api/service/localization/localization_service.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_bloc.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_event.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_state.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield_deadline.dart';
import 'package:crm_task_manager/models/money/cash_register_list_model.dart';
import 'package:crm_task_manager/models/money/money_income_document_model.dart';
import 'package:crm_task_manager/models/lead/lead_list_model.dart';
import 'package:crm_task_manager/page_2/money/widgets/cash_register_radio_group.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/styled_action_button.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/deal/tabBar/lead_list.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/global_fun.dart';
import 'package:crm_task_manager/custom_widget/price_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../money_income_operation_type.dart';
import 'package:crm_task_manager/page_2/money/widgets/money_approve_permission_gate.dart';

class EditMoneyIncomeFromClient extends StatefulWidget {
  final Document document;

  const EditMoneyIncomeFromClient({
    super.key,
    required this.document,
  });

  @override
  _EditMoneyIncomeFromClientState createState() =>
      _EditMoneyIncomeFromClientState();
}

class _EditMoneyIncomeFromClientState extends State<EditMoneyIncomeFromClient> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _exchangeRateController = TextEditingController();

  LeadData? _selectedLead;
  CashRegisterData? selectedCashRegister;

  bool _isLoading = false;
  bool _isApproveLoading =
      false; // НОВОЕ: отдельный индикатор для кнопки проведения
  late bool _isApproved;
  bool _isStatusChanged = false; // Для отслеживания изменений
  int? _organizationCurrencyId;
  String? _exchangeRateErrorText;

  @override
  void initState() {
    super.initState();
    _initializeFields();

    // ✅ КРИТИЧЕСКОЕ ИСПРАВЛЕНИЕ: Принудительно загружаем лиды с долгом
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Принудительно загружаем заново (даже если есть кэш)
        context.read<GetAllLeadBloc>().add(RefreshAllLeadEv(
              showDebt: true,
              clearOfflineCache: true,
            ));
      }
    });
    _loadOrganizationCurrency();
  }

  Future<void> _loadOrganizationCurrency() async {
    final currencyId = await LocalizationService.getCurrencyId();
    if (!mounted) return;
    setState(() {
      _organizationCurrencyId = currencyId;
    });
  }

  int? get _selectedLeadCurrencyId =>
      _selectedLead?.currency?.id ??
      _selectedLead?.currencyId ??
      widget.document.model?.currencyId;
  String? get _selectedLeadCurrencyName => _selectedLead?.currency?.name;

  bool get _isExchangeRateRequired {
    if (_organizationCurrencyId == null || _selectedLeadCurrencyId == null) {
      return false;
    }
    return _organizationCurrencyId != _selectedLeadCurrencyId;
  }

  double? get _exchangeRateValue =>
      double.tryParse(_exchangeRateController.text.replaceAll(',', '.'));

  double get _amountValue =>
      double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;

  double get _totalByCurrency => _amountValue * (_exchangeRateValue ?? 0);

  String _totalByCurrencyLabel(AppLocalizations localizations) {
    final base =
        localizations.translate('total_by_currency') ?? 'Итого по валюте';
    final currencyName = _selectedLeadCurrencyName;
    if (currencyName == null || currencyName.isEmpty) return base;
    return '$base: $currencyName';
  }

  void _initializeFields() {
    _isApproved = widget.document.approved ?? false;

    if (widget.document.date != null) {
      try {
        final date = DateTime.parse(widget.document.date!);
        _dateController.text = DateFormat('dd/MM/yyyy HH:mm').format(date);
      } catch (e) {
        _dateController.text =
            DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
      }
    } else {
      _dateController.text =
          DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
    }

    if (widget.document.amount != null) {
      _amountController.text = widget.document.amount.toString();
    }

    if (widget.document.comment != null) {
      _commentController.text = widget.document.comment!;
    }

    _exchangeRateController.text = widget.document.exchangeRate?.value ?? '';

    if (widget.document.model?.id != null) {
      _selectedLead = LeadData(
        id: widget.document.model!.id!,
        name:
            widget.document.model!.name ?? widget.document.model!.id.toString(),
        managerId: null,
      );
    }

    if (widget.document.cashRegister != null) {
      selectedCashRegister = CashRegisterData(
        id: widget.document.cashRegister!.id!,
        name: widget.document.cashRegister!.name!,
      );
    }
  }

  // НОВЫЙ МЕТОД: Отдельная обработка проведения/отмены проведения
  void _toggleApproval() async {
    setState(() => _isApproveLoading = true);

    final bloc = context.read<MoneyIncomeBloc>();
    final newApprovalState = !_isApproved;

    bloc.add(ToggleApproveOneMoneyIncomeDocument(
      widget.document.id!,
      newApprovalState,
    ));
    _isStatusChanged = true; // Отмечаем, что были изменения
  }

  // ИЗМЕНЕННЫЙ МЕТОД: Теперь только для сохранения данных документа
  void _createDocument() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedLead == null) {
      _showSnackBar(
        AppLocalizations.of(context)!.translate('select_lead') ??
            'Пожалуйста, выберите сделку',
        false,
      );
      return;
    }

    if (_exchangeRateErrorText != null) {
      setState(() {
        _exchangeRateErrorText = null;
      });
    }

    setState(() => _isLoading = true);

    String? isoDate;

    try {
      DateTime? parsedDate =
          DateFormat('dd/MM/yyyy HH:mm').parse(_dateController.text);
      isoDate = DateFormat("yyyy-MM-ddTHH:mm:ss.SSS'Z'").format(parsedDate);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      _showSnackBar(
        AppLocalizations.of(context)!.translate('enter_valid_datetime') ??
            'Введите корректную дату и время',
        false,
      );
      return;
    }

    if (selectedCashRegister == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      _showSnackBar(
        AppLocalizations.of(context)!.translate('select_cash_register') ??
            'Пожалуйста, выберите кассу',
        false,
      );
      return;
    }

    final bloc = context.read<MoneyIncomeBloc>();

    // ИЗМЕНЕНО: Проверяем только изменения данных, БЕЗ проверки approved
    final dataChanged = !areDatesEqual(widget.document.date ?? '', isoDate) ||
        widget.document.amount != _amountController.text.trim() ||
        (widget.document.comment ?? '') != _commentController.text.trim() ||
        widget.document.model?.id.toString() != _selectedLead!.id.toString() ||
        widget.document.cashRegister?.id != selectedCashRegister?.id ||
        (widget.document.exchangeRate?.value ?? '') !=
            (_isExchangeRateRequired
                ? _exchangeRateController.text.trim()
                : '');

    if (dataChanged) {
      bloc.add(UpdateMoneyIncome(
        id: widget.document.id,
        date: isoDate,
        amount: double.parse(_amountController.text.trim()),
        operationType: MoneyIncomeOperationType.client_payment.name,
        leadId: _selectedLead!.id,
        comment: _commentController.text.trim(),
        cashRegisterId: selectedCashRegister?.id,
        exchangeRate: _exchangeRateValue,
      ));
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      Navigator.pop(context,
          _isStatusChanged); // Возвращаем флаг изменений в родительский экран
    }
  }

  void _showSnackBar(String message, bool isSuccess) {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
      if (scaffoldMessenger == null) return;

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
          backgroundColor: isSuccess ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.surfacePrimary,
      appBar: _buildAppBar(localizations),
      body: MultiBlocListener(
        listeners: [
          // ИЗМЕНЕННЫЙ LISTENER
          BlocListener<MoneyIncomeBloc, MoneyIncomeState>(
            listener: (context, state) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;

                if (state is MoneyIncomeUpdateSuccess) {
                  setState(() => _isLoading = false);
                  Navigator.pop(context, true);
                } else if (state is MoneyIncomeUpdateError) {
                  setState(() => _isLoading = false);
                  _showSnackBar(
                    AppLocalizations.of(context)!
                            .translate('error_updating_document') ??
                        'Ошибка обновления документа',
                    false,
                  );
                }

                // НОВАЯ ОБРАБОТКА: Для проведения/отмены - НЕ ЗАКРЫВАЕМ экран
                if (state is MoneyIncomeToggleOneApproveSuccess) {
                  final newApprovalState = !_isApproved;
                  _isStatusChanged = true; // Отмечаем, что были изменения
                  setState(() {
                    _isApproveLoading = false;
                    _isApproved = newApprovalState;
                  });

                  _showSnackBar(
                    newApprovalState
                        ? (AppLocalizations.of(context)!
                                .translate('document_approved') ??
                            'Документ проведен')
                        : (AppLocalizations.of(context)!
                                .translate('document_unapproved') ??
                            'Проведение отменено'),
                    true,
                  );
                } else if (state is MoneyIncomeToggleOneApproveError) {
                  setState(() => _isApproveLoading = false);
                  _showSnackBar(
                    AppLocalizations.of(context)!
                            .translate('error_toggling_approval') ??
                        'Ошибка изменения статуса проведения',
                    false,
                  );
                }
              });
            },
          ),
          BlocListener<GetAllLeadBloc, GetAllLeadState>(
            listener: (context, state) {
              if (state is GetAllLeadSuccess &&
                  mounted &&
                  _selectedLead != null) {
                final matchedLead = state.dataLead.result?.firstWhere(
                  (lead) => lead.id == _selectedLead!.id,
                );
                if (matchedLead != null) {
                  setState(() {
                    _selectedLead = matchedLead;
                  });
                }
              } else if (state is GetAllLeadError && mounted) {
                debugPrint('Lead loading error: ${state.toString()}');
                _showSnackBar(
                    (AppLocalizations.of(context)!
                                .translate('error_loading_leads') ??
                            'Ошибка загрузки лидов')
                        .replaceAll('{error}', state.message),
                    false);
              }
            },
          ),
        ],
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 8),
                      MoneyApprovePermissionGate(
                        permission: 'checking_account_pko.approve',
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _buildApproveButton(localizations),
                        ),
                      ),
                      LeadRadioGroupWidget(
                        selectedLead: _selectedLead?.id?.toString(),
                        onSelectLead: (LeadData selectedLeadData) {
                          if (mounted) {
                            setState(() {
                              _selectedLead = selectedLeadData;
                              _exchangeRateErrorText = null;
                              if (!_isExchangeRateRequired) {
                                _exchangeRateController.clear();
                              }
                            });
                          }
                        },
                        showDebt: true,
                        alwaysRefreshFromServer: true,
                        clearCacheBeforeRefresh: true,
                      ),
                      const SizedBox(height: 16),
                      _buildDateField(localizations),
                      const SizedBox(height: 16),
                      CashRegisterGroupWidget(
                        selectedCashRegisterId:
                            selectedCashRegister?.id.toString(),
                        onSelectCashRegister:
                            (CashRegisterData selectedRegionData) {
                          try {
                            setState(() {
                              selectedCashRegister = selectedRegionData;
                            });
                          } catch (e) {
                            debugPrint('Error selecting cash register: $e');
                            _showSnackBar(
                                AppLocalizations.of(context)!.translate(
                                        'error_selecting_cash_register') ??
                                    'Ошибка выбора кассы',
                                false);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildAmountField(localizations),
                      if (_isExchangeRateRequired) ...[
                        const SizedBox(height: 16),
                        _buildExchangeRateField(localizations),
                        const SizedBox(height: 16),
                        _buildTotalByCurrencyWidget(localizations),
                      ],
                      const SizedBox(height: 16),
                      _buildCommentField(localizations),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              _buildActionButtons(localizations),
            ],
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar(AppLocalizations localizations) {
    final colors = context.appColors;
    return AppBar(
      backgroundColor: colors.surfacePrimary,
      forceMaterialTransparency: true,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios, color: colors.textPrimary, size: 24),
        onPressed: () => Navigator.pop(context, _isStatusChanged),
      ),
      title: Text(
        AppLocalizations.of(context)!.translate('edit_incoming_document') ??
            'Редактировать доход',
        style: TextStyle(
          fontSize: 20,
          fontFamily: 'Gilroy',
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      centerTitle: true,
    );
  }

  Widget _buildDateField(AppLocalizations localizations) {
    return CustomTextFieldDate(
      controller: _dateController,
      label: AppLocalizations.of(context)!.translate('date') ?? 'Дата',
      withTime: true,
      onDateSelected: (date) {
        if (mounted) {
          setState(() {
            _dateController.text = date;
          });
        }
      },
    );
  }

  Widget _buildCommentField(AppLocalizations localizations) {
    return CustomTextField(
      controller: _commentController,
      label:
          AppLocalizations.of(context)!.translate('comment') ?? 'Комментарий',
      hintText: AppLocalizations.of(context)!.translate('enter_comment') ??
          'Введите комментарий',
      maxLines: 3,
      keyboardType: TextInputType.multiline,
    );
  }

  Widget _buildAmountField(AppLocalizations localizations) {
    return CustomTextField(
      inputFormatters: [
        PriceInputFormatter(),
      ],
      controller: _amountController,
      label: AppLocalizations.of(context)!.translate('amount') ?? 'Сумма',
      hintText: AppLocalizations.of(context)!.translate('enter_amount') ??
          'Введите сумму',
      maxLines: 1,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return AppLocalizations.of(context)!.translate('enter_amount') ??
              'Введите сумму';
        }

        final doubleValue = double.tryParse(value.trim());
        if (doubleValue == null) {
          return AppLocalizations.of(context)!
                  .translate('enter_valid_amount') ??
              'Введите корректную сумму';
        }

        if (doubleValue <= 0) {
          return AppLocalizations.of(context)!
                  .translate('amount_must_be_greater_than_zero') ??
              'Сумма должна быть больше нуля';
        }

        return null;
      },
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _buildExchangeRateField(AppLocalizations localizations) {
    return CustomTextField(
      controller: _exchangeRateController,
      inputFormatters: [PriceInputFormatter()],
      label: localizations.translate('exchange_rate') ?? 'Курс валюты',
      hintText: localizations.translate('enter_value') ?? 'Введите значение',
      maxLines: 1,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      errorText: _exchangeRateErrorText,
      onChanged: (_) {
        setState(() {});
        if (_exchangeRateErrorText != null) {
          setState(() => _exchangeRateErrorText = null);
        }
      },
    );
  }

  Widget _buildTotalByCurrencyWidget(AppLocalizations localizations) {
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: colors.fieldBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _totalByCurrencyLabel(localizations),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'Gilroy',
              color: colors.textPrimary,
            ),
          ),
          Text(
            parseNumberToString(_totalByCurrency),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFamily: 'Gilroy',
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ИЗМЕНЕННЫЙ МЕТОД
  Widget _buildApproveButton(AppLocalizations localizations) {
    final colors = context.appColors;
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: _isApproveLoading ? 0.6 : 1.0,
          child: StyledActionButton(
            text: !_isApproved
                ? AppLocalizations.of(context)!.translate('approve_document') ??
                    'Провести'
                : AppLocalizations.of(context)!
                        .translate('unapprove_document') ??
                    'Отменить проведение',
            icon: !_isApproved
                ? Icons.check_circle_outline
                : Icons.close_outlined,
            color: !_isApproved ? colors.buttonPrimaryBg : colors.error,
            onPressed: _isApproveLoading ? () {} : _toggleApproval,
          ),
        ),
        if (_isApproveLoading)
          Positioned(
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfacePrimary.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              // child: const SizedBox(
              //   width: 20,
              //   height: 20,
              //   child: CircularProgressIndicator(
              //     strokeWidth: 2.5,
              //     valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              //   ),
              // ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionButtons(AppLocalizations localizations) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        boxShadow: [
          BoxShadow(
            color: colors.shadow,
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      if (mounted) Navigator.pop(context, _isStatusChanged);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.fieldBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                elevation: 0,
              ),
              child: Text(
                AppLocalizations.of(context)!.translate('close') ?? 'Закрыть',
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoading ? null : _createDocument,
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.buttonPrimaryBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                elevation: 0,
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            colors.surfacePrimary),
                      ),
                    )
                  : Text(
                      AppLocalizations.of(context)!.translate('save') ??
                          'Сохранить',
                      style: TextStyle(
                        fontSize: 16,
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w500,
                        color: colors.surfacePrimary,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _dateController.dispose();
    _commentController.dispose();
    _amountController.dispose();
    _exchangeRateController.dispose();
    super.dispose();
  }
}
