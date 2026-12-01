import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield_deadline.dart';
import 'package:crm_task_manager/models/page_2/employee_model.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_month_picker.dart';
import 'package:crm_task_manager/models/page_2/salary_accrual_document_model.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class SalaryAccrualFormScreen extends StatefulWidget {
  const SalaryAccrualFormScreen({super.key, this.document});

  final SalaryAccrualDocument? document;

  @override
  State<SalaryAccrualFormScreen> createState() =>
      _SalaryAccrualFormScreenState();
}

class _SalaryLine {
  int? employeeId;
  String employeeName = '';
  final workedDays = TextEditingController();
  final salary = TextEditingController();
  final bonus = TextEditingController();
  final premium = TextEditingController();
  final other = TextEditingController();
  final fine = TextEditingController();

  void dispose() {
    workedDays.dispose();
    salary.dispose();
    bonus.dispose();
    premium.dispose();
    other.dispose();
    fine.dispose();
  }

  double _number(TextEditingController controller) {
    final raw = controller.text.trim().replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(raw) ?? 0;
  }

  double get total =>
      _number(salary) + _number(bonus) + _number(premium) + _number(other);

  double get payable => total - _number(fine);
}

class _SalaryAccrualFormScreenState extends State<SalaryAccrualFormScreen> {
  final ApiService _api = ApiService();
  final _dateController = TextEditingController();
  final _monthController = TextEditingController();
  final _commentController = TextEditingController();
  final List<_SalaryLine> _lines = [];
  List<EmployeeModel> _employees = [];
  bool _loadingEmployees = true;
  bool _saving = false;
  bool _canApprove = false;
  String? _month;

  bool get _editing => widget.document != null;

  @override
  void initState() {
    super.initState();
    final document = widget.document;
    if (document == null) {
      final now = DateTime.now();
      _dateController.text = DateFormat('dd/MM/yyyy HH:mm').format(now);
      _month = _monthValue(now);
      _lines.add(_SalaryLine());
    } else {
      final date = document.documentDate ?? DateTime.now();
      _dateController.text = DateFormat('dd/MM/yyyy HH:mm').format(date);
      final parsed = DateTime.tryParse('${document.month}-01');
      _month = _monthValue(parsed ?? date);
      _commentController.text = document.comment ?? '';
      for (final item in document.items) {
        final line = _SalaryLine()
          ..employeeId = item.employeeId
          ..employeeName = item.employeeName;
        line.workedDays.text = _plain(item.workedDays);
        line.salary.text = _plain(item.salary);
        line.bonus.text = _plain(item.bonus);
        line.premium.text = _plain(item.premium);
        line.other.text = _plain(item.other);
        line.fine.text = _plain(item.fine);
        _lines.add(line);
      }
      if (_lines.isEmpty) _lines.add(_SalaryLine());
    }
    _load();
  }

  String _plain(double value) {
    if (value == 0) return '';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _writeMonthLabel();
  }

  String _monthValue(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';
  }

  void _setMonth(DateTime date) {
    _month = _monthValue(date);
    _writeMonthLabel();
  }

  void _writeMonthLabel() {
    final month = _month;
    if (month == null) return;
    _monthController.text = formatSalaryMonth(
      month,
      AppLocalizations.of(context)!.translate,
    );
  }

  Future<List<EmployeeModel>> _loadAllEmployees() async {
    final all = <EmployeeModel>[];
    for (var page = 1; page <= 10; page++) {
      final batch = await _api.getEmployees(page: page, perPage: 100);
      all.addAll(batch);
      if (batch.length < 100) break;
    }
    return all;
  }

  Future<void> _load() async {
    try {
      final employees = await _loadAllEmployees();
      final approve =
          await _api.hasPermission('salary_accrual_document.approve');
      if (!mounted) return;
      setState(() {
        _employees = employees;
        _canApprove = approve;
        _loadingEmployees = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingEmployees = false);
      _snack(error.toString().replaceFirst('Exception: ', ''), false);
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    _monthController.dispose();
    _commentController.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _pickMonth() async {
    final initial = DateTime.tryParse('${_month ?? ''}-01') ?? DateTime.now();
    final picked = await showSalaryMonthPicker(context, initial: initial);
    if (picked == null || !mounted) return;
    setState(() => _setMonth(picked));
  }

  Future<void> _save({required bool approve}) async {
    final lines = _lines.where((line) => line.employeeId != null).toList();
    if (_month == null || lines.isEmpty) {
      _snack(AppLocalizations.of(context)!.translate('salary_need_employee'), false);
      return;
    }
    final ids = lines.map((line) => line.employeeId).toSet();
    if (ids.length != lines.length) {
      _snack(AppLocalizations.of(context)!.translate('salary_duplicate_employee'), false);
      return;
    }

    DateTime date;
    try {
      date = DateFormat('dd/MM/yyyy HH:mm').parse(_dateController.text.trim());
    } catch (_) {
      _snack(AppLocalizations.of(context)!.translate('salary_need_date'), false);
      return;
    }

    setState(() => _saving = true);
    try {
      await _api.saveSalaryDocument(
        id: widget.document?.id,
        month: _month!,
        documentDate: DateFormat('yyyy-MM-dd').format(date),
        comment: _commentController.text.trim(),
        approve: approve,
        items: [
          for (final line in lines)
            SalaryAccrualItem(
              employeeId: line.employeeId!,
              employeeName: '',
              workedDays: line._number(line.workedDays),
              salary: line._number(line.salary),
              bonus: line._number(line.bonus),
              premium: line._number(line.premium),
              other: line._number(line.other),
              fine: line._number(line.fine),
            ),
        ],
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(error.toString().replaceFirst('Exception: ', ''), false);
    }
  }

  void _snack(String message, bool success) {
    final colors = context.appColors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.buttonPrimaryFg,
          ),
        ),
        backgroundColor: success ? colors.buttonPrimaryBg : colors.error,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: colors.surfacePrimary,
      appBar: AppBar(
        backgroundColor: colors.surfacePrimary,
        forceMaterialTransparency: true,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: colors.iconPrimary, size: 24),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _editing
              ? l10n.translate('salary_document_no').replaceAll('{number}', widget.document!.docNumber)
              : l10n.translate('salary_accrual'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 20,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: _loadingEmployees
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                CustomTextFieldDate(
                  controller: _dateController,
                  label: l10n.translate('salary_document_date'),
                  withTime: true,
                  onDateSelected: (value) {
                    setState(() => _dateController.text = value);
                  },
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: _pickMonth,
                  child: AbsorbPointer(
                    child: CustomTextField(
                      controller: _monthController,
                      label: l10n.translate('salary_month'),
                      hintText: l10n.translate('salary_select_month'),
                      readOnly: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _employeesTable(),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _commentController,
                  label: l10n.translate('note'),
                  hintText: l10n.translate('enter_comment'),
                  maxLines: 3,
                  keyboardType: TextInputType.multiline,
                ),
                const SizedBox(height: 24),
                _buttons(),
              ],
            ),
    );
  }

  static const double _tableHead = 36;
  static const double _tableRow = 52;

  List<({String label, double width})> _moneyColumns(AppLocalizations l10n) {
    return [
      (label: l10n.translate('salary_worked_days'), width: 112),
      (label: l10n.translate('salary_base'), width: 120),
      (label: l10n.translate('salary_bonus'), width: 112),
      (label: l10n.translate('salary_premium'), width: 112),
      (label: l10n.translate('salary_other'), width: 112),
      (label: l10n.translate('salary_fine'), width: 112),
    ];
  }

  Widget _employeesTable() {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final columns = _moneyColumns(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.translate('employees'),
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _lines.length; i++) ...[
          _employeeBlock(i, columns),
          const SizedBox(height: 10),
        ],
        TextButton.icon(
          onPressed: () => setState(() => _lines.add(_SalaryLine())),
          icon: Icon(Icons.add, color: colors.buttonPrimaryBg, size: 18),
          label: Text(
            l10n.translate('salary_add_employee'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colors.buttonPrimaryBg,
            ),
          ),
        ),
      ],
    );
  }

  Widget _employeeDropdown(
    int index,
    _SalaryLine line,
    Set<int?> taken,
    AppLocalizations l10n,
  ) {
    final colors = context.appColors;
    final options = <_EmployeeOption>[
      if (line.employeeId != null &&
          !_employees.any((employee) => employee.id == line.employeeId))
        _EmployeeOption(
          line.employeeId!,
          line.employeeName.isEmpty ? l10n.translate('employee') : line.employeeName,
          null,
        ),
      for (final employee in _employees)
        if (!taken.contains(employee.id) || employee.id == line.employeeId)
          _EmployeeOption(employee.id, employee.fullName, employee),
    ];
    final selected = options.cast<_EmployeeOption?>().firstWhere(
          (item) => item?.id == line.employeeId,
          orElse: () => null,
        );

    if (options.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: colors.fieldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.fieldBorder),
        ),
        child: Text(
          _loadingEmployees ? l10n.translate('search') : l10n.translate('employee'),
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      );
    }

    return CustomDropdown<_EmployeeOption>.search(
      key: ValueKey('salary-employee-$index-${line.employeeId}-${options.length}'),
      items: options,
      initialItem: selected,
      excludeSelected: false,
      canClear: false,
      overlayHeight: 320,
      searchHintText: l10n.translate('search'),
      noResultFoundText: l10n.translate('nothing_found'),
      hintText: l10n.translate('employee'),
      decoration: AppFieldStyle.dropdownDecoration(context),
      listItemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      listItemBuilder: (context, item, isSelected, onItemSelect) => Text(
        item.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          fontFamily: 'Gilroy',
        ),
      ),
      headerBuilder: (context, item, enabled) => Text(
        item.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontFamily: 'Gilroy',
          color: colors.textPrimary,
        ),
      ),
      hintBuilder: (context, hintText, enabled) => Text(
        hintText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          fontFamily: 'Gilroy',
          color: colors.textSecondary,
        ),
      ),
      onChanged: (value) {
        if (value == null) return;
        final salary = double.tryParse(value.employee?.salary ?? '');
        setState(() {
          line.employeeId = value.id;
          line.employeeName = value.name;
          line.salary.text = salary == null || salary == 0 ? '' : value.employee!.salary!;
        });
      },
    );
  }

  Widget _employeeBlock(
    int index,
    List<({String label, double width})> columns,
  ) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final line = _lines[index];
    final taken = _lines
        .where((item) => item != line && item.employeeId != null)
        .map((item) => item.employeeId)
        .toSet();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(child: _employeeDropdown(index, line, taken, l10n)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _lines.removeAt(index).dispose();
                        if (_lines.isEmpty) _lines.add(_SalaryLine());
                      });
                    },
                    icon: Icon(Icons.close, size: 18, color: colors.iconSecondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _horizontalTable(
                columns: columns,
                inputs: [
                  line.workedDays,
                  line.salary,
                  line.bonus,
                  line.premium,
                  line.other,
                  line.fine,
                ],
              ),
            ),
            _bottomLine(l10n.translate('salary_total'), formatSalaryMoney(line.total)),
            _bottomLine(l10n.translate('salary_payable'), formatSalaryMoney(line.payable)),
            const SizedBox(height: 6),
          ],
        ),
    );
  }

  Widget _bottomLine(String label, String value) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _horizontalTable({
    required List<({String label, double width})> columns,
    required List<TextEditingController> inputs,
  }) {
    final colors = context.appColors;
    final width = columns.fold<double>(0, (sum, column) => sum + column.width);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: SizedBox(
        height: _tableHead + _tableRow,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                Container(
                  height: _tableHead,
                  color: colors.surfaceAccent,
                  child: Row(
                    children: [
                      for (final column in columns)
                        SizedBox(
                          width: column.width,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                column.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  height: _tableRow,
                  child: Row(
                    children: [
                      for (var i = 0; i < columns.length; i++)
                        SizedBox(
                          width: columns[i].width,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: TextField(
                              controller: inputs[i],
                              textAlign: TextAlign.right,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                              ],
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                              decoration: _softField(hint: '0'),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _softField({String? hint}) {
    final colors = context.appColors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.fieldBorder),
    );
    return InputDecoration(
      isDense: true,
      hintText: hint,
      filled: true,
      fillColor: colors.surfacePrimary,
      hintStyle: TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: colors.textMuted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colors.buttonPrimaryBg),
      ),
    );
  }

  Widget _buttons() {
    final colors = context.appColors;
    return Row(
      children: [
        if (_canApprove) ...[
          Expanded(
            child: SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _saving ? null : () => _save(approve: true),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xff4CAF50)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  AppLocalizations.of(context)!.translate('approve_document'),
                  style: TextStyle(
                    fontSize: 14,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w600,
                    color: Color(0xff4CAF50),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _saving ? null : () => _save(approve: false),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.buttonPrimaryBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: _saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.buttonPrimaryFg,
                      ),
                    )
                  : Text(
                      AppLocalizations.of(context)!.translate('save'),
                      style: TextStyle(
                        fontSize: 14,
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w600,
                        color: colors.buttonPrimaryFg,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmployeeOption {
  final int id;
  final String name;
  final EmployeeModel? employee;

  const _EmployeeOption(this.id, this.name, this.employee);

  @override
  String toString() => name;

  @override
  bool operator ==(Object other) => other is _EmployeeOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
