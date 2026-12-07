import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/custom_phone_number_input.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/payment_schedule_sheet.dart';
import 'package:crm_task_manager/screens/lead/tabBar/source_lead_list.dart';
import 'package:crm_task_manager/widgets/required_field_slot.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OrderCreateDialog extends StatefulWidget {
  final Apartment? apartment;
  final ParkingSpot? parking;

  const OrderCreateDialog({
    super.key,
    this.apartment,
    this.parking,
  });

  static Future<void> show({
    required BuildContext context,
    Apartment? apartment,
    ParkingSpot? parking,
  }) {
    return OrderCreateSheet.show(
      context: context,
      apartment: apartment,
      parking: parking,
    );
  }

  @override
  State<OrderCreateDialog> createState() => _OrderCreateDialogState();
}

class _OrderCreateDialogState extends State<OrderCreateDialog> {
  final _buyerNameController = TextEditingController();
  final _buyerPhoneController = TextEditingController();
  String _formattedBuyerPhone = '';
  final _buyerEmailController = TextEditingController();
  final _commentController = TextEditingController();
  final _downPaymentController = TextEditingController();
  final _monthsController = TextEditingController();
  final _barterSubjectController = TextEditingController();
  final _barterAmountController = TextEditingController();
  String? _selectedSourceId;

  final Map<int, TextEditingController> _customFieldControllers = {};

  DealType _selectedDealType = DealType.cash;
  int _selectedRoleIndex = 0;

  // Required fields validation like LeadAddScreen
  Set<String> _missingFields = {};
  String? _firstMissingField;
  int _fieldErrorPulse = 0;

  @override
  void initState() {
    super.initState();
    for (final cf in ChessGridController.instance.customFields.where((f) => f.scope == 'order')) {
      _customFieldControllers[cf.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _buyerNameController.dispose();
    _buyerPhoneController.dispose();
    _buyerEmailController.dispose();
    _commentController.dispose();
    _downPaymentController.dispose();
    _monthsController.dispose();
    _barterSubjectController.dispose();
    _barterAmountController.dispose();
    for (final c in _customFieldControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _totalPrice => widget.apartment?.totalPrice ?? widget.parking?.price ?? 0;
  double get _downPayment => double.tryParse(_downPaymentController.text) ?? 0;
  int get _months => int.tryParse(_monthsController.text) ?? 12;
  double get _barterAmount => _selectedDealType == DealType.mixed
      ? (double.tryParse(_barterAmountController.text) ?? 0)
      : 0;

  double get _installmentSum =>
      (_totalPrice - _downPayment - _barterAmount).clamp(0.0, double.infinity);

  double get _monthlyPayment =>
      _months > 0 ? (_installmentSum / _months) : 0;

  List<InstallmentScheduleRow> get _currentSchedule {
    return PaymentDetails.generateSchedule(
      totalInstallmentSum: _installmentSum,
      months: _months,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final controller = ChessGridController.instance;
    final safeRoleIndex = controller.roleSettings.isNotEmpty
        ? _selectedRoleIndex.clamp(0, controller.roleSettings.length - 1)
        : 0;
    final role = controller.roleSettings.isNotEmpty
        ? controller.roleSettings[safeRoleIndex]
        : RoleBookingSetting(roleName: context.tr('chess_grid_order_field_manager', fallback: 'Менеджер'), durationDays: 3);
    final reservedUntil = DateTime.now().add(Duration(days: role.durationDays));
    final dateFormat = DateFormat('dd.MM.yyyy');

    final isApartment = widget.apartment != null;
    final itemName = isApartment
        ? context.trArgs('chess_grid_order_item_apartment', fallback: 'квартира № {number}', args: {'number': widget.apartment!.number})
        : context.trArgs('chess_grid_order_item_parking', fallback: 'парковочное место {number}', args: {'number': widget.parking!.number});

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('new_deal', fallback: 'Новая сделка'),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        itemName,
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 12.5,
                          color: colors.buttonPrimaryBg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: colors.iconSecondary),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Form fields
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Item Info Card
                  _buildSectionCard(
                    title: isApartment
                        ? context.tr('chess_grid_order_apartment_data', fallback: 'Данные квартиры')
                        : context.tr('chess_grid_order_parking_data', fallback: 'Данные парковки'),
                    child: Column(
                      children: [
                        _buildInfoRow(context.tr('chess_grid_order_complex', fallback: 'Комплекс'), controller.complex.name),
                        if (isApartment) ...[
                          _buildInfoRow(context.tr('chess_grid_building', fallback: 'Корпус'), widget.apartment!.buildingName),
                          _buildInfoRow(
                            context.tr('chess_grid_order_entrance_floor', fallback: 'Подъезд, этаж'),
                            context.trArgs('chess_grid_order_entrance_floor_value', fallback: 'Подъезд {entrance}, {floor} этаж', args: {'entrance': widget.apartment!.entrance, 'floor': widget.apartment!.floor}),
                          ),
                          _buildInfoRow(context.tr('chess_grid_order_rooms', fallback: 'Комнат'), '${widget.apartment!.rooms} (${widget.apartment!.type})'),
                          _buildInfoRow(context.tr('chess_grid_area', fallback: 'Площадь'), '${widget.apartment!.totalArea} ${context.tr('chess_grid_sqm', fallback: 'м²')}'),
                          _buildInfoRow(context.tr('chess_grid_price_per_sqm', fallback: 'Цена за м²'), '${widget.apartment!.pricePerSqm.toStringAsFixed(0)}'),
                        ] else ...[
                          _buildInfoRow(context.tr('chess_grid_parking_type', fallback: 'Тип парковки'), widget.parking!.type),
                          _buildInfoRow(context.tr('chess_grid_area', fallback: 'Площадь'), '${widget.parking!.area} ${context.tr('chess_grid_sqm', fallback: 'м²')}'),
                        ],
                        const Divider(height: 16),
                        _buildInfoRow(
                          context.tr('chess_grid_order_total_cost', fallback: 'Общая стоимость'),
                          '${_totalPrice.toStringAsFixed(0)}',
                          isBold: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Buyer & Booking Info
                  _buildSectionCard(
                    title: context.tr('chess_grid_order_buyer_booking', fallback: 'Покупатель и бронь'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RequiredFieldSlot(
                          invalid: _missingFields.contains('buyerName'),
                          focus: _firstMissingField == 'buyerName',
                          pulse: _fieldErrorPulse,
                          message: context.tr('chess_grid_order_buyer_name_required', fallback: 'Укажите ФИО покупателя'),
                          child: CustomTextField(
                            controller: _buyerNameController,
                            label: context.tr('chess_grid_order_buyer_name_label', fallback: 'ФИО покупателя *'),
                            hintText: context.tr('chess_grid_order_buyer_name_hint', fallback: 'Введите ФИО покупателя'),
                            hasError: _missingFields.contains('buyerName'),
                            onChanged: (val) {
                              if (val.trim().isNotEmpty && _missingFields.contains('buyerName')) {
                                setState(() {
                                  _missingFields.remove('buyerName');
                                  if (_firstMissingField == 'buyerName') _firstMissingField = null;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        RequiredFieldSlot(
                          invalid: _missingFields.contains('buyerPhone'),
                          focus: _firstMissingField == 'buyerPhone',
                          pulse: _fieldErrorPulse,
                          message: context.tr('chess_grid_order_phone_required', fallback: 'Укажите номер телефона'),
                          child: CustomPhoneNumberInput(
                            controller: _buyerPhoneController,
                            label: context.tr('chess_grid_order_phone_label', fallback: 'Телефон *'),
                            onInputChanged: (val) {
                              _formattedBuyerPhone = val;
                              if (val.trim().isNotEmpty && _missingFields.contains('buyerPhone')) {
                                setState(() {
                                  _missingFields.remove('buyerPhone');
                                  if (_firstMissingField == 'buyerPhone') _firstMissingField = null;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: _buyerEmailController,
                          label: context.tr('chess_grid_order_email_label', fallback: 'Почта'),
                          hintText: context.tr('chess_grid_enter_email', fallback: 'Введите email'),
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: _commentController,
                          label: context.tr('chess_grid_order_comment_label', fallback: 'Комментарий'),
                          hintText: context.tr('chess_grid_order_comment_hint', fallback: 'Введите комментарий'),
                        ),
                        const SizedBox(height: 12),
                        SourceLeadWidget(
                          selectedSourceLead: _selectedSourceId,
                          onChanged: (val) {
                            setState(() => _selectedSourceId = val);
                          },
                        ),

                        // Custom fields for orders
                        for (final cf in controller.customFields.where((f) => f.scope == 'order')) ...[
                          const SizedBox(height: 12),
                          if (cf.isRequired)
                            RequiredFieldSlot(
                              invalid: _missingFields.contains('custom_${cf.id}'),
                              focus: _firstMissingField == 'custom_${cf.id}',
                              pulse: _fieldErrorPulse,
                              message: context.trArgs('chess_grid_order_custom_field_required', fallback: 'Поле «{name}» обязательно', args: {'name': cf.name}),
                              child: CustomTextField(
                                controller: _customFieldControllers[cf.id]!,
                                label: '${cf.name} *',
                                hintText: context.trArgs('chess_grid_enter_value', fallback: 'Введите {field}', args: {'field': cf.name.toLowerCase()}),
                                keyboardType: cf.type == 'number' ? TextInputType.number : TextInputType.text,
                                hasError: _missingFields.contains('custom_${cf.id}'),
                                onChanged: (val) {
                                  if (val.trim().isNotEmpty && _missingFields.contains('custom_${cf.id}')) {
                                    setState(() {
                                      _missingFields.remove('custom_${cf.id}');
                                      if (_firstMissingField == 'custom_${cf.id}') _firstMissingField = null;
                                    });
                                  }
                                },
                              ),
                            )
                          else
                            CustomTextField(
                              controller: _customFieldControllers[cf.id]!,
                              label: cf.name,
                              hintText: context.trArgs('chess_grid_enter_value', fallback: 'Введите {field}', args: {'field': cf.name.toLowerCase()}),
                              keyboardType: cf.type == 'number' ? TextInputType.number : TextInputType.text,
                            ),
                        ],
                        const SizedBox(height: 14),

                        // Role & Reservation Duration Selector
                        Text(
                          context.tr('chess_grid_order_role_booking_period', fallback: 'Роль и срок бронирования'),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: controller.roleSettings.isNotEmpty ? safeRoleIndex : null,
                              isExpanded: true,
                              items: List.generate(
                                controller.roleSettings.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    context.trArgs('chess_grid_order_role_booking_item', fallback: '{role}: бронь {days} дн.', args: {'role': controller.roleSettings[i].roleName, 'days': controller.roleSettings[i].durationDays}),
                                    style: TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 13,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedRoleIndex = val);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.tr('chess_grid_order_booking_valid_until', fallback: 'Бронь будет действовать до:'),
                                style: TextStyle(
                                  fontFamily: 'Golos',
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                ),
                              ),
                              Text(
                                dateFormat.format(reservedUntil),
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: colors.buttonPrimaryBg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Payment & Deal Type
                  _buildSectionCard(
                    title: context.tr('chess_grid_order_payment_terms', fallback: 'Оплата и условия сделки'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('chess_grid_order_deal_type_label', fallback: 'Тип сделки'),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<DealType>(
                              value: _selectedDealType,
                              isExpanded: true,
                              items: DealType.values.map((d) {
                                return DropdownMenuItem(
                                  value: d,
                                  child: Text(
                                    ChessGridL10n.dealTypeLabel(context, d),
                                    style: TextStyle(
                                      fontFamily: 'Golos',
                                      fontSize: 13,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedDealType = val);
                              },
                            ),
                          ),
                        ),

                        // Mixed payment barter fields
                        if (_selectedDealType == DealType.mixed) ...[
                          const SizedBox(height: 12),
                          CustomTextField(
                            controller: _barterSubjectController,
                            label: context.tr('chess_grid_order_barter_subject_label', fallback: 'Предмет бартера'),
                            hintText: context.tr('chess_grid_order_barter_subject_hint', fallback: 'Введите предмет бартера'),
                          ),
                          const SizedBox(height: 10),
                          CustomTextField(
                            controller: _barterAmountController,
                            label: context.tr('chess_grid_order_barter_amount_label', fallback: 'Сумма бартера'),
                            hintText: context.tr('chess_grid_enter_amount', fallback: 'Введите сумму'),
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],

                        // Installment fields
                        if (_selectedDealType != DealType.cash) ...[
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: CustomTextField(
                                  controller: _downPaymentController,
                                  label: context.tr('chess_grid_order_first_installment', fallback: 'Первый взнос'),
                                  hintText: context.tr('chess_grid_enter_amount', fallback: 'Введите сумму'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: RequiredFieldSlot(
                                  invalid: _missingFields.contains('months'),
                                  focus: _firstMissingField == 'months',
                                  pulse: _fieldErrorPulse,
                                  message: context.tr('chess_grid_order_term_required', fallback: 'Укажите срок'),
                                  child: CustomTextField(
                                    controller: _monthsController,
                                    label: context.tr('chess_grid_order_months_label_short', fallback: 'Срок рассрочки, мес. *'),
                                    hintText: context.tr('chess_grid_enter_count', fallback: 'Введите кол-во'),
                                    keyboardType: TextInputType.number,
                                    hasError: _missingFields.contains('months'),
                                    onChanged: (val) {
                                      if (val.trim().isNotEmpty && _missingFields.contains('months')) {
                                        setState(() {
                                          _missingFields.remove('months');
                                          if (_firstMissingField == 'months') _firstMissingField = null;
                                        });
                                      }
                                      setState(() {});
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: Column(
                              children: [
                                _buildInfoRow(context.tr('chess_grid_order_installment_amount', fallback: 'Сумма в рассрочку'), '${_installmentSum.toStringAsFixed(0)}'),
                                const SizedBox(height: 4),
                                _buildInfoRow(
                                  context.tr('chess_grid_monthly_payment', fallback: 'Ежемесячный платёж'),
                                  '${_monthlyPayment.toStringAsFixed(2)}',
                                  isBold: true,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Live Schedule Preview Button
                          OutlinedButton.icon(
                            onPressed: () {
                              final previewOrder = Order(
                                id: context.tr('chess_grid_order_preview', fallback: 'Предпросмотр'),
                                apartmentId: widget.apartment?.id,
                                parkingId: widget.parking?.id,
                                buyerName: _buyerNameController.text.trim().isNotEmpty
                                    ? _buyerNameController.text.trim()
                                    : context.tr('chess_grid_order_buyer_placeholder', fallback: 'Покупатель (ФИО)'),
                                buyerPhone: _buyerPhoneController.text,
                                buyerEmail: _buyerEmailController.text,
                                manager: role.roleName,
                                dealType: _selectedDealType,
                                price: _totalPrice,
                                status: OrderStatus.inProgress,
                                paymentDetails: PaymentDetails(
                                  downPayment: _downPayment,
                                  months: _months,
                                  installmentSum: _installmentSum,
                                  monthlyPayment: _monthlyPayment,
                                  barterSubject: _barterSubjectController.text,
                                  barterAmount: _barterAmount,
                                  schedule: _currentSchedule,
                                ),
                              );
                              PaymentScheduleSheet.show(context: context, order: previewOrder);
                            },
                            icon: const Icon(Icons.table_chart_outlined, size: 16),
                            label: Text(
                              context.tr('chess_grid_order_open_schedule', fallback: 'Открыть график платежей'),
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 13),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.buttonPrimaryBg,
                              side: BorderSide(color: colors.buttonPrimaryBg),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.buttonPrimaryBg,
                        foregroundColor: colors.buttonPrimaryFg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      child: Text(
                        context.tr('chess_grid_order_confirm_create', fallback: 'Подтвердить и создать сделку'),
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleSubmit() {
    final buyerName = _buyerNameController.text.trim();
    final buyerPhone = _formattedBuyerPhone.isNotEmpty
        ? _formattedBuyerPhone
        : _buyerPhoneController.text.trim();

    final missing = <String>[];
    if (buyerName.isEmpty) missing.add('buyerName');
    if (buyerPhone.isEmpty) missing.add('buyerPhone');
    if (_selectedDealType != DealType.cash) {
      if (_months <= 0) missing.add('months');
    }

    final controller = ChessGridController.instance;

    // Validate required custom fields for orders
    for (final cf in controller.customFields.where((f) => f.scope == 'order' && f.isRequired)) {
      final ctrl = _customFieldControllers[cf.id];
      if (ctrl == null || ctrl.text.trim().isEmpty) {
        missing.add('custom_${cf.id}');
      }
    }

    if (missing.isNotEmpty) {
      setState(() {
        _missingFields = missing.toSet();
        _firstMissingField = missing.first;
        _fieldErrorPulse++;
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_fill_required', fallback: 'Заполните обязательные поля'),
        isSuccess: false,
      );
      return;
    }

    if (_missingFields.isNotEmpty) {
      setState(() {
        _missingFields = {};
        _firstMissingField = null;
      });
    }

    // Collect custom fields
    final Map<int, String> customFieldsMap = {};
    for (final entry in _customFieldControllers.entries) {
      customFieldsMap[entry.key] = entry.value.text.trim();
    }

    final safeRoleIndex = controller.roleSettings.isNotEmpty
        ? _selectedRoleIndex.clamp(0, controller.roleSettings.length - 1)
        : 0;
    final roleName = controller.roleSettings.isNotEmpty
        ? controller.roleSettings[safeRoleIndex].roleName
        : 'Менеджер';

    final err = controller.createOrder(
      apartment: widget.apartment,
      parking: widget.parking,
      buyerName: buyerName,
      buyerPhone: _formattedBuyerPhone.isNotEmpty
          ? _formattedBuyerPhone
          : _buyerPhoneController.text.trim(),
      buyerEmail: _buyerEmailController.text.trim(),
      comment: _commentController.text.trim(),
      roleName: roleName,
      dealType: _selectedDealType,
      downPayment: _downPayment,
      months: _months,
      barterSubject: _barterSubjectController.text.trim(),
      barterAmount: _barterAmount,
      customFields: customFieldsMap,
      sourceId: _selectedSourceId,
    );

    if (err != null) {
      showCustomSnackBar(
        context: context,
        message: err,
        isSuccess: false,
      );
      return;
    }

    Navigator.pop(context); // close order dialog
    if (widget.apartment != null) {
      Navigator.pop(context); // close apartment sheet if open
    }

    showCustomSnackBar(
      context: context,
      message: context.tr('chess_grid_order_created_booked', fallback: 'Сделка успешно создана! Статус обновлён на «Бронь».'),
      isSuccess: true,
    );
  }

  Widget _buildSectionCard({required String title, required Widget child}) {
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isBold = false}) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Golos',
              fontSize: 12,
              color: colors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              fontSize: isBold ? 14 : 12,
              color: isBold ? colors.buttonPrimaryBg : colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

