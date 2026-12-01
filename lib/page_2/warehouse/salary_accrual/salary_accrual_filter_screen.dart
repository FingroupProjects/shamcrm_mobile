import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/models/page_2/employee_model.dart';
import 'package:crm_task_manager/models/page_2/salary_accrual_document_model.dart';
import 'package:crm_task_manager/page_2/money/widgets/author_multi_select_widget.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_month_picker.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

class _StatusOption {
  final String id;
  final String label;

  const _StatusOption(this.id, this.label);

  @override
  String toString() => label;

  @override
  bool operator ==(Object other) => other is _StatusOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class _EmployeeOption {
  final int id;
  final String name;

  const _EmployeeOption(this.id, this.name);

  @override
  String toString() => name;

  @override
  bool operator ==(Object other) => other is _EmployeeOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class SalaryAccrualFilterScreen extends StatefulWidget {
  const SalaryAccrualFilterScreen({
    super.key,
    required this.initialFilters,
    required this.onApply,
    required this.onReset,
  });

  final Map<String, dynamic> initialFilters;
  final ValueChanged<Map<String, dynamic>> onApply;
  final VoidCallback onReset;

  @override
  State<SalaryAccrualFilterScreen> createState() =>
      _SalaryAccrualFilterScreenState();
}

class _SalaryAccrualFilterScreenState extends State<SalaryAccrualFilterScreen> {
  static const _allEmployees = _EmployeeOption(-1, '');
  final ApiService _api = ApiService();
  DateTime? _from;
  DateTime? _to;
  String? _month;
  String? _status;
  List<String> _authorIds = [];
  List<_EmployeeOption> _employees = [];
  List<_EmployeeOption> _selectedEmployees = [];
  bool _loadingEmployees = true;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFilters;
    _from = _parseDate(initial['created_at_from']?.toString());
    _to = _parseDate(initial['created_at_to']?.toString());
    _month = initial['month']?.toString();
    _status = initial['status']?.toString();
    _authorIds = (initial['author_ids'] as List?)
            ?.map((id) => id.toString())
            .toList() ??
        [];
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    try {
      final employees = await _api.getEmployees(page: 1, perPage: 100);
      if (!mounted) return;
      final selected = (widget.initialFilters['employee_ids'] as List?)
              ?.map((id) => int.tryParse(id.toString()))
              .whereType<int>()
              .toSet() ??
          <int>{};
      final options = employees
          .map((EmployeeModel item) => _EmployeeOption(item.id, item.fullName))
          .toList();
      setState(() {
        _employees = options;
        _selectedEmployees =
            options.where((item) => selected.contains(item.id)).toList();
        _loadingEmployees = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingEmployees = false);
    }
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

  Future<void> _pickDates() async {
    final colors = context.appColors;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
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
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _from = picked.start;
      _to = picked.end;
    });
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final initial =
        _month == null ? now : DateTime.tryParse('$_month-01') ?? now;
    final picked = await showSalaryMonthPicker(context, initial: initial);
    if (picked == null || !mounted) return;
    setState(() {
      _month =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}';
    });
  }

  Map<String, dynamic> _collect() {
    final filters = <String, dynamic>{};
    if (_month != null && _month!.isNotEmpty) filters['month'] = _month;
    if (_status != null && _status!.isNotEmpty) filters['status'] = _status;
    if (_from != null) filters['created_at_from'] = _queryDate(_from!);
    if (_to != null) filters['created_at_to'] = _queryDate(_to!);
    if (_authorIds.isNotEmpty) filters['author_ids'] = _authorIds;
    if (_selectedEmployees.isNotEmpty) {
      filters['employee_ids'] =
          _selectedEmployees.map((item) => item.id).toList();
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

  bool _sameIds(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    return left.toSet().containsAll(right);
  }

  bool _sameEmployees(List<_EmployeeOption> left, List<_EmployeeOption> right) {
    if (left.length != right.length) return false;
    final ids = left.map((item) => item.id).toSet();
    return right.every((item) => ids.contains(item.id));
  }

  void _toggleAllEmployees() {
    setState(() {
      final allSelected = _employees.isNotEmpty &&
          _selectedEmployees.length == _employees.length;
      _selectedEmployees = allSelected
          ? <_EmployeeOption>[]
          : List<_EmployeeOption>.from(_employees);
    });
  }

  TextStyle _optionStyle() {
    return TextStyle(
      fontFamily: 'Gilroy',
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: context.appColors.textPrimary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.appColors;
    final statuses = [
      _StatusOption('approved', l10n.translate('approved')),
      _StatusOption('not_approved', l10n.translate('not_approved')),
      _StatusOption('deleted', l10n.translate('salary_status_deleted')),
    ];
    final selectedStatus = statuses.cast<_StatusOption?>().firstWhere(
          (item) => item?.id == _status,
          orElse: () => null,
        );
    final dateText = _from != null && _to != null
        ? '${_visibleDate(_from!)} - ${_visibleDate(_to!)}'
        : l10n.translate('select_date');
    final monthText = _month == null || _month!.isEmpty
        ? l10n.translate('salary_select_month')
        : formatSalaryMonth(_month!, l10n.translate);

    return Scaffold(
      backgroundColor: colors.backgroundSecondary,
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(
          l10n.translate('filter'),
          style: context.appTextStyles.titleLg.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        backgroundColor: colors.surfacePrimary,
        forceMaterialTransparency: true,
        elevation: 0,
        actions: [
          _barButton(l10n.translate('reset'), _reset),
          const SizedBox(width: 8),
          _barButton(l10n.translate('apply'), _apply),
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
                  _label(l10n.translate('salary_month')),
                  const SizedBox(height: 4),
                  Material(
                    color: colors.fieldBg,
                    borderRadius: AppFieldStyle.radius,
                    child: InkWell(
                      onTap: _pickMonth,
                      borderRadius: AppFieldStyle.radius,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          borderRadius: AppFieldStyle.radius,
                          border: AppFieldStyle.dropdownBorder(context),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                monthText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ).copyWith(
                                  color: _month == null
                                      ? colors.textSecondary
                                      : colors.textPrimary,
                                ),
                              ),
                            ),
                            if (_month != null)
                              GestureDetector(
                                onTap: () => setState(() => _month = null),
                                child: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: colors.iconSecondary,
                                ),
                              ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: colors.iconSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(l10n.translate('status')),
                  const SizedBox(height: 4),
                  CustomDropdown<_StatusOption>.search(
                    key: ValueKey('salary-status-$_status'),
                    items: statuses,
                    initialItem: selectedStatus,
                    hintText: l10n.translate('status'),
                    searchHintText: l10n.translate('search'),
                    decoration: AppFieldStyle.dropdownDecoration(context),
                    onChanged: (value) => setState(() => _status = value?.id),
                  ),
                ],
              ),
            ),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(l10n.translate('created_at')),
                  const SizedBox(height: 4),
                  Material(
                    color: colors.fieldBg,
                    borderRadius: AppFieldStyle.radius,
                    child: InkWell(
                      onTap: _pickDates,
                      borderRadius: AppFieldStyle.radius,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          borderRadius: AppFieldStyle.radius,
                          border: AppFieldStyle.dropdownBorder(context),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                dateText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ).copyWith(
                                  color: _from == null
                                      ? colors.textSecondary
                                      : colors.textPrimary,
                                ),
                              ),
                            ),
                            if (_from != null)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _from = null;
                                  _to = null;
                                }),
                                child: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: colors.iconSecondary,
                                ),
                              ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: colors.iconSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _card(
              AuthorMultiSelectWidget(
                selectedAuthors: _authorIds,
                onSelectAuthors: (authors) {
                  final ids =
                      authors.map((author) => author.id.toString()).toList();
                  if (_sameIds(_authorIds, ids)) return;
                  setState(() => _authorIds = ids);
                },
              ),
            ),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(l10n.translate('employees')),
                  const SizedBox(height: 4),
                  if (_loadingEmployees)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else if (_employees.isEmpty)
                    Text(
                      l10n.translate('salary_select_employees'),
                      style: context.appTextStyles.bodyMd.copyWith(
                        color: colors.textSecondary,
                      ),
                    )
                  else
                    CustomDropdown<_EmployeeOption>.multiSelectSearch(
                      items: [_allEmployees, ..._employees],
                      initialItems: _selectedEmployees,
                      hintText: l10n.translate('salary_select_employees'),
                      searchHintText: l10n.translate('search'),
                      overlayHeight: 400,
                      decoration: AppFieldStyle.dropdownDecoration(context),
                      listItemBuilder:
                          (context, item, isSelected, onItemSelect) {
                        if (item.id == _allEmployees.id) {
                          final allSelected = _employees.isNotEmpty &&
                              _selectedEmployees.length == _employees.length;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: GestureDetector(
                              onTap: _toggleAllEmployees,
                              child: Row(
                                children: [
                                  _FilterCheck(isSelected: allSelected),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      l10n.translate('select_all'),
                                      style: _optionStyle(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              _FilterCheck(isSelected: isSelected),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(item.name, style: _optionStyle()),
                              ),
                            ],
                          ),
                        );
                      },
                      headerListBuilder: (context, hint, enabled) {
                        final label = _selectedEmployees.isEmpty
                            ? l10n.translate('salary_select_employees')
                            : _selectedEmployees
                                .map((item) => item.name)
                                .join(', ');
                        return Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _optionStyle().copyWith(
                            color: _selectedEmployees.isEmpty
                                ? colors.textSecondary
                                : colors.textPrimary,
                          ),
                        );
                      },
                      onListChanged: (values) {
                        final people = values
                            .where((item) => item.id != _allEmployees.id)
                            .toList();
                        if (_sameEmployees(_selectedEmployees, people)) return;
                        setState(() => _selectedEmployees = people);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barButton(String text, VoidCallback onPressed) {
    final colors = context.appColors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        backgroundColor: colors.buttonSecondaryBg.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: colors.buttonPrimaryBg, width: 0.5),
      ),
      child: Text(
        text,
        style: context.appTextStyles.bodyLg.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.buttonPrimaryBg,
        ),
      ),
    );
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
}

class _FilterCheck extends StatelessWidget {
  const _FilterCheck({required this.isSelected});

  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        border: Border.all(color: colors.buttonPrimaryBg, width: 1),
        borderRadius: BorderRadius.circular(4),
        color: isSelected ? colors.buttonPrimaryBg : Colors.transparent,
      ),
      child: isSelected
          ? Icon(Icons.check, color: colors.buttonPrimaryFg, size: 14)
          : null,
    );
  }
}
