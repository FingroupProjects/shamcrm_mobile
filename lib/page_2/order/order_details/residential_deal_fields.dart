import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/api/service/localization/localization_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield_deadline.dart';
import 'package:crm_task_manager/models/page_2/supplier_model.dart';
import 'package:crm_task_manager/page_2/order/order_details/residential_deal_store.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/required_field_slot.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/utils/identity_document_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class _PickOption {
  final String key;
  final String title;

  const _PickOption(this.key, this.title);

  @override
  bool operator ==(Object other) => other is _PickOption && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => title;
}

/// Поля собственника и рассрочки на экране «Новый заказ» вкладки «Сделка».
class ResidentialDealFields extends StatefulWidget {
  final double orderSum;
  final double? apartmentArea;
  final double? pricePerSqm;
  final int fillToken;
  final ValueChanged<double>? onTotalChanged;
  final Set<String> missingFields;
  final String? firstMissingField;
  final int errorPulse;
  final ValueChanged<String>? onEdited;
  final ValueChanged<String>? onDealTypeChanged;
  final ResidentialDealData? initialData;
  final List<String>? orderedKeys;
  final Map<String, Widget> externalFields;

  /// Доп. поле в конце блока цены и площади (например, «Срок бронирования»).
  final Widget? priceAreaExtra;

  const ResidentialDealFields({
    super.key,
    required this.orderSum,
    this.apartmentArea,
    this.pricePerSqm,
    this.fillToken = 0,
    this.onTotalChanged,
    this.missingFields = const {},
    this.firstMissingField,
    this.errorPulse = 0,
    this.onEdited,
    this.onDealTypeChanged,
    this.initialData,
    this.orderedKeys,
    this.externalFields = const {},
    this.priceAreaExtra,
  });

  @override
  ResidentialDealFieldsState createState() => ResidentialDealFieldsState();
}

class ResidentialDealFieldsState extends State<ResidentialDealFields> {
  final _ownerController = TextEditingController();
  final _passportController = TextEditingController();
  final _issuedByController = TextEditingController();
  final _innController = TextEditingController();
  // Ошибки формата паспорта/ИНН (см. IdentityDocumentRules)
  String? _passportFormatError;
  String? _innFormatError;
  final _addressController = TextEditingController();
  final _issueDateController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _pricePerSqmController = TextEditingController();
  final _areaController = TextEditingController();
  final _sumController = TextEditingController();
  final _downPaymentController = TextEditingController();
  final _monthsController = TextEditingController();
  final _installmentSumController = TextEditingController();
  final _monthlyController = TextEditingController();
  final _firstPaymentController = TextEditingController();
  final _barterAmountController = TextEditingController();
  final _barterNoteController = TextEditingController();

  String _gender = 'm';
  String _dealType = 'cash';
  bool _priceEdited = false;
  List<SupplierCurrency> _currencies = [];
  SupplierCurrency? _currency;
  bool _loadingCurrency = true;

  List<_PickOption> get _genders => [
        _PickOption('m', context.tr('chess_grid_res_gender_male', fallback: 'М')),
        _PickOption('f', context.tr('chess_grid_res_gender_female', fallback: 'Ж')),
      ];
  List<_PickOption> get _dealTypes => [
        _PickOption('cash', context.tr('chess_grid_deal_cash', fallback: 'Наличными')),
        _PickOption('installment',
            context.tr('chess_grid_deal_installment', fallback: 'Рассрочка')),
        _PickOption('mixed', context.tr('chess_grid_res_deal_mixed', fallback: 'Смешанные')),
      ];

  @override
  void initState() {
    super.initState();
    _firstPaymentController.text = DateFormat('dd/MM/yyyy').format(DateTime.now());
    _applyApartmentNumbers();
    _loadCurrencies();

    if (widget.initialData != null) {
      final d = widget.initialData!;
      if (d.ownerName.isNotEmpty) _ownerController.text = d.ownerName;
      if (d.gender.isNotEmpty) _gender = d.gender;
      if (d.passport.isNotEmpty) {
        _passportController.text =
            IdentityDocumentRules.normalizePassport(d.passport);
      }
      if (d.passportIssuedBy != null && d.passportIssuedBy!.isNotEmpty) {
        _issuedByController.text = d.passportIssuedBy!;
      }
      if (d.inn != null && d.inn! > 0) _innController.text = d.inn.toString();
      if (d.residenceAddress != null && d.residenceAddress!.isNotEmpty) {
        _addressController.text = d.residenceAddress!;
      }
      if (d.passportIssuedAt != null && d.passportIssuedAt!.isNotEmpty) {
        _issueDateController.text = _formatRawDateToUi(d.passportIssuedAt!);
      }
      if (d.passportExpiresAt != null && d.passportExpiresAt!.isNotEmpty) {
        _expiryDateController.text = _formatRawDateToUi(d.passportExpiresAt!);
      }
      if (d.ownerBirthDate != null && d.ownerBirthDate!.isNotEmpty) {
        _birthDateController.text = _formatRawDateToUi(d.ownerBirthDate!);
      }
      if (d.dealType.isNotEmpty) _dealType = d.dealType;
      if (d.downPayment != null && d.downPayment! > 0) {
        _downPaymentController.text = d.downPayment!.toStringAsFixed(0);
      }
      if (d.installmentMonths != null && d.installmentMonths! > 0) {
        _monthsController.text = d.installmentMonths.toString();
      }
      if (d.firstPaymentDate != null && d.firstPaymentDate!.isNotEmpty) {
        _firstPaymentController.text = _formatRawDateToUi(d.firstPaymentDate!);
      }
      if (d.barterAmount != null && d.barterAmount! > 0) {
        _barterAmountController.text = d.barterAmount!.toStringAsFixed(0);
      }
      if (d.barterNote != null && d.barterNote!.isNotEmpty) {
        _barterNoteController.text = d.barterNote!;
      }
      if (d.pricePerM2 != null && d.pricePerM2! > 0) {
        _pricePerSqmController.text = d.pricePerM2!.toStringAsFixed(0);
        _priceEdited = true;
      }
      _recalculate();
    }
  }

  String _formatRawDateToUi(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    try {
      if (t.contains('-')) {
        final parsed = DateTime.parse(t);
        final dt = parsed.isUtc ? parsed.toLocal() : parsed;
        return DateFormat('dd/MM/yyyy').format(dt);
      }
    } catch (_) {}
    return t;
  }

  @override
  void didUpdateWidget(covariant ResidentialDealFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fillToken != widget.fillToken) {
      _priceEdited = false;
    }
    if (oldWidget.orderSum != widget.orderSum ||
        oldWidget.apartmentArea != widget.apartmentArea ||
        oldWidget.pricePerSqm != widget.pricePerSqm ||
        oldWidget.fillToken != widget.fillToken) {
      _applyApartmentNumbers();
    }
  }

  @override
  void dispose() {
    _ownerController.dispose();
    _passportController.dispose();
    _issuedByController.dispose();
    _innController.dispose();
    _addressController.dispose();
    _issueDateController.dispose();
    _expiryDateController.dispose();
    _birthDateController.dispose();
    _pricePerSqmController.dispose();
    _areaController.dispose();
    _sumController.dispose();
    _downPaymentController.dispose();
    _monthsController.dispose();
    _installmentSumController.dispose();
    _monthlyController.dispose();
    _firstPaymentController.dispose();
    _barterAmountController.dispose();
    _barterNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrencies() async {
    try {
      final currencies = await ApiService().getCurrencies();
      final savedId = await LocalizationService.getCurrencyId();
      if (!mounted) return;
      final preferredId = widget.initialData?.currencyId ?? savedId;
      final preferredSymbol = widget.initialData?.cleanCurrencySymbol.trim() ?? '';
      SupplierCurrency? selected;
      for (final item in currencies) {
        if (item.id != null && item.id == preferredId) {
          selected = item;
          break;
        }
      }
      if (selected == null && preferredSymbol.isNotEmpty && preferredSymbol != '\$') {
        for (final item in currencies) {
          final symbol = (item.symbolCode ?? item.name ?? '').trim();
          if (symbol == preferredSymbol) {
            selected = item;
            break;
          }
        }
      }
      selected ??= currencies.isNotEmpty ? currencies.first : null;
      setState(() {
        _currencies = currencies.where((item) => item.id != null).toList();
        _currency = selected;
        _loadingCurrency = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCurrency = false);
    }
  }

  double _money(String raw) {
    return double.tryParse(raw.replaceAll(' ', '').replaceAll(',', '.')) ?? 0;
  }

  double get _area => widget.apartmentArea ?? 0;

  double get _barter => _dealType == 'mixed' ? _money(_barterAmountController.text) : 0;

  double get _payable => (widget.orderSum - _barter).clamp(0, double.infinity);

  void _applyApartmentNumbers() {
    final area = _area;
    _areaController.text = area > 0 ? area.toStringAsFixed(1) : '';
    if (!_priceEdited) {
      final fromApartment = widget.pricePerSqm ?? 0;
      if (fromApartment > 0) {
        _pricePerSqmController.text = fromApartment.toStringAsFixed(0);
      } else if (area > 0 && widget.orderSum > 0) {
        _pricePerSqmController.text = (widget.orderSum / area).toStringAsFixed(0);
      }
    }
    _sumController.text = widget.orderSum > 0 ? widget.orderSum.toStringAsFixed(0) : '0';
    _recalculate();
  }

  void _recalculate() {
    final down = _money(_downPaymentController.text);
    final months = int.tryParse(_monthsController.text.trim()) ?? 0;
    final installment = _dealType == 'cash' ? 0.0 : (_payable - down).clamp(0, double.infinity);
    final monthly = months > 0 ? installment / months : 0.0;
    _installmentSumController.text = installment.toStringAsFixed(0);
    _monthlyController.text = monthly > 0 ? monthly.toStringAsFixed(2) : '0';
  }

  DateTime? _parseUiDate(String text) {
    final value = text.trim();
    if (value.isEmpty) return null;
    try {
      return DateFormat('dd/MM/yyyy').parseStrict(value);
    } catch (_) {
      return null;
    }
  }

  String? _apiDate(TextEditingController controller) {
    final date = _parseUiDate(controller.text);
    if (date == null) return null;
    return DateFormat('yyyy-MM-dd').format(date);
  }

  bool get _needsSchedule {
    final down = _money(_downPaymentController.text);
    final installment = _dealType == 'cash' ? 0.0 : (_payable - down).clamp(0.0, double.infinity);
    return _dealType != 'cash' && installment > 0;
  }

  List<String> collectMissing() {
    return [
      if (_ownerController.text.trim().isEmpty) 'owner',
      if (_passportController.text.trim().isEmpty) 'passport',
      if (_currency?.id == null) 'currency',
      if (_needsSchedule && (int.tryParse(_monthsController.text.trim()) ?? 0) <= 0) 'months',
      if (_needsSchedule && _parseUiDate(_firstPaymentController.text) == null) 'firstPayment',
    ];
  }

  void _edited(String key) => widget.onEdited?.call(key);

  /// Предпросмотр графика до создания сделки. При нехватке срока или суммы показывает сообщение.
  Order? buildSchedulePreview({
    required String phone,
    String manager = '',
    Apartment? apartment,
  }) {
    final down = _money(_downPaymentController.text);
    final months = int.tryParse(_monthsController.text.trim()) ?? 0;
    final installment = _dealType == 'cash' ? 0.0 : (_payable - down).clamp(0.0, double.infinity);
    if (_dealType == 'mixed' && _barter > widget.orderSum) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_res_barter_exceeds_sum', fallback: 'Оценка бартера не может быть больше суммы сделки'),
        isSuccess: false,
      );
      return null;
    }
    if (down > _payable) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_res_down_exceeds_balance', fallback: 'Первоначальный взнос больше остатка сделки'),
        isSuccess: false,
      );
      return null;
    }
    if (months <= 0 || installment <= 0) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_res_schedule_need_term', fallback: 'Укажите срок и сумму рассрочки, чтобы открыть шаблон графика'),
        isSuccess: false,
      );
      return null;
    }
    final owner = _ownerController.text.trim();
    final note = _barterNoteController.text.trim();
    return Order(
      id: context.tr('chess_grid_res_preview', fallback: 'Предпросмотр'),
      complexId: apartment?.complexId ?? 1,
      apartmentId: apartment?.id,
      buyerName: owner.isEmpty
          ? context.tr('chess_grid_res_owner', fallback: 'Собственник')
          : owner,
      buyerPhone: phone,
      buyerEmail: '',
      manager: manager.trim().isEmpty
          ? context.tr('manager', fallback: 'Менеджер')
          : manager.trim(),
      dealType: _dealType == 'mixed' ? DealType.mixed : DealType.installment,
      price: widget.orderSum,
      status: OrderStatus.inProgress,
      currency: _currency?.symbolCode ?? _currency?.name,
      ownerFullName: owner.isEmpty ? null : owner,
      paymentDetails: PaymentDetails(
        downPayment: down,
        months: months,
        installmentSum: installment,
        monthlyPayment: installment / months,
        barterSubject: note.isEmpty ? null : note,
        barterAmount: _barter,
        schedule: PaymentDetails.generateSchedule(
          totalInstallmentSum: installment,
          months: months,
          firstDueDate: _parseUiDate(_firstPaymentController.text),
        ),
      ),
    );
  }

  Widget _required(String key, Widget child) {
    return RequiredFieldSlot(
      invalid: widget.missingFields.contains(key),
      focus: widget.firstMissingField == key,
      pulse: widget.errorPulse,
      message: AppLocalizations.of(context)?.translate('field_required') ??
          'Поле обязательно для заполнения',
      child: child,
    );
  }

  /// Возвращает поля для POST /order. При ошибке показывает сообщение и возвращает null.
  Map<String, dynamic>? buildPayload() {
    final owner = _ownerController.text.trim();
    final passport =
        IdentityDocumentRules.normalizePassport(_passportController.text);
    final passportError = IdentityDocumentRules.validatePassport(passport);
    final innError = IdentityDocumentRules.validateInn(_innController.text);
    if (passportError != null || innError != null) {
      setState(() {
        _passportFormatError = passportError;
        _innFormatError = innError;
      });
      showCustomSnackBar(
        context: context,
        message: passportError ?? innError!,
        isSuccess: false,
      );
      return null;
    }
    final down = _money(_downPaymentController.text);
    final months = int.tryParse(_monthsController.text.trim()) ?? 0;
    final needsSchedule = _needsSchedule;

    if (_dealType == 'mixed' && _barter > widget.orderSum) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_res_barter_exceeds_sum', fallback: 'Оценка бартера не может быть больше суммы сделки'),
        isSuccess: false,
      );
      return null;
    }
    if (_dealType != 'cash' && down > _payable) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_res_down_exceeds_balance', fallback: 'Первоначальный взнос больше остатка сделки'),
        isSuccess: false,
      );
      return null;
    }
    if (collectMissing().isNotEmpty || _currency?.id == null) return null;

    final payload = <String, dynamic>{
      'owner_name': owner,
      'gender': _gender,
      'passport': passport,
      'deal_type': _dealType,
      'currency_id': _currency!.id,
      'currency_symbol': _currency?.symbolCode ?? _currency?.name,
      'price_per_m2': _money(_pricePerSqmController.text),
    };

    final issuedBy = _issuedByController.text.trim();
    if (issuedBy.isNotEmpty) payload['passport_issued_by'] = issuedBy;
    final issuedAt = _apiDate(_issueDateController);
    if (issuedAt != null) payload['passport_issued_at'] = issuedAt;
    final expiresAt = _apiDate(_expiryDateController);
    if (expiresAt != null) payload['passport_expires_at'] = expiresAt;
    final birth = _apiDate(_birthDateController);
    if (birth != null) payload['owner_birth_date'] = birth;
    final inn = int.tryParse(_innController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (inn != null) payload['inn'] = inn;
    final address = _addressController.text.trim();
    if (address.isNotEmpty) payload['residence_address'] = address;
    if (_area > 0) payload['total_area'] = _area;

    if (_dealType == 'mixed' && _barter > 0) {
      payload['barter_amount'] = _barter;
      final note = _barterNoteController.text.trim();
      if (note.isNotEmpty) payload['barter_note'] = note;
    }
    if (_dealType != 'cash' && (needsSchedule || down > 0)) {
      payload['down_payment'] = down;
    }
    if (needsSchedule) {
      payload['installment_months'] = months;
      payload['first_payment_date'] = _apiDate(_firstPaymentController);
    }
    return payload;
  }

  Widget? _builtinField(String key) {
    switch (key) {
      case 'owner':
        return _required(
          'owner',
          CustomTextField(
            controller: _ownerController,
            hintText: context.tr('chess_grid_res_enter_owner_name', fallback: 'Введите ФИО собственника'),
            label: context.tr('chess_grid_res_owner_name', fallback: 'ФИО собственника'),
            hasError: widget.missingFields.contains('owner'),
            onChanged: (value) {
              if (value.trim().isNotEmpty) _edited('owner');
            },
          ),
        );
      case 'gender':
        return _dropdown(
          label: context.tr('chess_grid_res_gender', fallback: 'Пол'),
          hint: context.tr('chess_grid_res_select_gender', fallback: 'Выберите пол'),
          items: _genders,
          selectedKey: _gender,
          onChanged: (value) => setState(() => _gender = value),
        );
      case 'passport':
        return _required(
          'passport',
          CustomTextField(
            controller: _passportController,
            hintText: IdentityDocumentRules.passportHint,
            label: context.tr('chess_grid_res_passport_series_number', fallback: 'Паспорт (серия и номер)'),
            hasError: widget.missingFields.contains('passport') ||
                _passportFormatError != null,
            errorText: _passportFormatError,
            keyboardType: TextInputType.visiblePassword,
            inputFormatters: IdentityDocumentRules.passportFormatters,
            onChanged: (value) {
              if (_passportFormatError != null) {
                setState(() => _passportFormatError = null);
              }
              if (value.trim().isNotEmpty) _edited('passport');
            },
          ),
        );
      case 'issue_place':
        return CustomTextField(
          controller: _issuedByController,
          hintText: context.tr('chess_grid_res_issued_by_hint', fallback: 'Кем выдан паспорт'),
          label: context.tr('chess_grid_res_issue_place', fallback: 'Место выдачи'),
        );
      case 'inn':
        return CustomTextField(
          controller: _innController,
          hintText: context.tr('chess_grid_res_enter_inn', fallback: 'Введите ИНН / ПИНФЛ'),
          label: context.tr('inn', fallback: 'ИНН'),
          keyboardType: TextInputType.number,
          inputFormatters: IdentityDocumentRules.innFormatters,
          hasError: _innFormatError != null,
          errorText: _innFormatError,
          onChanged: (_) {
            if (_innFormatError != null) setState(() => _innFormatError = null);
          },
        );
      case 'address':
        return CustomTextField(
          controller: _addressController,
          hintText: context.tr('chess_grid_res_enter_address', fallback: 'Введите адрес проживания'),
          label: context.tr('chess_grid_res_address', fallback: 'Адрес проживания'),
        );
      case 'passport_dates':
        return Column(
          children: [
            CustomTextFieldDate(
              controller: _issueDateController,
              label: context.tr('chess_grid_res_issue_date', fallback: 'Дата выдачи'),
            ),
            const SizedBox(height: 8),
            CustomTextFieldDate(
              controller: _expiryDateController,
              label: context.tr('chess_grid_res_expiry_date', fallback: 'Срок действия'),
            ),
          ],
        );
      case 'birth':
        return CustomTextFieldDate(
          controller: _birthDateController,
          label: context.tr('chess_grid_res_owner_birth_date', fallback: 'Дата рождения собственника'),
        );
      case 'price_area':
        return Column(
          children: [
            CustomTextField(
              controller: _pricePerSqmController,
              hintText: context.tr('chess_grid_price_per_sqm', fallback: 'Цена за м²'),
              label: context.tr('chess_grid_res_price_per_square', fallback: 'Цена за квадрат'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (value) {
                setState(() => _priceEdited = true);
                final area = _area;
                if (area <= 0) return;
                widget.onTotalChanged?.call(_money(value) * area);
              },
            ),
            const SizedBox(height: 8),
            CustomTextField(
              controller: _areaController,
              hintText: context.tr('chess_grid_res_from_apartment', fallback: 'Из выбранной квартиры'),
              label: context.tr('chess_grid_total_area', fallback: 'Общая площадь'),
              readOnly: true,
            ),
            if (widget.priceAreaExtra != null) ...[
              const SizedBox(height: 8),
              widget.priceAreaExtra!,
            ],
          ],
        );
      case 'deal_type':
        return _dropdown(
          label: context.tr('chess_grid_res_deal_type', fallback: 'Тип сделки'),
          hint: context.tr('chess_grid_res_select_deal_type', fallback: 'Выберите тип сделки'),
          items: _dealTypes,
          selectedKey: _dealType,
          onChanged: (value) {
            setState(() {
              _dealType = value;
              _recalculate();
            });
            widget.onDealTypeChanged?.call(value);
          },
        );
      case 'sum':
        return CustomTextField(
          controller: _sumController,
          hintText: '0',
          label: context.tr('chess_grid_sum', fallback: 'Сумма'),
          readOnly: true,
        );
      case 'barter':
        if (_dealType != 'mixed') return null;
        return Column(
          children: [
            CustomTextField(
              controller: _barterAmountController,
              hintText: '0',
              label: context.tr('chess_grid_res_barter_value', fallback: 'Оценка бартера'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(_recalculate),
            ),
            const SizedBox(height: 8),
            CustomTextField(
              controller: _barterNoteController,
              hintText: context.tr('chess_grid_res_barter_note_hint', fallback: 'Старая квартира, машина'),
              label: context.tr('chess_grid_res_barter_note', fallback: 'Что отдают в бартер'),
            ),
          ],
        );
      case 'installment':
        if (_dealType == 'cash') return null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextField(
              controller: _downPaymentController,
              hintText: '0',
              label: context.tr('chess_grid_down_payment', fallback: 'Первоначальный взнос'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(_recalculate),
            ),
            const SizedBox(height: 8),
            _required(
              'months',
              CustomTextField(
                controller: _monthsController,
                hintText: context.tr('chess_grid_res_enter_term', fallback: 'Введите срок'),
                label: context.tr('chess_grid_installment_period', fallback: 'Срок рассрочки'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                hasError: widget.missingFields.contains('months'),
                onChanged: (value) {
                  if ((int.tryParse(value.trim()) ?? 0) > 0) _edited('months');
                  setState(_recalculate);
                },
              ),
            ),
            const SizedBox(height: 8),
            CustomTextField(
              controller: _installmentSumController,
              hintText: '0',
              label: context.tr('chess_grid_res_installment_sum', fallback: 'Сумма рассрочки'),
              readOnly: true,
            ),
            const SizedBox(height: 8),
            CustomTextField(
              controller: _monthlyController,
              hintText: '0',
              label: context.tr('chess_grid_res_monthly_payment', fallback: 'Ежемесячная оплата'),
              readOnly: true,
            ),
            const SizedBox(height: 8),
            _required(
              'firstPayment',
              CustomTextFieldDate(
                controller: _firstPaymentController,
                label: context.tr('chess_grid_res_first_payment_date', fallback: 'Дата первого платежа'),
                hasError: widget.missingFields.contains('firstPayment'),
                onDateSelected: (_) => _edited('firstPayment'),
              ),
            ),
          ],
        );
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = widget.orderedKeys;
    if (keys != null) {
      final children = <Widget>[];
      for (final key in keys) {
        final field = widget.externalFields[key] ?? _builtinField(key);
        if (field == null) continue;
        if (children.isNotEmpty) children.add(const SizedBox(height: 8));
        children.add(field);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    final showInstallment = _dealType != 'cash';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        _required(
          'owner',
          CustomTextField(
            controller: _ownerController,
            hintText: context.tr('chess_grid_res_enter_owner_name', fallback: 'Введите ФИО собственника'),
            label: context.tr('chess_grid_res_owner_name', fallback: 'ФИО собственника'),
            hasError: widget.missingFields.contains('owner'),
            onChanged: (value) {
              if (value.trim().isNotEmpty) _edited('owner');
            },
          ),
        ),
        const SizedBox(height: 8),
        _dropdown(
          label: context.tr('chess_grid_res_gender', fallback: 'Пол'),
          hint: context.tr('chess_grid_res_select_gender', fallback: 'Выберите пол'),
          items: _genders,
          selectedKey: _gender,
          onChanged: (key) => setState(() => _gender = key),
        ),
        const SizedBox(height: 8),
        _required(
          'passport',
          CustomTextField(
            controller: _passportController,
            hintText: IdentityDocumentRules.passportHint,
            label: context.tr('chess_grid_res_passport_series_number', fallback: 'Паспорт (серия и номер)'),
            hasError: widget.missingFields.contains('passport') ||
                _passportFormatError != null,
            errorText: _passportFormatError,
            keyboardType: TextInputType.visiblePassword,
            inputFormatters: IdentityDocumentRules.passportFormatters,
            onChanged: (value) {
              if (_passportFormatError != null) {
                setState(() => _passportFormatError = null);
              }
              if (value.trim().isNotEmpty) _edited('passport');
            },
          ),
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _issuedByController,
          hintText: context.tr('chess_grid_res_issued_by_hint', fallback: 'Кем выдан паспорт'),
          label: context.tr('chess_grid_res_issue_place', fallback: 'Место выдачи'),
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _innController,
          hintText: context.tr('chess_grid_res_enter_inn', fallback: 'Введите ИНН / ПИНФЛ'),
          label: context.tr('inn', fallback: 'ИНН'),
          keyboardType: TextInputType.number,
          inputFormatters: IdentityDocumentRules.innFormatters,
          hasError: _innFormatError != null,
          errorText: _innFormatError,
          onChanged: (_) {
            if (_innFormatError != null) setState(() => _innFormatError = null);
          },
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _addressController,
          hintText: context.tr('chess_grid_res_enter_address', fallback: 'Введите адрес проживания'),
          label: context.tr('chess_grid_res_address', fallback: 'Адрес проживания'),
        ),
        const SizedBox(height: 8),
        CustomTextFieldDate(
          controller: _issueDateController,
          label: context.tr('chess_grid_res_issue_date', fallback: 'Дата выдачи'),
        ),
        const SizedBox(height: 8),
        CustomTextFieldDate(
          controller: _expiryDateController,
          label: context.tr('chess_grid_res_expiry_date', fallback: 'Срок действия'),
        ),
        const SizedBox(height: 8),
        CustomTextFieldDate(
          controller: _birthDateController,
          label: context.tr('chess_grid_res_owner_birth_date', fallback: 'Дата рождения собственника'),
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _pricePerSqmController,
          hintText: context.tr('chess_grid_price_per_sqm', fallback: 'Цена за м²'),
          label: context.tr('chess_grid_res_price_per_square', fallback: 'Цена за квадрат'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (value) {
            setState(() => _priceEdited = true);
            final area = _area;
            if (area <= 0) return;
            widget.onTotalChanged?.call(_money(value) * area);
          },
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _areaController,
          hintText: context.tr('chess_grid_res_from_apartment', fallback: 'Из выбранной квартиры'),
          label: context.tr('chess_grid_total_area', fallback: 'Общая площадь'),
          readOnly: true,
        ),
        const SizedBox(height: 8),
        _dropdown(
          label: context.tr('chess_grid_res_deal_type', fallback: 'Тип сделки'),
          hint: context.tr('chess_grid_res_select_deal_type', fallback: 'Выберите тип сделки'),
          items: _dealTypes,
          selectedKey: _dealType,
          onChanged: (key) {
            setState(() {
              _dealType = key;
              _recalculate();
            });
            widget.onDealTypeChanged?.call(key);
          },
        ),
        const SizedBox(height: 8),
        CustomTextField(
          controller: _sumController,
          hintText: '0',
          label: context.tr('chess_grid_sum', fallback: 'Сумма'),
          readOnly: true,
        ),
        // Поле валюты в шахматке пока не показываем.
        // const SizedBox(height: 8),
        // _required('currency', _currencyDropdown()),
        if (_dealType == 'mixed') ...[
          const SizedBox(height: 8),
          CustomTextField(
            controller: _barterAmountController,
            hintText: '0',
            label: context.tr('chess_grid_res_barter_value', fallback: 'Оценка бартера'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(_recalculate),
          ),
          const SizedBox(height: 8),
          CustomTextField(
            controller: _barterNoteController,
            hintText: context.tr('chess_grid_res_barter_note_hint', fallback: 'Старая квартира, машина'),
            label: context.tr('chess_grid_res_barter_note', fallback: 'Что отдают в бартер'),
          ),
        ],
        if (showInstallment) ...[
          const SizedBox(height: 8),
          CustomTextField(
            controller: _downPaymentController,
            hintText: '0',
            label: context.tr('chess_grid_down_payment', fallback: 'Первоначальный взнос'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(_recalculate),
          ),
          const SizedBox(height: 8),
          _required(
            'months',
            CustomTextField(
              controller: _monthsController,
              hintText: context.tr('chess_grid_res_enter_term', fallback: 'Введите срок'),
              label: context.tr('chess_grid_installment_period', fallback: 'Срок рассрочки'),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              hasError: widget.missingFields.contains('months'),
              onChanged: (value) {
                if ((int.tryParse(value.trim()) ?? 0) > 0) _edited('months');
                setState(_recalculate);
              },
            ),
          ),
          const SizedBox(height: 8),
          CustomTextField(
            controller: _installmentSumController,
            hintText: '0',
            label: context.tr('chess_grid_res_installment_sum', fallback: 'Сумма рассрочки'),
            readOnly: true,
          ),
          const SizedBox(height: 8),
          CustomTextField(
            controller: _monthlyController,
            hintText: '0',
            label: context.tr('chess_grid_res_monthly_payment', fallback: 'Ежемесячная оплата'),
            readOnly: true,
          ),
          const SizedBox(height: 8),
          _required(
            'firstPayment',
            CustomTextFieldDate(
              controller: _firstPaymentController,
              label: context.tr('chess_grid_res_first_payment_date', fallback: 'Дата первого платежа'),
              hasError: widget.missingFields.contains('firstPayment'),
              onDateSelected: (_) => _edited('firstPayment'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _dropdown({
    required String label,
    required String hint,
    required List<_PickOption> items,
    required String selectedKey,
    required ValueChanged<String> onChanged,
  }) {
    final colors = context.appColors;
    final selected = items.cast<_PickOption?>().firstWhere(
          (item) => item!.key == selectedKey,
          orElse: () => null,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.appTextStyles.bodyMd.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        CustomDropdown<_PickOption>.search(
          key: ValueKey('$label-$selectedKey'),
          items: items,
          initialItem: selected,
          excludeSelected: false,
          canClear: false,
          overlayHeight: 280,
          searchHintText: context.tr('chess_grid_search', fallback: 'Поиск'),
          noResultFoundText: context.tr('chess_grid_nothing_found', fallback: 'Ничего не найдено'),
          listItemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: AppFieldStyle.dropdownDecoration(context),
          listItemBuilder: (context, item, isSelected, onItemSelect) => Text(
            item.title,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'Gilroy',
            ),
          ),
          headerBuilder: (context, selectedItem, enabled) => Text(
            selectedItem.title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'Gilroy',
              color: colors.textPrimary,
            ),
          ),
          hintBuilder: (context, hintText, enabled) => Text(
            hint,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'Gilroy',
              color: colors.textSecondary,
            ),
          ),
          onChanged: (value) {
            if (value != null) onChanged(value.key);
          },
        ),
      ],
    );
  }

  // Поле валюты в шахматке пока скрыто.
  // ignore: unused_element
  Widget _currencyDropdown() {
    final colors = context.appColors;
    SupplierCurrency? selected;
    for (final currency in _currencies) {
      if (currency.id != null && currency.id == _currency?.id) {
        selected = currency;
        break;
      }
    }
    String title(SupplierCurrency? currency) {
      final name = currency?.name?.trim() ?? '';
      if (name.isNotEmpty) return name;
      return currency?.symbolCode?.trim() ?? '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('chess_grid_res_currency_type', fallback: 'Тип валюты'),
          style: context.appTextStyles.bodyMd.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        if (_loadingCurrency)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: colors.fieldBg,
              borderRadius: AppFieldStyle.radius,
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Text(
              context.tr('loading', fallback: 'Загрузка...'),
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          )
        else
          CustomDropdown<SupplierCurrency>.search(
            key: ValueKey('deal-currency-${selected?.id}-${_currencies.length}'),
            items: _currencies,
            initialItem: selected,
            enabled: _currencies.isNotEmpty,
            excludeSelected: false,
            canClear: false,
            overlayHeight: 280,
            searchHintText: context.tr('chess_grid_search', fallback: 'Поиск'),
            noResultFoundText: context.tr('chess_grid_nothing_found', fallback: 'Ничего не найдено'),
            listItemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: AppFieldStyle.dropdownDecoration(
              context,
              hasError: widget.missingFields.contains('currency'),
            ),
            listItemBuilder: (context, item, isSelected, onItemSelect) => Text(
              title(item),
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
                fontFamily: 'Gilroy',
              ),
            ),
            headerBuilder: (context, selectedItem, enabled) => Text(
              title(selectedItem),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                fontFamily: 'Gilroy',
                color: colors.textPrimary,
              ),
            ),
            hintBuilder: (context, hint, enabled) => Text(
              context.tr('select_currency', fallback: 'Выберите валюту'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                fontFamily: 'Gilroy',
                color: colors.textSecondary,
              ),
            ),
            onChanged: (value) {
              if (value == null) return;
              setState(() => _currency = value);
              _edited('currency');
            },
          ),
      ],
    );
  }
}
