import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/filter/lead/multi_manager_list.dart';
import 'package:crm_task_manager/models/lead/lead_list_model.dart';
import 'package:crm_task_manager/models/lead/manager_model.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details/lead_with_manager.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ChessDealFilterHandle {
  VoidCallback? open;
}

class ChessDealFilterScreen extends StatefulWidget {
  final Map<String, dynamic> initialFilters;
  final ValueChanged<Map<String, dynamic>> onApply;
  final VoidCallback onReset;

  const ChessDealFilterScreen({
    super.key,
    required this.initialFilters,
    required this.onApply,
    required this.onReset,
  });

  @override
  State<ChessDealFilterScreen> createState() => _ChessDealFilterScreenState();
}

class _ChessDealFilterScreenState extends State<ChessDealFilterScreen> {
  static const List<String> _roomOptions = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10'];

  String? _rooms;
  DateTime? _createdAt;
  int? _clientId;
  List<ManagerData> _managers = [];
  late final TextEditingController _priceFrom;
  late final TextEditingController _priceTo;
  late final TextEditingController _areaFrom;
  late final TextEditingController _areaTo;
  late final TextEditingController _priceM2From;
  late final TextEditingController _priceM2To;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFilters;
    final rooms = initial['rooms']?.toString();
    _rooms = _roomOptions.contains(rooms) ? rooms : null;
    _createdAt = _parseDate(initial['created_at']?.toString());
    _clientId = int.tryParse(initial['client_id']?.toString() ?? '');
    _managers = (initial['managerIds'] as List?)
            ?.map((id) => int.tryParse(id.toString()))
            .whereType<int>()
            .map((id) => ManagerData(id: id, name: ''))
            .toList() ??
        [];
    _priceFrom = TextEditingController(text: initial['price_from']?.toString() ?? '');
    _priceTo = TextEditingController(text: initial['price_to']?.toString() ?? '');
    _areaFrom = TextEditingController(text: initial['total_area_from']?.toString() ?? '');
    _areaTo = TextEditingController(text: initial['total_area_to']?.toString() ?? '');
    _priceM2From = TextEditingController(text: initial['price_per_m2_from']?.toString() ?? '');
    _priceM2To = TextEditingController(text: initial['price_per_m2_to']?.toString() ?? '');
  }

  @override
  void dispose() {
    _priceFrom.dispose();
    _priceTo.dispose();
    _areaFrom.dispose();
    _areaTo.dispose();
    _priceM2From.dispose();
    _priceM2To.dispose();
    super.dispose();
  }

  DateTime? _parseDate(String? value) {
    if (value == null || value.length < 10) return null;
    final parts = value.substring(0, 10).split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }

  String _queryDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _visibleDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  Map<String, dynamic> _collect() {
    final filters = <String, dynamic>{};
    void put(String key, String value) {
      final text = value.trim();
      if (text.isEmpty) return;
      filters[key] = text;
    }

    if (_rooms != null) filters['rooms'] = _rooms;
    if (_createdAt != null) filters['created_at'] = _queryDate(_createdAt!);
    put('price_from', _priceFrom.text);
    put('price_to', _priceTo.text);
    put('total_area_from', _areaFrom.text);
    put('total_area_to', _areaTo.text);
    put('price_per_m2_from', _priceM2From.text);
    put('price_per_m2_to', _priceM2To.text);
    if (_clientId != null) filters['client_id'] = _clientId.toString();
    if (_managers.isNotEmpty) {
      filters['managerIds'] = _managers.map((manager) => manager.id.toString()).toList();
    }
    return filters;
  }

  void _apply() {
    final filters = _collect();
    if (filters.isEmpty) {
      widget.onReset();
    } else {
      widget.onApply(filters);
    }
    Navigator.pop(context);
  }

  void _reset() {
    widget.onReset();
    Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _createdAt ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _createdAt = picked);
  }

  Widget _card(Widget child) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: context.appColors.surfacePrimary,
      shadowColor: context.appColors.shadowColor,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: child,
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: context.appTextStyles.bodyLg.copyWith(
        fontWeight: FontWeight.w500,
        color: context.appColors.textPrimary,
      ),
    );
  }

  Widget _range(String fromLabel, String toLabel, TextEditingController from, TextEditingController to) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _rangeField(fromLabel, context.tr('chess_grid_from', fallback: 'От'), from)),
        const SizedBox(width: 8),
        Expanded(child: _rangeField(toLabel, context.tr('chess_grid_to', fallback: 'До'), to)),
      ],
    );
  }

  Widget _rangeField(String label, String hint, TextEditingController controller) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 22,
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                fontFamily: 'Gilroy',
              ).copyWith(color: colors.textPrimary),
            ),
          ),
        ),
        const SizedBox(height: 4),
        CustomTextField(
          controller: controller,
          label: '',
          hintText: hint,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.backgroundSecondary,
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(
          AppLocalizations.of(context)!.translate('filter'),
          style: context.appTextStyles.titleLg.copyWith(
            fontWeight: FontWeight.w600,
            color: context.appColors.textPrimary,
          ),
        ),
        backgroundColor: context.appColors.surfacePrimary,
        forceMaterialTransparency: true,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _reset,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              backgroundColor: context.appColors.buttonSecondaryBg.withValues(alpha: 0.12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              side: BorderSide(color: context.appColors.buttonPrimaryBg, width: 0.5),
            ),
            child: Text(
              AppLocalizations.of(context)!.translate('reset'),
              style: context.appTextStyles.bodyLg.copyWith(
                fontWeight: FontWeight.w600,
                color: context.appColors.buttonPrimaryBg,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _apply,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              backgroundColor: context.appColors.buttonSecondaryBg.withValues(alpha: 0.12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              side: BorderSide(color: context.appColors.buttonPrimaryBg, width: 0.5),
            ),
            child: Text(
              AppLocalizations.of(context)!.translate('apply'),
              style: context.appTextStyles.bodyLg.copyWith(
                fontWeight: FontWeight.w600,
                color: context.appColors.buttonPrimaryBg,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          children: [
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(context.tr('chess_grid_rooms_count_label', fallback: 'Количество комнат')),
                  const SizedBox(height: 4),
                  CustomDropdown<String>.search(
                    key: ValueKey('rooms-$_rooms'),
                    items: _roomOptions,
                    initialItem: _rooms,
                    hintText: context.tr('chess_grid_order_filter_select_count', fallback: 'Выберите количество'),
                    searchHintText: AppLocalizations.of(context)!.translate('search'),
                    overlayHeight: 280,
                    decoration: AppFieldStyle.dropdownDecoration(context),
                    onChanged: (value) => setState(() => _rooms = value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _card(
              GestureDetector(
                onTap: _pickDate,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(context.tr('chess_grid_order_filter_created_at', fallback: 'Дата создания')),
                            const SizedBox(height: 4),
                            Text(
                              _createdAt == null
                                  ? context.tr('select_date', fallback: 'Выберите дату')
                                  : _visibleDate(_createdAt!),
                              style: context.appTextStyles.bodyMd.copyWith(
                                fontWeight: FontWeight.w500,
                                color: _createdAt == null
                                    ? context.appColors.textSecondary
                                    : context.appColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_createdAt != null)
                        IconButton(
                          onPressed: () => setState(() => _createdAt = null),
                          icon: Icon(Icons.close_rounded, color: context.appColors.iconSecondary),
                        )
                      else
                        Icon(Icons.calendar_today, color: context.appColors.iconSecondary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _card(_range(
              context.tr('chess_grid_price_from', fallback: 'Цена от'),
              context.tr('chess_grid_price_to', fallback: 'Цена до'),
              _priceFrom,
              _priceTo,
            )),
            const SizedBox(height: 8),
            _card(_range(
              context.tr('chess_grid_order_filter_area_from', fallback: 'Общая площадь от м²'),
              context.tr('chess_grid_order_filter_area_to', fallback: 'Общая площадь до м²'),
              _areaFrom,
              _areaTo,
            )),
            const SizedBox(height: 8),
            _card(_range(
              context.tr('chess_grid_order_filter_price_sqm_from', fallback: 'Цена за м² от'),
              context.tr('chess_grid_order_filter_price_sqm_to', fallback: 'Цена за м² до'),
              _priceM2From,
              _priceM2To,
            )),
            const SizedBox(height: 8),
            _card(
              LeadWithManager(
                selectedLead: _clientId?.toString(),
                onSelectLead: (LeadData lead) {
                  setState(() => _clientId = lead.id);
                },
              ),
            ),
            const SizedBox(height: 8),
            _card(
              ManagerMultiSelectWidget(
                selectedManagers: _managers.map((manager) => manager.id.toString()).toList(),
                onSelectManagers: (managers) {
                  setState(() => _managers = managers);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
