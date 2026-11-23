import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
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

  Future<void> _load() async {
    try {
      final employees = await _api.getEmployees(page: 1, perPage: 100);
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
                Text(
                  '${l10n.translate('employees')} ${_lines.where((line) => line.employeeId != null).length}',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _lines.length; i++) ...[
                  _lineCard(i),
                  const SizedBox(height: 12),
                ],
                TextButton.icon(
                  onPressed: () => setState(() => _lines.add(_SalaryLine())),
                  icon: Icon(Icons.add, color: colors.buttonPrimaryBg),
                  label: Text(
                    l10n.translate('salary_add_employee'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.buttonPrimaryBg,
                    ),
                  ),
                ),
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

  Widget _lineCard(int index) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final line = _lines[index];
    final taken = _lines
        .where((item) => item != line && item.employeeId != null)
        .map((item) => item.employeeId)
        .toSet();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: line.employeeId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.translate('employee'),
                    labelStyle: TextStyle(
                      fontFamily: 'Gilroy',
                      color: colors.textSecondary,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    if (line.employeeId != null &&
                        !_employees.any((employee) => employee.id == line.employeeId))
                      DropdownMenuItem(
                        value: line.employeeId,
                        child: Text(
                          line.employeeName.isEmpty
                              ? l10n.translate('employee')
                              : line.employeeName,
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 16,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    for (final employee in _employees)
                      if (!taken.contains(employee.id) ||
                          employee.id == line.employeeId)
                        DropdownMenuItem(
                          value: employee.id,
                          child: Text(
                            employee.fullName,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                  ],
                  onChanged: (value) {
                    final employee = _employees.cast<EmployeeModel?>().firstWhere(
                          (item) => item?.id == value,
                          orElse: () => null,
                        );
                    setState(() {
                      line.employeeId = value;
                      final salary = double.tryParse(employee?.salary ?? '');
                      line.salary.text =
                          salary == null || salary == 0 ? '' : employee!.salary!;
                    });
                  },
                ),
              ),
              IconButton(
                onPressed: _lines.length == 1
                    ? null
                    : () {
                        setState(() {
                          _lines.removeAt(index).dispose();
                        });
                      },
                icon: Icon(Icons.delete_outline, color: colors.error),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _moneyField(line.workedDays, l10n.translate('salary_worked_days')),
          const SizedBox(height: 12),
          _moneyField(line.salary, l10n.translate('salary_base')),
          const SizedBox(height: 12),
          _moneyField(line.bonus, l10n.translate('salary_bonus')),
          const SizedBox(height: 12),
          _moneyField(line.premium, l10n.translate('salary_premium')),
          const SizedBox(height: 12),
          _moneyField(line.other, l10n.translate('salary_other')),
          const SizedBox(height: 12),
          _moneyField(line.fine, l10n.translate('salary_fine')),
          const SizedBox(height: 12),
          _readonly(l10n.translate('salary_total'), formatSalaryMoney(line.total)),
          const SizedBox(height: 8),
          _readonly(l10n.translate('salary_payable'), formatSalaryMoney(line.payable)),
        ],
      ),
    );
  }

  Widget _moneyField(TextEditingController controller, String label) {
    return CustomTextField(
      controller: controller,
      label: label,
      hintText: '0',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _readonly(String label, String value) {
    final colors = context.appColors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              color: colors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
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
