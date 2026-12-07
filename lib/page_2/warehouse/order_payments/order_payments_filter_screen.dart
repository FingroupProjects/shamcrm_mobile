import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/filter/deal/lead_manager_list.dart';
import 'package:crm_task_manager/custom_widget/filter/lead/multi_manager_list.dart';
import 'package:crm_task_manager/models/lead/lead_multi_model.dart';
import 'package:crm_task_manager/models/lead/manager_model.dart';
import 'package:crm_task_manager/models/user/author_data_response.dart';
import 'package:crm_task_manager/page_2/money/widgets/author_multi_select_widget.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

class _Pick {
  final int id;
  final String name;

  const _Pick(this.id, this.name);

  @override
  String toString() => name;

  @override
  bool operator ==(Object other) => other is _Pick && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class OrderPaymentsFilterScreen extends StatefulWidget {
  final Map<String, dynamic> initialFilters;
  final ValueChanged<Map<String, dynamic>> onApply;
  final VoidCallback onReset;

  const OrderPaymentsFilterScreen({
    super.key,
    required this.initialFilters,
    required this.onApply,
    required this.onReset,
  });

  @override
  State<OrderPaymentsFilterScreen> createState() => _OrderPaymentsFilterScreenState();
}

class _OrderPaymentsFilterScreenState extends State<OrderPaymentsFilterScreen> {
  List<_Pick> get _statuses => [
        _Pick(1, chessTr('order_payments_status_confirmed', 'Проведён')),
        _Pick(2, chessTr('order_payments_status_draft', 'Не проведён')),
        _Pick(3, chessTr('chess_grid_pay_st_reversed', 'Отменён')),
      ];
  static const Map<int, String> _statusValues = {
    1: 'confirmed',
    2: 'draft',
    3: 'reversed',
  };

  final ApiService _api = ApiService();
  DateTime? _from;
  DateTime? _to;
  List<_Pick> _complexes = [];
  List<_Pick> _buildings = [];
  List<_Pick> _apartments = [];
  _Pick? _complex;
  _Pick? _building;
  _Pick? _apartment;
  _Pick? _status;
  List<int> _managerIds = [];
  List<int> _leadIds = [];
  List<int> _authorIds = [];
  bool _loadingComplexes = true;
  bool _loadingBuildings = false;
  bool _loadingApartments = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFilters;
    _from = _parseDate(initial['created_at_from']?.toString());
    _to = _parseDate(initial['created_at_to']?.toString());
    _managerIds = (initial['manager_ids'] as List?)
            ?.map((id) => int.tryParse(id.toString()))
            .whereType<int>()
            .toList() ??
        [];
    _leadIds = (initial['lead_ids'] as List?)
            ?.map((id) => int.tryParse(id.toString()))
            .whereType<int>()
            .toList() ??
        [];
    _authorIds = (initial['author_ids'] as List?)
            ?.map((id) => int.tryParse(id.toString()))
            .whereType<int>()
            .toList() ??
        [];
    final status = initial['status']?.toString();
    _status = _statuses.cast<_Pick?>().firstWhere(
          (item) => item != null && _statusValues[item.id] == status,
          orElse: () => null,
        );
    _loadComplexes();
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

  Future<void> _loadComplexes() async {
    try {
      final complexes = await _api.getResidentialComplexes();
      if (!mounted) return;
      final items = complexes.map((item) => _Pick(item.id, item.name)).toList();
      final selectedId = int.tryParse(widget.initialFilters['residential_complex_id']?.toString() ?? '');
      setState(() {
        _complexes = items;
        _complex = items.cast<_Pick?>().firstWhere((item) => item?.id == selectedId, orElse: () => null);
        _loadingComplexes = false;
      });
      if (_complex != null) {
        await _loadBuildings(_complex!.id, restore: true);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingComplexes = false);
    }
  }

  Future<void> _loadBuildings(int complexId, {bool restore = false}) async {
    setState(() {
      _loadingBuildings = true;
      if (!restore) {
        _building = null;
        _apartment = null;
        _apartments = [];
      }
    });
    try {
      final buildings = await _api.getBuildings(residentialComplexId: complexId);
      if (!mounted) return;
      final items = buildings.where((item) => item.id != null).map((item) => _Pick(item.id!, item.name)).toList();
      _Pick? selected;
      if (restore) {
        final selectedId = int.tryParse(widget.initialFilters['building_id']?.toString() ?? '');
        selected = items.cast<_Pick?>().firstWhere((item) => item?.id == selectedId, orElse: () => null);
      }
      setState(() {
        _buildings = items;
        _building = selected;
        _loadingBuildings = false;
      });
      if (selected != null) {
        await _loadApartments(selected.id, restore: true);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingBuildings = false);
    }
  }

  Future<void> _loadApartments(int buildingId, {bool restore = false}) async {
    setState(() {
      _loadingApartments = true;
      if (!restore) _apartment = null;
    });
    try {
      final apartments = await _api.getApartmentsByBuilding(
        buildingId: buildingId,
        residentialComplexId: _complex?.id,
      );
      if (!mounted) return;
      final items = apartments.map((Apartment item) => _Pick(item.id, '№ ${item.number}')).toList();
      _Pick? selected;
      if (restore) {
        final selectedId = int.tryParse(widget.initialFilters['good_id']?.toString() ?? '');
        selected = items.cast<_Pick?>().firstWhere((item) => item?.id == selectedId, orElse: () => null);
      }
      setState(() {
        _apartments = items;
        _apartment = selected;
        _loadingApartments = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingApartments = false);
    }
  }

  Future<void> _pickDates() async {
    final colors = context.appColors;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _from != null && _to != null ? DateTimeRange(start: _from!, end: _to!) : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: colors.buttonPrimaryBg,
              onPrimary: colors.buttonPrimaryFg,
              surface: colors.surfacePrimary,
              onSurface: colors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _from = picked.start;
      _to = picked.end;
    });
  }

  Map<String, dynamic> _collect() {
    final filters = <String, dynamic>{};
    if (_from != null) filters['created_at_from'] = _queryDate(_from!);
    if (_to != null) filters['created_at_to'] = _queryDate(_to!);
    if (_complex != null) filters['residential_complex_id'] = _complex!.id.toString();
    if (_building != null) filters['building_id'] = _building!.id.toString();
    if (_apartment != null) filters['good_id'] = _apartment!.id.toString();
    if (_managerIds.isNotEmpty) filters['manager_ids'] = _managerIds;
    if (_leadIds.isNotEmpty) filters['lead_ids'] = _leadIds;
    if (_status != null) {
      filters['status'] = _statusValues[_status!.id];
      filters['payment_status'] = _statusValues[_status!.id];
    }
    if (_authorIds.isNotEmpty) filters['author_ids'] = _authorIds;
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

  Widget _card(Widget child) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: context.appColors.surfacePrimary,
      shadowColor: context.appColors.shadowColor,
      child: Padding(padding: const EdgeInsets.all(8), child: child),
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

  Widget _dropdown({
    required String label,
    required String hint,
    required List<_Pick> items,
    required _Pick? selected,
    required ValueChanged<_Pick?> onChanged,
    bool loading = false,
    String? lockedHint,
  }) {
    if (lockedHint != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: context.appColors.fieldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: Text(
              lockedHint,
              style: context.appTextStyles.bodyMd.copyWith(
                fontWeight: FontWeight.w500,
                color: context.appColors.textSecondary,
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 4),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: context.appColors.fieldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: Text(
              AppLocalizations.of(context)!.translate('no_data'),
              style: context.appTextStyles.bodyMd.copyWith(
                fontWeight: FontWeight.w500,
                color: context.appColors.textSecondary,
              ),
            ),
          )
        else
          CustomDropdown<_Pick>.search(
            key: ValueKey('$label-${selected?.id}-${items.length}'),
            items: items,
            initialItem: selected != null && items.contains(selected) ? selected : null,
            hintText: hint,
            searchHintText: AppLocalizations.of(context)!.translate('search'),
            overlayHeight: 320,
            decoration: AppFieldStyle.dropdownDecoration(context),
            onChanged: onChanged,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateText = _from != null && _to != null
        ? '${_visibleDate(_from!)} - ${_visibleDate(_to!)}'
        : AppLocalizations.of(context)!.translate('select_date');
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
              GestureDetector(
                onTap: _pickDates,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(AppLocalizations.of(context)!.translate('chess_grid_order_filter_created_at')),
                            const SizedBox(height: 4),
                            Text(
                              dateText,
                              style: context.appTextStyles.bodyMd.copyWith(
                                fontWeight: FontWeight.w500,
                                color: _from == null ? context.appColors.textSecondary : context.appColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_from != null)
                        IconButton(
                          onPressed: () => setState(() {
                            _from = null;
                            _to = null;
                          }),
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
            _card(_dropdown(
              label: AppLocalizations.of(context)!.translate('chess_grid_complex_label'),
              hint: AppLocalizations.of(context)!.translate('chess_grid_select_complex'),
              items: _complexes,
              selected: _complex,
              loading: _loadingComplexes,
              onChanged: (value) {
                setState(() {
                  _complex = value;
                  _building = null;
                  _apartment = null;
                  _buildings = [];
                  _apartments = [];
                });
                if (value != null) _loadBuildings(value.id);
              },
            )),
            const SizedBox(height: 8),
            _card(_dropdown(
              label: AppLocalizations.of(context)!.translate('chess_grid_building'),
              hint: AppLocalizations.of(context)!.translate('chess_grid_select_building'),
              items: _buildings,
              selected: _building,
              loading: _loadingBuildings,
              lockedHint: _complex == null ? AppLocalizations.of(context)!.translate('order_payments_select_complex_first') : null,
              onChanged: (value) {
                setState(() {
                  _building = value;
                  _apartment = null;
                  _apartments = [];
                });
                if (value != null) _loadApartments(value.id);
              },
            )),
            const SizedBox(height: 8),
            _card(_dropdown(
              label: AppLocalizations.of(context)!.translate('chess_grid_apartment'),
              hint: AppLocalizations.of(context)!.translate('order_payments_select_apartment'),
              items: _apartments,
              selected: _apartment,
              loading: _loadingApartments,
              lockedHint: _building == null ? AppLocalizations.of(context)!.translate('order_payments_select_building_first') : null,
              onChanged: (value) => setState(() => _apartment = value),
            )),
            const SizedBox(height: 8),
            _card(ManagerMultiSelectWidget(
              selectedManagers: _managerIds.map((id) => id.toString()).toList(),
              onSelectManagers: (List<ManagerData> managers) {
                setState(() => _managerIds = managers.map((manager) => manager.id).toList());
              },
            )),
            const SizedBox(height: 8),
            _card(LeadMultiSelectWidget(
              selectedLeads: _leadIds,
              onSelectLeads: (List<LeadData> leads) {
                setState(() => _leadIds = leads.map((lead) => lead.id).toList());
              },
            )),
            const SizedBox(height: 8),
            _card(_dropdown(
              label: AppLocalizations.of(context)!.translate('payment_status'),
              hint: AppLocalizations.of(context)!.translate('chess_grid_select_status'),
              items: _statuses,
              selected: _status,
              onChanged: (value) => setState(() => _status = value),
            )),
            const SizedBox(height: 8),
            _card(AuthorMultiSelectWidget(
              selectedAuthors: _authorIds.map((id) => id.toString()).toList(),
              onSelectAuthors: (List<AuthorData> authors) {
                setState(() => _authorIds = authors.map((author) => author.id).toList());
              },
            )),
          ],
        ),
      ),
    );
  }
}
