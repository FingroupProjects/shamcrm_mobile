import 'dart:convert';

import 'package:crm_task_manager/models/common/file_helper.dart';
import 'package:crm_task_manager/widgets/add_file_tile.dart';
import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield_deadline.dart';
import 'package:intl/intl.dart';
import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:crm_task_manager/custom_widget/custom_button.dart';
import 'package:crm_task_manager/custom_widget/custom_create_field_widget.dart';
import 'package:crm_task_manager/custom_widget/custom_phone_number_input.dart';
import 'package:crm_task_manager/custom_widget/file_picker_dialog.dart';
import 'package:crm_task_manager/custom_widget/file_utils.dart';
import 'package:crm_task_manager/models/field/field_configuration.dart';
import 'package:crm_task_manager/models/field/main_field_model.dart';
import 'package:crm_task_manager/models/lead/lead_list_model.dart';
import 'package:crm_task_manager/models/lead/manager_model.dart';
import 'package:crm_task_manager/models/page_2/order_status_model.dart';
import 'package:crm_task_manager/models/page_2/goods_model.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';
import 'package:crm_task_manager/page_2/order/order_details/residential_deal_fields.dart';
import 'package:crm_task_manager/page_2/order/order_details/residential_deal_store.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart' hide Order, OrderStatus;
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_deal_goods_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/payment_schedule_sheet.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details/lead_with_manager.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details/manager_for_lead.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/add_custom_directory_dialog.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/custom_field_model.dart' as crm_fields;
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/lead_create_custom.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/main_field_dropdown_widget.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/required_field_slot.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/booking_term_select.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StatusOption {
  final int id;
  final String title;

  const _StatusOption(this.id, this.title);

  @override
  bool operator ==(Object other) => other is _StatusOption && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => title;
}

class _DealFormSlot {
  final String key;
  final String title;
  final bool active;
  final bool custom;
  final bool directory;
  final int? configId;

  const _DealFormSlot({
    required this.key,
    required this.title,
    required this.active,
    this.custom = false,
    this.directory = false,
    this.configId,
  });

  _DealFormSlot copyWith({bool? active}) {
    return _DealFormSlot(
      key: key,
      title: title,
      active: active ?? this.active,
      custom: custom,
      directory: directory,
      configId: configId,
    );
  }

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'active': active,
        'custom': custom,
        'directory': directory,
        'configId': configId,
      };

  factory _DealFormSlot.fromJson(Map<String, dynamic> json) {
    return _DealFormSlot(
      key: json['key']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      active: json['active'] != false,
      custom: json['custom'] == true,
      directory: json['directory'] == true,
      configId: json['configId'] is int
          ? json['configId'] as int
          : int.tryParse('${json['configId']}'),
    );
  }
}

/// Форма «Новая сделка» / «Редактирование» для вкладки «Сделки» в шахматке.
/// Порядок полей общий со сделкой из квартиры.
class NewChessDealScreen extends StatefulWidget {
  final Order? existingOrder;
  final ResidentialDealData? existingData;

  /// Статус по умолчанию для новой сделки — открытая вкладка статуса.
  final int? initialStatusId;

  const NewChessDealScreen({
    super.key,
    this.existingOrder,
    this.existingData,
    this.initialStatusId,
  });

  bool get isEdit => existingOrder != null;

  @override
  State<NewChessDealScreen> createState() => _NewChessDealScreenState();
}

class _NewChessDealScreenState extends State<NewChessDealScreen> {
  final _residentialKey = GlobalKey<ResidentialDealFieldsState>();
  final _phoneController = TextEditingController();
  final _bookingUntilController = TextEditingController();
  final _api = ApiService();
  // tojsokhtmontj: срок брони выбирают из «3 / 10 дней» (как на вебе).
  bool _isTojsokhtmontjTenant = false;
  int? _bookingTermDays;

  String? _leadId;
  String? _managerId;
  int? _statusId;
  String _managerName = '';
  // ignore: unused_field
  String _dealType = 'cash';
  List<OrderStatus> _statuses = [];
  bool _loadingStatuses = true;
  bool _saving = false;
  Set<String> _missingFields = {};
  String? _firstMissingField;
  int _fieldErrorPulse = 0;

  String _phone = '';
  Country? _phoneCountry;
  int _phoneRevision = 0;

  int? _goodId;
  int? _variantId;
  Apartment? _apartment;
  String? _loadedGoodName;
  double _sum = 0;
  double? _area;
  double? _pricePerSqm;
  int _fillToken = 0;
  final List<OrderFile> _existingFiles = [];
  final List<PickedFileInfo> _newFiles = [];
  final bool _isDownloading = false;
  final Map<int, double> _downloadProgress = {};

  static const _fieldLayoutKey = 'chess_deal_form_fields_v1';
  static const _fieldTable = 'orders';
  static const _lockedFieldKeys = {'client', 'manager', 'status', 'owner', 'phone', 'passport'};
  static const _builtinFields = <(String, String)>[
    ('client', 'Клиент'),
    ('manager', 'Менеджер'),
    ('status', 'Статус'),
    ('owner', 'ФИО собственника'),
    ('phone', 'Телефон'),
    ('gender', 'Пол'),
    ('passport', 'Паспорт'),
    ('issue_place', 'Место выдачи'),
    ('inn', 'ИНН'),
    ('address', 'Адрес проживания'),
    ('passport_dates', 'Даты паспорта'),
    ('birth', 'Дата рождения'),
    ('price_area', 'Цена и площадь'),
    ('deal_type', 'Тип сделки'),
    ('sum', 'Сумма'),
    ('barter', 'Бартер'),
    ('installment', 'Рассрочка'),
  ];

  static const _builtinFieldL10nKeys = <String, String>{
    'client': 'client_label',
    'manager': 'manager',
    'status': 'chess_grid_status',
    'owner': 'chess_grid_res_owner_name',
    'phone': 'chess_grid_phone',
    'gender': 'chess_grid_res_gender',
    'passport': 'chess_grid_passport',
    'issue_place': 'chess_grid_res_issue_place',
    'inn': 'inn',
    'address': 'chess_grid_res_address',
    'passport_dates': 'chess_grid_res_passport_dates',
    'birth': 'birth_date',
    'price_area': 'chess_grid_res_price_and_area',
    'deal_type': 'chess_grid_res_deal_type',
    'sum': 'chess_grid_sum',
    'barter': 'chess_grid_res_barter',
    'installment': 'chess_grid_deal_installment',
  };

  /// Название встроенного поля на языке интерфейса (русское — fallback).
  String _builtinFieldTitle(_DealFormSlot slot) {
    final key = _builtinFieldL10nKeys[slot.key];
    if (key == null) return slot.title;
    return context.tr(key, fallback: slot.title);
  }

  final GlobalKey _addFieldButtonKey = GlobalKey();
  final List<crm_fields.CustomField> _crmFields = [];
  List<FieldConfiguration> _fieldConfigurations = [];
  List<_DealFormSlot> _fieldSlots = [
    for (final field in _builtinFields)
      _DealFormSlot(key: field.$1, title: field.$2, active: true),
  ];
  List<_DealFormSlot>? _fieldSlotsBackup;
  bool _isSettingsMode = false;
  bool _isSavingFieldOrder = false;

  @override
  void initState() {
    super.initState();
    _api.isTojsokhtmontjTenant().then((value) {
      if (mounted && value) setState(() => _isTojsokhtmontjTenant = true);
    });
    _initFromExisting();
    _loadStatuses();
    _hydrateApartment();
    _loadDealFieldLayout();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _bookingUntilController.dispose();
    for (final field in _crmFields) {
      field.dispose();
    }
    super.dispose();
  }

  /// Срок бронирования лежит в блоке цены и площади:
  /// отправляем, только если блок включён и поле заполнено.
  String? get _bookingUntilValue {
    final enabled =
        _fieldSlots.any((slot) => slot.key == 'price_area' && slot.active);
    if (!enabled) return null;
    // tojsokhtmontj шлёт booking_days вместо даты.
    if (_isTojsokhtmontjTenant) return null;
    final text = _bookingUntilController.text.trim();
    if (text.isEmpty) return null;
    try {
      final date = DateFormat('dd/MM/yyyy').parseStrict(text);
      return DateFormat('yyyy-MM-dd').format(date);
    } catch (_) {
      return null;
    }
  }

  /// tojsokhtmontj: срок брони числом дней (3 / 10), если блок включён и срок выбран.
  int? get _bookingDaysValue {
    if (!_isTojsokhtmontjTenant) return null;
    final enabled =
        _fieldSlots.any((slot) => slot.key == 'price_area' && slot.active);
    return enabled ? _bookingTermDays : null;
  }

  /// booking_days с сервера (3 / 10) → выбранный срок в селекте.
  static int? _bookingDaysFrom(dynamic raw) {
    final days = int.tryParse(raw?.toString().trim() ?? '');
    return (days != null && days > 0) ? days : null;
  }

  /// Дата с сервера (yyyy-MM-dd или ISO) → dd/MM/yyyy для поля даты.
  String _bookingDateForUi(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return '';
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return '';
    final local = parsed.isUtc ? parsed.toLocal() : parsed;
    return DateFormat('dd/MM/yyyy').format(local);
  }

  String? _nonEmpty(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  void _initFromExisting() {
    final order = widget.existingOrder;
    final data = widget.existingData;
    if (order == null && data == null) return;

    if (order != null) {
      _bookingUntilController.text =
          _bookingDateForUi(order.rawJson?['booking_until']);
      _bookingTermDays = _bookingDaysFrom(order.rawJson?['booking_days']);
      _leadId = order.lead.id.toString();
      _statusId = order.orderStatus.id;
      if (order.manager != null) {
        _managerId = order.manager!.id.toString();
        _managerName = order.manager!.name;
      }
      final phone = order.phone.trim();
      if (phone.isNotEmpty) {
        _phone = phone;
        final parsed = parsePhoneCountryAndNumber(phone);
        _phoneCountry = parsed.country;
        _phoneController.text = parsed.localNumber;
        _phoneRevision++;
      }
      if (order.sum != null && order.sum! > 0) {
        _sum = order.sum!;
      }
      _existingFiles.addAll(order.files);
      if (order.goods.isNotEmpty) {
        final g = order.goods.first;
        _goodId = g.good.id > 0 ? g.good.id : (g.goodId > 0 ? g.goodId : null);
        _variantId = g.goodId > 0 ? g.goodId : null;
      }
    }

    if (data != null) {
      if (data.goodId != null && _goodId == null) {
        _goodId = data.goodId;
      }
      if (data.variantId != null && _variantId == null) {
        _variantId = data.variantId;
      }
      if (data.sum != null && data.sum! > 0) {
        _sum = data.sum!;
      }
      if (data.totalArea != null && data.totalArea! > 0) {
        _area = data.totalArea;
      }
      if (data.pricePerM2 != null && data.pricePerM2! > 0) {
        _pricePerSqm = data.pricePerM2;
      }
      if (data.dealType.isNotEmpty) {
        _dealType = data.dealType;
      }
      _loadedGoodName = _nonEmpty(data.goodName);
    }

    _loadedGoodName ??= _goodNameFromOrder(order);
  }

  String? _goodNameFromOrder(Order? order) {
    if (order == null || order.goods.isEmpty) return null;
    return _nonEmpty(order.goods.first.getCorrectGoodName());
  }

  Future<void> _hydrateApartment() async {
    if (!widget.isEdit || _apartment != null) return;
    final id = _goodId;
    if (id == null || id <= 0) return;
    try {
      final goods = await _api.getGoodsById(id);
      if (!mounted || goods.isEmpty) return;
      final good = goods.first;
      final name = _nonEmpty(good.name);
      final variantId = (good.variants != null && good.variants!.isNotEmpty)
          ? good.variants!.first.id
          : null;
      final apartment = _apartmentFromGood(good);
      setState(() {
        if (name != null) _loadedGoodName = name;
        if ((_variantId == null || _variantId! <= 0) &&
            variantId != null &&
            variantId > 0) {
          _variantId = variantId;
        }
        if (apartment != null) {
          _apartment = apartment;
          if ((_area == null || _area! <= 0) && apartment.totalArea > 0) {
            _area = apartment.totalArea;
          }
          if ((_pricePerSqm == null || _pricePerSqm! <= 0) &&
              apartment.pricePerSqm > 0) {
            _pricePerSqm = apartment.pricePerSqm;
          }
          _fillToken++;
        }
      });
    } catch (_) {}
  }

  Apartment? _apartmentFromGood(Goods good) {
    if (good.attributes.isEmpty) return null;
    final json = <String, dynamic>{
      'id': good.id,
      'name': good.name,
      'attributes': good.attributes
          .map((item) => {'name': item.name, 'value': item.value})
          .toList(),
      if (_area != null && _area! > 0) 'total_area': _area,
      if (_pricePerSqm != null && _pricePerSqm! > 0) 'price_per_m2': _pricePerSqm,
      if (_sum > 0) 'price': _sum,
      if (_nonEmpty(widget.existingData?.buildingName) != null)
        'building_name': widget.existingData!.buildingName,
      if (_variantId != null && _variantId! > 0) 'variant_id': _variantId,
      if (good.variants != null && good.variants!.isNotEmpty)
        'variants': good.variants!.map((variant) => {'id': variant.id}).toList(),
    };
    final apartment = Apartment.fromGood(json);
    if (apartment.id <= 0 && _nonEmpty(apartment.number) == null) return null;
    return apartment;
  }

  Future<void> _loadStatuses() async {
    try {
      final statuses = await _api.getOrderStatuses();
      if (!mounted) return;
      setState(() {
        _statuses = statuses;
        if (_statusId == null && statuses.isNotEmpty) {
          // Создаём из вкладки «Успешно» — сразу «Успешно», а не первый статус
          final initial = widget.initialStatusId;
          _statusId = initial != null && statuses.any((s) => s.id == initial)
              ? initial
              : statuses.first.id;
        }
        _loadingStatuses = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingStatuses = false);
    }
  }

  Future<void> _onLeadSelected(LeadData lead) async {
    var phone = (lead.phone ?? '').trim();
    if (phone.isEmpty) {
      try {
        final card = await _api.getLeadById(lead.id);
        if (!mounted) return;
        final cardPhone = (card.phone ?? '').trim();
        final whatsApp = (card.whatsApp ?? '').trim();
        phone = cardPhone.isNotEmpty ? cardPhone : whatsApp;
      } catch (_) {}
    }
    if (!mounted) return;
    final parsed = parsePhoneCountryAndNumber(phone);
    setState(() {
      _leadId = lead.id.toString();
      if (lead.managerId != null) _managerId = lead.managerId.toString();
      _missingFields.remove('lead');
      if (_managerId != null) _missingFields.remove('manager');
      if (_firstMissingField == 'lead') _firstMissingField = null;
      if (parsed.localNumber.isNotEmpty) {
        _phoneCountry = parsed.country ?? _phoneCountry;
        final dial = parsed.country?.dialCode ?? '';
        _phone = dial.isNotEmpty ? '$dial${parsed.localNumber}' : parsed.localNumber;
        _phoneRevision++;
        _missingFields.remove('phone');
        if (_firstMissingField == 'phone') _firstMissingField = null;
      }
    });
    if (parsed.localNumber.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _phoneController.text = parsed.localNumber;
      });
    }
  }

  Future<void> _pickApartment() async {
    final apartment = await ChessDealGoodsSheet.show(context);
    if (apartment == null || !mounted) return;
    var variantId = apartment.variantId;
    if (variantId == null || variantId <= 0) {
      try {
        final goods = await _api.getGoodsById(apartment.id);
        final variants = goods.isNotEmpty ? goods.first.variants : null;
        if (variants != null && variants.isNotEmpty && variants.first.id > 0) {
          variantId = variants.first.id;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final price = apartment.totalPrice > 0
        ? apartment.totalPrice
        : apartment.pricePerSqm * apartment.totalArea;
    setState(() {
      _goodId = apartment.id;
      _variantId = variantId;
      _apartment = apartment;
      _sum = price;
      _area = apartment.totalArea > 0 ? apartment.totalArea : null;
      _pricePerSqm = apartment.pricePerSqm > 0 ? apartment.pricePerSqm : null;
      _fillToken++;
      _missingFields.remove('apartment');
      if (_firstMissingField == 'apartment') _firstMissingField = null;
    });
  }

  // ignore: unused_element
  void _openScheduleTemplate() {
    final phone = _phone.isNotEmpty ? _phone : _phoneController.text.trim();
    final order = _residentialKey.currentState?.buildSchedulePreview(
      phone: phone,
      manager: _managerName,
      apartment: _apartment,
    );
    if (order == null || !mounted) return;
    PaymentScheduleSheet.show(context: context, order: order, apartment: _apartment);
  }

  Future<void> _submit() async {
    if (_saving) return;
    final leadId = int.tryParse(_leadId ?? '');
    final managerId = int.tryParse(_managerId ?? '');
    final phone = _phone.isNotEmpty ? _phone : _phoneController.text.trim();
    final missing = <String>[
      if (_apartment == null && _goodId == null) 'apartment',
      if (leadId == null) 'lead',
      if (managerId == null) 'manager',
      if (_statusId == null) 'status',
      if (phone.isEmpty) 'phone',
      ...?_residentialKey.currentState?.collectMissing(),
    ];
    if (missing.isNotEmpty) {
      setState(() {
        _missingFields = missing.toSet();
        _firstMissingField = missing.first;
        _fieldErrorPulse++;
      });
      return;
    }
    if (_missingFields.isNotEmpty) {
      setState(() {
        _missingFields = {};
        _firstMissingField = null;
      });
    }

    final int? effectiveVariantId = (_variantId != null && _variantId! > 0 && _variantId != _goodId)
        ? _variantId
        : null;

    final payload = _residentialKey.currentState?.buildPayload();
    if (payload == null) return;

    setState(() => _saving = true);
    try {
      final integrationId = widget.existingOrder?.integrationId ??
          await _api.resolveOrderMiniAppIntegrationId();
      if (!mounted) return;
      if (integrationId == null) {
        showCustomSnackBar(
          context: context,
          message: context.tr('chess_grid_res_no_integration',
              fallback: 'Не найдена интеграция. Без неё сервер сделку не примет.'),
          isSuccess: false,
        );
        return;
      }

      final currencyId = payload['currency_id'] as int;
      final currencySymbol = payload['currency_symbol'] as String?;
      final ownerName = payload['owner_name'] as String;
      final gender = payload['gender'] as String;
      final passport = payload['passport'] as String;
      final passportIssuedBy = payload['passport_issued_by'] as String?;
      final passportIssuedAt = payload['passport_issued_at'] as String?;
      final passportExpiresAt = payload['passport_expires_at'] as String?;
      final ownerBirthDate = payload['owner_birth_date'] as String?;
      final inn = payload['inn'] as int?;
      final residenceAddress = payload['residence_address'] as String?;
      final pricePerM2 = (payload['price_per_m2'] as num?)?.toDouble() ?? 0;
      final totalArea = (payload['total_area'] as num?)?.toDouble();
      final dealType = payload['deal_type'] as String;
      final downPayment = (payload['down_payment'] as num?)?.toDouble();
      final installmentMonths = payload['installment_months'] as int?;
      final firstPaymentDate = payload['first_payment_date'] as String?;
      final barterAmount = (payload['barter_amount'] as num?)?.toDouble();
      final barterNote = payload['barter_note'] as String?;

      final customFieldMap = <Map<String, dynamic>>[];
      final directoryValues = <Map<String, int>>[];
      for (final slot in _fieldSlots.where((item) => item.active && item.custom)) {
        final field = _crmFieldFor(slot);
        if (field.isDirectoryField && field.directoryId != null) {
          directoryValues.addAll(field.toDirectoryPayloads());
          continue;
        }
        final value = field.controller.text.trim();
        if (value.isEmpty) continue;
        var fieldType = field.type;
        if (fieldType == null || fieldType.isEmpty || fieldType == 'text') {
          fieldType = 'string';
        }
        customFieldMap.add({
          'key': field.fieldName,
          'value': value,
          'type': fieldType,
        });
      }

      if (widget.isEdit) {
        final orderId = widget.existingOrder!.id;
        final result = await _api.updateResidentialOrder(
          orderId: orderId,
          leadId: leadId!,
          managerId: managerId!,
          orderStatusId: _statusId!,
          integrationId: integrationId,
          phone: phone,
          sum: _sum,
          currencyId: currencyId,
          ownerName: ownerName,
          gender: gender,
          passport: passport,
          passportIssuedBy: passportIssuedBy,
          passportIssuedAt: passportIssuedAt,
          passportExpiresAt: passportExpiresAt,
          ownerBirthDate: ownerBirthDate,
          inn: inn,
          residenceAddress: residenceAddress,
          goodId: _goodId!,
          variantId: effectiveVariantId,
          pricePerM2: pricePerM2,
          totalArea: totalArea,
          dealType: dealType,
          downPayment: downPayment,
          installmentMonths: installmentMonths,
          firstPaymentDate: firstPaymentDate,
          barterAmount: barterAmount,
          barterNote: barterNote,
          bookingUntil: _bookingUntilValue,
          bookingDays: _bookingDaysValue,
          filePaths: _newFiles.map((file) => file.path).toList(),
          orderCustomFields: customFieldMap,
          directoryValues: directoryValues,
        );
        if (!mounted) return;
        if (result['success'] != true) {
          showCustomSnackBar(
            context: context,
            message: result['error']?.toString() ??
                context.tr('chess_grid_res_deal_save_failed', fallback: 'Не удалось сохранить сделку'),
            isSuccess: false,
          );
          return;
        }

        await ResidentialDealStore.save(ResidentialDealData(
          orderId: orderId,
          ownerName: ownerName,
          gender: gender,
          passport: passport,
          passportIssuedBy: passportIssuedBy,
          passportIssuedAt: passportIssuedAt,
          passportExpiresAt: passportExpiresAt,
          ownerBirthDate: ownerBirthDate,
          inn: inn,
          residenceAddress: residenceAddress,
          dealType: dealType,
          pricePerM2: pricePerM2,
          totalArea: totalArea,
          sum: _sum,
          currencyId: currencyId,
          currencySymbol: currencySymbol,
          downPayment: downPayment,
          installmentMonths: installmentMonths,
          firstPaymentDate: firstPaymentDate,
          barterAmount: barterAmount,
          barterNote: barterNote,
          goodId: _goodId,
          variantId: effectiveVariantId,
          goodName: _apartment?.number != null
              ? 'Квартира № ${_apartment!.number}'
              : widget.existingData?.goodName,
          buildingName: _apartment?.buildingName.isNotEmpty == true
              ? _apartment!.buildingName
              : widget.existingData?.buildingName,
          phone: phone,
        ));

        Navigator.pop(context, {
          'success': true,
          'updated': true,
          'statusId': _statusId,
        });
      } else {
        final result = await _api.createResidentialOrder(
          leadId: leadId!,
          managerId: managerId!,
          orderStatusId: _statusId!,
          integrationId: integrationId,
          phone: phone,
          sum: _sum,
          currencyId: currencyId,
          ownerName: ownerName,
          gender: gender,
          passport: passport,
          passportIssuedBy: passportIssuedBy,
          passportIssuedAt: passportIssuedAt,
          passportExpiresAt: passportExpiresAt,
          ownerBirthDate: ownerBirthDate,
          inn: inn,
          residenceAddress: residenceAddress,
          goodId: _goodId!,
          variantId: effectiveVariantId,
          pricePerM2: pricePerM2,
          totalArea: totalArea,
          dealType: dealType,
          downPayment: downPayment,
          installmentMonths: installmentMonths,
          firstPaymentDate: firstPaymentDate,
          barterAmount: barterAmount,
          barterNote: barterNote,
          bookingUntil: _bookingUntilValue,
          bookingDays: _bookingDaysValue,
          filePaths: _newFiles.map((file) => file.path).toList(),
          orderCustomFields: customFieldMap,
          directoryValues: directoryValues,
        );
        if (!mounted) return;
        if (result['success'] != true) {
          showCustomSnackBar(
            context: context,
            message: result['error']?.toString() ??
                context.tr('chess_grid_res_deal_create_failed', fallback: 'Не удалось создать сделку'),
            isSuccess: false,
          );
          return;
        }

        final createdId = (result['order'] is Map ? result['order']['id'] : null) as int? ?? 0;
        if (createdId > 0) {
          await ResidentialDealStore.save(ResidentialDealData(
            orderId: createdId,
            ownerName: ownerName,
            gender: gender,
            passport: passport,
            passportIssuedBy: passportIssuedBy,
            passportIssuedAt: passportIssuedAt,
            passportExpiresAt: passportExpiresAt,
            ownerBirthDate: ownerBirthDate,
            inn: inn,
            residenceAddress: residenceAddress,
            dealType: dealType,
            pricePerM2: pricePerM2,
            totalArea: totalArea,
            sum: _sum,
            currencyId: currencyId,
            currencySymbol: currencySymbol,
            downPayment: downPayment,
            installmentMonths: installmentMonths,
            firstPaymentDate: firstPaymentDate,
            barterAmount: barterAmount,
            barterNote: barterNote,
            goodId: _goodId,
            variantId: effectiveVariantId,
            goodName: _apartment != null ? 'Квартира № ${_apartment!.number}' : null,
            buildingName: _apartment?.buildingName,
            phone: phone,
          ));
        }

        Navigator.pop(context, {
          'success': true,
          'statusId': _statusId,
        });
      }
    } catch (error) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: chessErrorText(context, error),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _markFilled(String key) {
    if (!_missingFields.contains(key)) return;
    setState(() {
      _missingFields.remove(key);
      if (_firstMissingField == key) _firstMissingField = null;
    });
  }

  Widget _slot(String key, Widget child, {bool showCaption = true}) {
    return RequiredFieldSlot(
      invalid: _missingFields.contains(key),
      focus: _firstMissingField == key,
      pulse: _fieldErrorPulse,
      showCaption: showCaption,
      message: AppLocalizations.of(context)?.translate('field_required') ??
          'Поле обязательно для заполнения',
      child: child,
    );
  }

  Widget _buildApartmentPicker(dynamic colors) {
    final apartment = _apartment;
    final price = apartment == null
        ? 0.0
        : (apartment.totalPrice > 0
            ? apartment.totalPrice
            : apartment.pricePerSqm * apartment.totalArea);
    final place = apartment == null
        ? ''
        : [
            if (apartment.buildingName.trim().isNotEmpty) apartment.buildingName,
            context.trArgs('chess_grid_res_entrance_n',
                fallback: 'подъезд {n}', args: {'n': apartment.entrance}),
            if (apartment.floor > 0)
              context.trArgs('chess_grid_res_floor_n',
                  fallback: 'этаж {n}', args: {'n': apartment.floor}),
          ].join(' · ');

    final existingGoodName = _loadedGoodName ??
        _nonEmpty(widget.existingData?.goodName) ??
        _goodNameFromOrder(widget.existingOrder);
    final hasLinkedGood = _goodId != null && _goodId! > 0;
    final hasExistingGood = existingGoodName != null || hasLinkedGood;
    final hasSelected = apartment != null || hasExistingGood;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _pickApartment,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: _missingFields.contains('apartment')
                  ? colors.error
                  : hasSelected
                      ? colors.buttonPrimaryBg
                      : colors.buttonPrimaryBg.withValues(alpha: 0.35),
              width: _missingFields.contains('apartment') || hasSelected ? 1.5 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: colors.buttonPrimaryBg.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.apartment_rounded,
                    color: colors.buttonPrimaryBg,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: apartment != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.trArgs('chess_grid_apartment_no',
                                  fallback: 'Квартира № {number}',
                                  args: {'number': apartment.number}),
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              place,
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _apartmentChip(colors,
                                    '${apartment.rooms} ${context.tr('chess_grid_rooms_count_short', fallback: 'комн.')}'),
                                if (apartment.totalArea > 0)
                                  _apartmentChip(
                                    colors,
                                    '${apartment.totalArea.toStringAsFixed(1)} м²',
                                  ),
                                _apartmentChip(colors, ChessGridL10n.statusLabel(context, apartment.status)),
                                if (price > 0)
                                  _apartmentChip(colors, price.toStringAsFixed(0), accent: true),
                              ],
                            ),
                          ],
                        )
                      : hasExistingGood
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  existingGoodName ??
                                      context.tr('chess_grid_apartment', fallback: 'Квартира'),
                                  style: TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                if (widget.existingData?.buildingName != null &&
                                    widget.existingData!.buildingName!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.existingData!.buildingName!,
                                    style: TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (_area != null && _area! > 0)
                                      _apartmentChip(
                                        colors,
                                        '${_area!.toStringAsFixed(1)} м²',
                                      ),
                                    if (_sum > 0)
                                      _apartmentChip(colors, _sum.toStringAsFixed(0), accent: true),
                                  ],
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('chess_grid_apartment', fallback: 'Квартира'),
                                  style: TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  context.tr('chess_grid_res_pick_apartment_hint',
                                      fallback: 'ЖК, корпус, подъезд и квартира'),
                                  style: TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                ),
                const SizedBox(width: 8),
                Column(
                  children: [
                    Icon(Icons.chevron_right_rounded, color: colors.buttonPrimaryBg, size: 28),
                    Text(
                      hasSelected
                          ? context.tr('edit', fallback: 'Изменить')
                          : context.tr('chess_grid_res_select', fallback: 'Выбрать'),
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.buttonPrimaryBg,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _apartmentChip(dynamic colors, String text, {bool accent = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accent
            ? colors.buttonPrimaryBg.withValues(alpha: 0.12)
            : colors.fieldBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: accent ? colors.buttonPrimaryBg : colors.textPrimary,
        ),
      ),
    );
  }

  Future<void> _pickFiles() async {
    final picked = await FilePickerDialog.show(
      context: context,
      allowMultiple: true,
      maxSizeMB: 50,
      fileLabel: context.tr('file', fallback: 'Файл'),
      galleryLabel: context.tr('gallery', fallback: 'Галерея'),
      cameraLabel: context.tr('camera', fallback: 'Камера'),
      cancelLabel: context.tr('chess_grid_cancel', fallback: 'Отмена'),
      fileSizeTooLargeMessage:
          context.tr('chess_grid_res_file_too_large', fallback: 'Файл слишком большой'),
      errorPickingFileMessage:
          context.tr('chess_grid_res_file_pick_failed', fallback: 'Не удалось выбрать файл'),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() => _newFiles.addAll(picked));
  }

  Future<void> _openExistingFile(OrderFile file) async {
    if (file.path.trim().isEmpty || _isDownloading) return;
    await FileUtils.showFile(
      context: context,
      fileUrl: file.path,
      fileId: file.id,
      setState: setState,
      downloadProgress: _downloadProgress,
      isDownloading: _isDownloading,
      apiService: _api,
    );
  }

  Widget _buildFilesField(dynamic colors) {
    // Единый вид прикрепления файлов (как в «Новой задаче»).
    // Сначала уже прикреплённые (открываются нажатием), затем новые.
    final existing = _existingFiles
        .map((file) => FileHelper(
              id: file.id,
              name: file.name.trim().isEmpty
                  ? context.tr('file', fallback: 'Файл')
                  : file.name.trim(),
              path: file.path,
            ))
        .toList();
    final files = [
      ...existing,
      ..._newFiles.map(
        (file) => FileHelper(id: 0, name: file.name, path: file.path),
      ),
    ];
    return AttachFilesField(
      files: files,
      enabled: !_saving,
      onAdd: _pickFiles,
      canRemove: (index) => index >= existing.length,
      onRemove: (index) =>
          setState(() => _newFiles.removeAt(index - existing.length)),
      onTapFile: (index) {
        if (index >= existing.length) return;
        final file = _existingFiles[index];
        if (file.path.trim().isNotEmpty) _openExistingFile(file);
      },
    );
  }

  Future<void> _loadDealFieldLayout() async {
    List<_DealFormSlot> saved = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fieldLayoutKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          saved = decoded
              .whereType<Map>()
              .map((item) => _DealFormSlot.fromJson(Map<String, dynamic>.from(item)))
              .where((slot) => slot.key.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}

    List<FieldConfiguration> configs = [];
    try {
      final response = await _api.getFieldPositions(tableName: _fieldTable);
      configs = response.result
          .where((field) => field.isCustomField || field.isDirectory)
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));
    } catch (_) {}
    if (!mounted) return;

    final builtinTitles = {for (final field in _builtinFields) field.$1: field.$2};
    final customByKey = <String, FieldConfiguration>{
      for (final config in configs) 'crm_${config.id}': config,
    };
    final merged = <_DealFormSlot>[];
    final seen = <String>{};
    for (final slot in saved) {
      if (builtinTitles.containsKey(slot.key)) {
        merged.add(_DealFormSlot(
          key: slot.key,
          title: builtinTitles[slot.key]!,
          active: slot.active,
        ));
        seen.add(slot.key);
      } else if (customByKey.containsKey(slot.key)) {
        final config = customByKey[slot.key]!;
        merged.add(_DealFormSlot(
          key: slot.key,
          title: config.fieldName,
          active: slot.active,
          custom: true,
          directory: config.isDirectory,
          configId: config.id,
        ));
        seen.add(slot.key);
      }
    }
    for (final field in _builtinFields) {
      if (seen.contains(field.$1)) continue;
      merged.add(_DealFormSlot(key: field.$1, title: field.$2, active: true));
    }
    for (final config in configs) {
      final key = 'crm_${config.id}';
      if (seen.contains(key)) continue;
      merged.add(_DealFormSlot(
        key: key,
        title: config.fieldName,
        active: config.isActive,
        custom: true,
        directory: config.isDirectory,
        configId: config.id,
      ));
    }

    _fieldConfigurations = configs;
    for (final slot in merged.where((item) => item.custom)) {
      _crmFieldFor(slot);
    }
    final order = widget.existingOrder;
    if (order != null) {
      for (final value in order.customFieldValues) {
        final keyName = value.customField?.name;
        final field = _crmFields.cast<crm_fields.CustomField?>().firstWhere(
              (item) => item?.fieldName == keyName,
              orElse: () => null,
            );
        if (field != null && field.controller.text.isEmpty) {
          field.controller.text = value.value;
        }
      }
      for (final directory in order.directoryValues) {
        final directoryId = directory.entry.directory.id;
        final field = _crmFields.cast<crm_fields.CustomField?>().firstWhere(
              (item) => item?.directoryId == directoryId,
              orElse: () => null,
            );
        if (field != null && field.controller.text.isEmpty) {
          field.controller.text = directory.entry.id.toString();
        }
      }
    }
    if (!mounted) return;
    setState(() => _fieldSlots = merged);
  }

  Future<void> _persistFieldSlots() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _fieldLayoutKey,
      jsonEncode(_fieldSlots.map((slot) => slot.toJson()).toList()),
    );
  }

  Future<void> _toggleFieldSettings() async {
    if (_isSettingsMode) {
      final backup = _fieldSlotsBackup;
      setState(() {
        if (backup != null) _fieldSlots = backup;
        _fieldSlotsBackup = null;
        _isSettingsMode = false;
      });
      return;
    }
    setState(() {
      _fieldSlotsBackup = _fieldSlots.map((slot) => slot.copyWith()).toList();
      _isSettingsMode = true;
    });
  }

  Future<void> _saveFieldOrder() async {
    setState(() => _isSavingFieldOrder = true);
    try {
      await _persistFieldSlots();
      if (!mounted) return;
      setState(() {
        _fieldSlotsBackup = null;
        _isSettingsMode = false;
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('field_settings_saved', fallback: 'Настройки полей сохранены'),
        isSuccess: true,
      );
    } finally {
      if (mounted) setState(() => _isSavingFieldOrder = false);
    }
  }

  crm_fields.CustomField _crmFieldFor(_DealFormSlot slot) {
    final config = _fieldConfigurations.cast<FieldConfiguration?>().firstWhere(
          (field) => field?.id == slot.configId,
          orElse: () => null,
        );
    if (slot.directory && slot.configId != null) {
      final existing = _crmFields.cast<crm_fields.CustomField?>().firstWhere(
            (field) => field?.directoryId == config?.directoryId,
            orElse: () => null,
          );
      if (existing != null) return existing;
      final created = crm_fields.CustomField(
        fieldName: slot.title,
        isDirectoryField: true,
        directoryId: config?.directoryId,
        controller: TextEditingController(),
      );
      _crmFields.add(created);
      return created;
    }
    final existing = _crmFields.cast<crm_fields.CustomField?>().firstWhere(
          (field) => field?.isCustomField == true && field?.fieldName == slot.title,
          orElse: () => null,
        );
    if (existing != null) return existing;
    final created = crm_fields.CustomField(
      fieldName: slot.title,
      controller: TextEditingController(),
      type: config?.type,
      isCustomField: true,
    );
    _crmFields.add(created);
    return created;
  }

  Future<void> _addDealField(
    String fieldName, {
    bool isDirectory = false,
    int? directoryId,
    String? type,
  }) async {
    if (isDirectory && directoryId != null) {
      final alreadyAdded = _fieldConfigurations.any(
        (field) => field.isDirectory && field.directoryId == directoryId,
      );
      if (alreadyAdded) {
        showCustomSnackBar(
          context: context,
          message: context.tr('directory_already_added', fallback: 'Справочник уже добавлен'),
          isSuccess: false,
        );
        return;
      }
      try {
        final organizationId = await _api.getSelectedOrganization();
        await _api.linkDirectory(
          directoryId: directoryId,
          modelType: 'order',
          organizationId: organizationId?.toString() ?? '',
        );
        if (!mounted) return;
        await _reloadFieldsKeepingOrder();
      } catch (error) {
        if (!mounted) return;
        showCustomSnackBar(context: context, message: chessErrorText(context, error), isSuccess: false);
      }
      return;
    }
    try {
      await _api.addNewField(
        tableName: _fieldTable,
        fieldName: fieldName,
        fieldType: type ?? 'string',
      );
      if (!mounted) return;
      await _reloadFieldsKeepingOrder();
    } catch (error) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: '${context.tr('add_field_error', fallback: 'Ошибка при добавлении поля')}: $error',
        isSuccess: false,
      );
    }
  }

  Future<void> _reloadFieldsKeepingOrder() async {
    final previous = _fieldSlots.map((slot) => slot.copyWith()).toList();
    await _loadDealFieldLayout();
    if (!mounted) return;
    final fresh = {for (final slot in _fieldSlots) slot.key: slot};
    final merged = <_DealFormSlot>[];
    final seen = <String>{};
    for (final slot in previous) {
      final next = fresh[slot.key];
      if (next == null) continue;
      merged.add(next.copyWith(active: slot.active));
      seen.add(slot.key);
    }
    for (final slot in _fieldSlots) {
      if (seen.add(slot.key)) merged.add(slot);
    }
    setState(() => _fieldSlots = merged);
  }

  Future<void> _showAddFieldMenu() async {
    final box = _addFieldButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Navigator.of(context).overlay?.context.findRenderObject() as RenderBox?;
    var position = const RelativeRect.fromLTRB(24, 120, 24, 0);
    if (box != null && overlay != null) {
      final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
      position = RelativeRect.fromLTRB(
        topLeft.dx,
        topLeft.dy + box.size.height + 8,
        overlay.size.width - topLeft.dx - box.size.width,
        overlay.size.height - topLeft.dy - box.size.height,
      );
    }
    final choice = await showMenu<String>(
      context: context,
      position: position,
      color: context.appColors.fieldBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: [
        PopupMenuItem(
          value: 'manual',
          child: Text(
            context.tr('manual_input', fallback: 'Ручной ввод'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: context.appColors.textPrimary,
            ),
          ),
        ),
        PopupMenuItem(
          value: 'directory',
          child: Text(
            context.tr('directory', fallback: 'Справочник'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: context.appColors.textPrimary,
            ),
          ),
        ),
      ],
    );
    if (!mounted || choice == null) return;
    if (choice == 'manual') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AddCustomFieldDialog(
          onAddField: (name, {String? type}) {
            if (type != null) _addDealField(name, type: type);
          },
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AddCustomDirectoryDialog(
        onAddDirectory: (directory) {
          _addDealField(directory.name, isDirectory: true, directoryId: directory.id);
        },
      ),
    );
  }

  Widget _customDealField(_DealFormSlot slot) {
    final field = _crmFieldFor(slot);
    if (slot.directory && field.directoryId != null) {
      return MainFieldDropdownWidget(
        directoryId: field.directoryId!,
        directoryName: slot.title,
        selectedField: null,
        controller: field.controller,
        initialEntryIds: field.selectedEntryIds,
        onSelectField: (List<MainField> selected) {
          final index = _crmFields.indexWhere((item) => item.directoryId == field.directoryId);
          if (index == -1) return;
          setState(() => _crmFields[index] = _crmFields[index].withDirectorySelection(selected));
        },
        onSelectEntryId: (List<int> entryIds) {
          final index = _crmFields.indexWhere((item) => item.directoryId == field.directoryId);
          if (index == -1) return;
          setState(() => _crmFields[index] = _crmFields[index].copyWith(entryIds: entryIds));
        },
      );
    }
    return CustomFieldWidget(
      fieldName: slot.title,
      valueController: field.controller,
      type: field.type,
      isCustomField: true,
    );
  }

  Widget _buildDealFieldSettings(dynamic colors) {
    return Column(
      children: [
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            itemCount: _fieldSlots.length + 1,
            onReorder: (oldIndex, newIndex) {
              if (oldIndex >= _fieldSlots.length) return;
              setState(() {
                if (newIndex > oldIndex) newIndex -= 1;
                if (newIndex >= _fieldSlots.length) newIndex = _fieldSlots.length - 1;
                final item = _fieldSlots.removeAt(oldIndex);
                _fieldSlots.insert(newIndex, item);
              });
            },
            itemBuilder: (context, index) {
              if (index == _fieldSlots.length) {
                return Container(
                  key: _addFieldButtonKey,
                  margin: const EdgeInsets.only(top: 4, bottom: 8),
                  child: CustomButton(
                    buttonText: context.tr('add_field', fallback: 'Добавить поле'),
                    buttonColor: colors.fieldBg,
                    textColor: colors.buttonPrimaryBg,
                    borderColor: colors.buttonPrimaryBg,
                    borderWidth: 1.4,
                    onPressed: _showAddFieldMenu,
                  ),
                );
              }
              final slot = _fieldSlots[index];
              final locked = _lockedFieldKeys.contains(slot.key);
              final typeLabel = slot.directory
                  ? context.tr('directory', fallback: 'Справочник')
                  : slot.custom
                      ? context.tr('custom_field', fallback: 'Пользовательское поле')
                      : context.tr('system_field', fallback: 'Системное поле');
              return Container(
                key: ValueKey('deals_field_${slot.key}'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: colors.fieldBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(Icons.drag_handle, color: colors.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.custom ? slot.title : _builtinFieldTitle(slot),
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            typeLabel,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                          if (!locked) ...[
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _fieldSlots[index] = slot.copyWith(active: !slot.active);
                                });
                              },
                              child: Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: slot.active ? colors.buttonPrimaryBg : Colors.transparent,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: slot.active ? colors.buttonPrimaryBg : colors.borderSubtle,
                                        width: 2,
                                      ),
                                    ),
                                    child: slot.active
                                        ? Icon(Icons.check_rounded, size: 16, color: colors.textInverse)
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    context.tr('show_field', fallback: 'Показать поле'),
                                    style: TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: CustomButton(
            buttonText: _isSavingFieldOrder
                ? context.tr('saving', fallback: 'Сохранение...')
                : context.tr('save', fallback: 'Сохранить'),
            buttonColor: colors.buttonPrimaryBg,
            textColor: colors.buttonPrimaryFg,
            onPressed: _isSavingFieldOrder ? () {} : _saveFieldOrder,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final statuses = _statuses
        .map((status) => _StatusOption(status.id, status.name))
        .toList();
    _StatusOption? selectedStatus;
    for (final status in statuses) {
      if (status.id == _statusId) {
        selectedStatus = status;
        break;
      }
    }

    return Scaffold(
      backgroundColor: colors.surfacePrimary,
      appBar: AppBar(
        backgroundColor: colors.surfacePrimary,
        forceMaterialTransparency: true,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: colors.textPrimary, size: 24),
          onPressed: () {
            if (_isSettingsMode) {
              _toggleFieldSettings();
              return;
            }
            Navigator.pop(context);
          },
        ),
        title: Text(
          _isSettingsMode
              ? context.tr('field_settings', fallback: 'Настройка полей')
              : widget.isEdit
                  ? context.trArgs('chess_grid_res_deal_no',
                      fallback: 'Сделка №{number}',
                      args: {'number': widget.existingOrder!.orderNumber})
                  : context.tr('new_deal', fallback: 'Новая сделка'),
          style: TextStyle(
            fontSize: 20,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        actions: [
          if (!_isSettingsMode)
            IconButton(
              tooltip: context.tr('settings', fallback: 'Настройки'),
              onPressed: _toggleFieldSettings,
              icon: Icon(Icons.settings_rounded, color: colors.iconSecondary),
            ),
        ],
      ),
      body: _isSettingsMode
          ? _buildDealFieldSettings(colors)
          : Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _slot('apartment', _buildApartmentPicker(colors)),
                  const SizedBox(height: 16),
                  ResidentialDealFields(
                    key: _residentialKey,
                    orderSum: _sum,
                    apartmentArea: _area,
                    pricePerSqm: _pricePerSqm,
                    fillToken: _fillToken,
                    initialData: widget.existingData,
                    missingFields: _missingFields,
                    firstMissingField: _firstMissingField,
                    errorPulse: _fieldErrorPulse,
                    orderedKeys: _fieldSlots
                        .where((slot) => slot.active)
                        .map((slot) => slot.key)
                        .toList(),
                    priceAreaExtra: _isTojsokhtmontjTenant
                        ? BookingTermSelect(
                            selectedDays: _bookingTermDays,
                            onChanged: (days) =>
                                setState(() => _bookingTermDays = days),
                          )
                        : CustomTextFieldDate(
                            controller: _bookingUntilController,
                            label: context.tr('chess_grid_res_booking_until',
                                fallback: 'Срок бронирования'),
                            // Прошедшие дни выбрать нельзя
                            firstDate: DateTime.now(),
                          ),
                    externalFields: {
                      'client': _slot(
                        'lead',
                        LeadWithManager(
                          selectedLead: _leadId,
                          alwaysRefreshFromServer: true,
                          hasError: _missingFields.contains('lead'),
                          onSelectLead: _onLeadSelected,
                        ),
                      ),
                      'manager': _slot(
                        'manager',
                        ManagerForLead(
                          selectedManager: _managerId,
                          hasError: _missingFields.contains('manager'),
                          onSelectManager: (ManagerData manager) {
                            final last = (manager.lastname ?? '').trim();
                            setState(() {
                              _managerId = manager.id.toString();
                              _managerName = last.isEmpty
                                  ? manager.name
                                  : '${manager.name} $last';
                            });
                            _markFilled('manager');
                          },
                        ),
                        showCaption: false,
                      ),
                      'status': _slot(
                        'status',
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('chess_grid_status', fallback: 'Статус'),
                              style: context.appTextStyles.bodyMd.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (_loadingStatuses)
                              _closedHint(colors, context.tr('loading', fallback: 'Загрузка...'))
                            else
                              CustomDropdown<_StatusOption>.search(
                                key: ValueKey('deal-status-$_statusId-${statuses.length}'),
                                items: statuses,
                                initialItem: selectedStatus,
                                enabled: statuses.isNotEmpty,
                                excludeSelected: false,
                                canClear: false,
                                overlayHeight: 280,
                                searchHintText: context.tr('chess_grid_search', fallback: 'Поиск'),
                                noResultFoundText:
                                    context.tr('chess_grid_nothing_found', fallback: 'Ничего не найдено'),
                                listItemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: AppFieldStyle.dropdownDecoration(
                                  context,
                                  hasError: _missingFields.contains('status'),
                                ),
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
                                hintBuilder: (context, hint, enabled) => Text(
                                  context.tr('chess_grid_select_status', fallback: 'Выберите статус'),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: 'Gilroy',
                                    color: colors.textSecondary,
                                  ),
                                ),
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _statusId = value.id);
                                  _markFilled('status');
                                },
                              ),
                          ],
                        ),
                      ),
                      'phone': _slot(
                        'phone',
                        CustomPhoneNumberInput(
                          key: ValueKey('deal-phone-$_phoneRevision-${_phoneCountry?.dialCode ?? ''}'),
                          controller: _phoneController,
                          label: context.tr('chess_grid_phone', fallback: 'Телефон'),
                          initialCountry: _phoneCountry,
                          hasError: _missingFields.contains('phone'),
                          onInputChanged: (value) {
                            _phone = value;
                            if (value.trim().isNotEmpty) _markFilled('phone');
                          },
                        ),
                      ),
                      for (final slot in _fieldSlots.where((item) => item.active && item.custom))
                        slot.key: _customDealField(slot),
                    },
                    onEdited: _markFilled,
                    onDealTypeChanged: (type) => setState(() => _dealType = type),
                    onTotalChanged: (sum) => setState(() => _sum = sum),
                  ),
                  _buildFilesField(colors),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            decoration: BoxDecoration(
              color: colors.backgroundPrimary,
              boxShadow: [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: 0.08),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, -1),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // if (_dealType != 'cash') ...[
                //   SizedBox(
                //     width: double.infinity,
                //     child: OutlinedButton.icon(
                //       onPressed: _saving ? null : _openScheduleTemplate,
                //       icon: Icon(Icons.description_outlined, color: colors.buttonPrimaryBg, size: 18),
                //       label: Text(
                //         'Шаблон графика',
                //         style: TextStyle(
                //           fontSize: 16,
                //           fontFamily: 'Gilroy',
                //           fontWeight: FontWeight.w500,
                //           color: colors.buttonPrimaryBg,
                //         ),
                //       ),
                //       style: OutlinedButton.styleFrom(
                //         foregroundColor: colors.buttonPrimaryBg,
                //         side: BorderSide(color: colors.buttonPrimaryBg, width: 1.2),
                //         shape: RoundedRectangleBorder(
                //           borderRadius: BorderRadius.circular(18),
                //         ),
                //         padding: const EdgeInsets.symmetric(vertical: 14),
                //       ),
                //     ),
                //   ),
                //   const SizedBox(height: 10),
                // ],
                Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: colors.textPrimary,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      side: BorderSide(
                        color: colors.textPrimary.withValues(alpha: 0.55),
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(
                      context.tr('chess_grid_cancel', fallback: 'Отмена'),
                      style: TextStyle(
                        fontSize: 16,
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.buttonPrimaryBg,
                      foregroundColor: colors.buttonPrimaryFg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(
                      widget.isEdit
                          ? (_saving
                              ? context.tr('saving', fallback: 'Сохранение...')
                              : context.tr('chess_grid_save', fallback: 'Сохранить'))
                          : (_saving
                              ? context.tr('chess_grid_res_creating', fallback: 'Создание...')
                              : context.tr('create', fallback: 'Создать')),
                      style: TextStyle(
                        fontSize: 16,
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w500,
                        color: colors.buttonPrimaryFg,
                      ),
                    ),
                  ),
                ),
              ],
            ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _closedHint(dynamic colors, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: colors.fieldBg,
        borderRadius: AppFieldStyle.radius,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}
