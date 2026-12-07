import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/api/service/localization/localization_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/bloc/supplier_list/supplier_list_bloc.dart';
import 'package:crm_task_manager/bloc/supplier_list/supplier_list_event.dart';
import 'package:crm_task_manager/bloc/supplier_list/supplier_list_state.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import '../../../../bloc/page_2_BLOC/money_outcome/money_outcome_bloc.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield_deadline.dart';
import 'package:crm_task_manager/custom_widget/dropdown_loading_state.dart';
import 'package:crm_task_manager/models/money/cash_register_list_model.dart';
import 'package:crm_task_manager/models/money/money_outcome_document_model.dart';
import 'package:crm_task_manager/models/common/supplier_list_model.dart';
import 'package:crm_task_manager/page_2/money/widgets/cash_register_radio_group.dart';
import 'package:crm_task_manager/page_2/money/widgets/supplier_dropdown_theme.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/styled_action_button.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../utils/global_fun.dart';
import '../../../../custom_widget/price_input_formatter.dart';
import '../money_outcome_operation_type.dart';
import 'package:crm_task_manager/page_2/money/widgets/money_approve_permission_gate.dart';

class EditMoneyOutcomeSupplierReturn extends StatefulWidget {
  final Document document;

  const EditMoneyOutcomeSupplierReturn({
    super.key,
    required this.document,
  });

  @override
  _EditMoneyOutcomeSupplierReturnState createState() =>
      _EditMoneyOutcomeSupplierReturnState();
}

class _EditMoneyOutcomeSupplierReturnState
    extends State<EditMoneyOutcomeSupplierReturn> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _exchangeRateController = TextEditingController();
  final ApiService _apiService = ApiService();

  SupplierData? _selectedSupplier;
  CashRegisterData? selectedCashRegister;
  List<SupplierData> suppliersList = [];

  bool _isLoading = false;
  bool _isApproveLoading = false; // НОВОЕ
  late bool _isApproved;
  bool _isStatusChanged = false; // Для отслеживания изменений
  bool _isSupplierInvalid = false; // Флаг для отображения ошибки валидации
  String? _autoSelectedSupplierId;
  int? _organizationCurrencyId;
  String? _exchangeRateErrorText;

  @override
  void initState() {
    super.initState();
    _initializeFields();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _preloadDataIfNeeded();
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

  int? get _selectedSupplierCurrencyId =>
      _selectedSupplier?.currency?.id ??
      _selectedSupplier?.currencyId ??
      widget.document.model?.currencyId;
  String? get _selectedSupplierCurrencyName =>
      _selectedSupplier?.currency?.name;

  bool get _isExchangeRateRequired {
    if (_organizationCurrencyId == null ||
        _selectedSupplierCurrencyId == null) {
      return false;
    }
    return _organizationCurrencyId != _selectedSupplierCurrencyId;
  }

  double? get _exchangeRateValue =>
      double.tryParse(_exchangeRateController.text.replaceAll(',', '.'));

  double get _amountValue =>
      double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;

  double get _totalByCurrency => _amountValue * (_exchangeRateValue ?? 0);

  String _totalByCurrencyLabel(AppLocalizations localizations) {
    final base =
        localizations.translate('total_by_currency') ?? 'Итого по валюте';
    final currencyName = _selectedSupplierCurrencyName;
    if (currencyName == null || currencyName.isEmpty) return base;
    return '$base: $currencyName';
  }

  void _preloadDataIfNeeded() {
    context.read<GetAllSupplierBloc>().add(GetAllSupplierEv());
  }

  Future<CustomDropdownPaginatedResponse<SupplierData>> _searchSuppliers(
    String query,
    int page,
  ) async {
    final response = await _apiService.getAllSuppliers(
      search: query,
      page: page,
      perPage: 20,
    );
    final items = response.result ?? <SupplierData>[];
    if (mounted && page == 1) {
      suppliersList = items;
    }
    return CustomDropdownPaginatedResponse<SupplierData>(
      items: items,
      hasMore: items.length >= 20,
    );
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
      _selectedSupplier = SupplierData(
        id: widget.document.model!.id!,
        name:
            widget.document.model!.name ?? widget.document.model!.id.toString(),
      );
    }

    if (widget.document.cashRegister != null) {
      selectedCashRegister = CashRegisterData(
        id: widget.document.cashRegister!.id!,
        name: widget.document.cashRegister!.name!,
      );
    }
  }

  // НОВЫЙ МЕТОД
  void _toggleApproval() async {
    setState(() => _isApproveLoading = true);

    final bloc = context.read<MoneyOutcomeBloc>();
    final newApprovalState = !_isApproved;

    bloc.add(ToggleApproveOneMoneyOutcomeDocument(
      widget.document.id!,
      newApprovalState,
    ));
    _isStatusChanged = true; // Отмечаем, что были изменения
  }

  // ИЗМЕНЕННЫЙ МЕТОД
  void _createDocument() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSupplier == null) {
      setState(() {
        _isSupplierInvalid = true;
      });
      _showSnackBar(
        AppLocalizations.of(context)!.translate('select_supplier') ??
            'Пожалуйста, выберите поставщика',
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

    final bloc = context.read<MoneyOutcomeBloc>();

    // ИЗМЕНЕНО: только проверка данных
    final dataChanged = !areDatesEqual(widget.document.date ?? '', isoDate) ||
        widget.document.amount != _amountController.text.trim() ||
        (widget.document.comment ?? '') != _commentController.text.trim() ||
        widget.document.model?.id.toString() !=
            _selectedSupplier!.id.toString() ||
        widget.document.cashRegister?.id != selectedCashRegister?.id ||
        (widget.document.exchangeRate?.value ?? '') !=
            (_isExchangeRateRequired
                ? _exchangeRateController.text.trim()
                : '');

    if (dataChanged) {
      bloc.add(UpdateMoneyOutcome(
        id: widget.document.id,
        date: isoDate,
        amount: double.parse(_amountController.text.trim()),
        operationType: MoneyOutcomeOperationType.supplier_payment.name,
        supplierId: _selectedSupplier!.id,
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

  Widget _buildSupplierWidget() {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)!.translate('supplier') ?? 'Поставщик',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            fontFamily: 'Gilroy',
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        BlocConsumer<GetAllSupplierBloc, GetAllSupplierState>(
          listener: (context, state) {
            if (state is GetAllSupplierSuccess) {
              setState(() {
                suppliersList = state.dataSuppliers.result ?? [];
              });
            }
          },
          builder: (context, state) {
            if (state is GetAllSupplierSuccess) {
              suppliersList = state.dataSuppliers.result ?? [];
            }

            if (state is GetAllSupplierInitial) {
              context.read<GetAllSupplierBloc>().add(GetAllSupplierEv());
              return const DropdownLoadingState();
            }

            if (state is GetAllSupplierLoading) {
              return const DropdownLoadingState();
            }

            if (state is GetAllSupplierError) {
              return Container(
                height: 50,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                        AppLocalizations.of(context)!
                                .translate('error_loading_suppliers') ??
                            'Ошибка загрузки поставщиков',
                        style:
                            TextStyle(color: context.appColors.error, fontSize: 12)),
                    TextButton(
                      onPressed: () {
                        context
                            .read<GetAllSupplierBloc>()
                            .add(GetAllSupplierEv());
                      },
                      child: Text(
                          AppLocalizations.of(context)!.translate('retry') ??
                              'Повторить',
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              );
            }

            if (state is GetAllSupplierSuccess &&
                suppliersList.length == 1 &&
                _selectedSupplier == null &&
                _autoSelectedSupplierId != suppliersList.first.id.toString()) {
              final singleSupplier = suppliersList.first;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() {
                  _selectedSupplier = singleSupplier;
                  _autoSelectedSupplierId = singleSupplier.id.toString();
                  _isSupplierInvalid = false;
                  _exchangeRateErrorText = null;
                  if (!_isExchangeRateRequired) {
                    _exchangeRateController.clear();
                  }
                });
              });
            }

            return CustomDropdown<SupplierData>.searchRequestPaginated(
              paginatedRequest: _searchSuppliers,
              futureRequestDelay: const Duration(milliseconds: 300),
              closeDropDownOnClearFilterSearch: true,
              items: _selectedSupplier != null
                  ? <SupplierData>[
                      _selectedSupplier!,
                      ...suppliersList
                          .where((item) => item.id != _selectedSupplier!.id),
                    ]
                  : suppliersList,
              searchHintText:
                  AppLocalizations.of(context)!.translate('search') ?? 'Поиск',
              overlayHeight: 400,
              excludeSelected: false,
              enabled: true,
              decoration: themedSupplierDropdownDecoration(
                colors,
                isInvalid: _isSupplierInvalid,
              ),
              listItemBuilder: (context, item, isSelected, onItemSelect) {
                return Text(
                  item.name ?? item.id?.toString() ?? 'Unknown Supplier',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Gilroy',
                  ),
                );
              },
              headerBuilder: (context, selectedItem, enabled) {
                return Text(
                  selectedItem?.name ??
                      selectedItem?.id?.toString() ??
                      AppLocalizations.of(context)!
                          .translate('select_supplier') ??
                      'Выберите поставщика',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Gilroy',
                    color: colors.textPrimary,
                  ),
                );
              },
              hintBuilder: (context, hint, enabled) => Text(
                AppLocalizations.of(context)!.translate('select_supplier') ??
                    'Выберите поставщика',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Gilroy',
                  color: colors.textPrimary,
                ),
              ),
              initialItem: _selectedSupplier != null &&
                      suppliersList.any((s) => s.id == _selectedSupplier!.id)
                  ? suppliersList
                      .firstWhere((s) => s.id == _selectedSupplier!.id)
                  : _selectedSupplier,
              onChanged: (value) {
                if (value != null && mounted) {
                  setState(() {
                    _selectedSupplier = value;
                    _isSupplierInvalid = false; // Сбрасываем ошибку при выборе
                    _exchangeRateErrorText = null;
                    if (!_isExchangeRateRequired) {
                      _exchangeRateController.clear();
                    }
                  });
                  FocusScope.of(context).unfocus();
                }
              },
            );
          },
        ),
        if (_isSupplierInvalid)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              AppLocalizations.of(context)!.translate('field_required') ??
                  'Поле обязательно для заполнения',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                fontFamily: 'Gilroy',
                color: context.appColors.error,
              ),
            ),
          ),
      ],
    );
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
          BlocListener<MoneyOutcomeBloc, MoneyOutcomeState>(
            listener: (context, state) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;

                if (state is MoneyOutcomeUpdateSuccess) {
                  setState(() => _isLoading = false);
                  Navigator.pop(context, true);
                } else if (state is MoneyOutcomeUpdateError) {
                  setState(() => _isLoading = false);
                  _showSnackBar(
                    AppLocalizations.of(context)!
                            .translate('error_updating_document') ??
                        'Ошибка обновления документа',
                    false,
                  );
                }

                // НОВАЯ ОБРАБОТКА
                if (state is MoneyOutcomeToggleOneApproveSuccess) {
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
                } else if (state is MoneyOutcomeToggleOneApproveError) {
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
          BlocListener<GetAllSupplierBloc, GetAllSupplierState>(
            listener: (context, state) {
              if (state is GetAllSupplierError && mounted) {
                debugPrint('Supplier loading error: ${state.toString()}');
                _showSnackBar(
                    AppLocalizations.of(context)!
                            .translate('error_loading_suppliers') ??
                        'Ошибка загрузки поставщиков',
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
                        permission: 'checking_account_rko.approve',
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _buildApproveButton(localizations),
                        ),
                      ),
                      _buildSupplierWidget(),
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
        AppLocalizations.of(context)!.translate('edit_outcoming_document') ??
            'Редактировать расход',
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
            color: !_isApproved
                ? const Color(0xFF4CAF50)
                : const Color(0xFFFFA500),
            onPressed: _isApproveLoading ? () {} : _toggleApproval,
          ),
        ),
        if (_isApproveLoading)
          Positioned(
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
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
            color: colors.shadow.withOpacity(0.08),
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
