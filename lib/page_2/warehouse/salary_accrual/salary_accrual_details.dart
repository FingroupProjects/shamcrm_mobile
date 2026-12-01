import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/page_2/salary_accrual_document_model.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/styled_action_button.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_accrual_form_screen.dart';
import 'package:crm_task_manager/page_2/widgets/document_confirm_dialog.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class SalaryAccrualDetails extends StatefulWidget {
  const SalaryAccrualDetails({
    super.key,
    required this.document,
    required this.canUpdate,
    required this.canDelete,
    required this.canApprove,
  });

  final SalaryAccrualDocument document;
  final bool canUpdate;
  final bool canDelete;
  final bool canApprove;

  @override
  State<SalaryAccrualDetails> createState() => _SalaryAccrualDetailsState();
}

class _SalaryAccrualDetailsState extends State<SalaryAccrualDetails> {
  final ApiService _api = ApiService();
  late SalaryAccrualDocument _document;
  bool _changed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _document = widget.document;
  }

  Future<void> _approve(bool approve) async {
    setState(() => _busy = true);
    try {
      if (approve) {
        await _api.approveSalaryDocuments([_document.id]);
      } else {
        await _api.unapproveSalaryDocuments([_document.id]);
      }
      if (!mounted) return;
      setState(() {
        _document = _document.copyWith(approved: approve ? 1 : 0);
        _changed = true;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _delete() async {
    final confirmed = await DocumentConfirmDialog.showDeleteConfirmation(
      context,
      _document.docNumber,
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _api.deleteSalaryDocument(_document.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _snack(String message) {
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
        backgroundColor: colors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final approved = _document.approved == 1;
    final created = _document.createdAt?.toLocal();
    final date = created == null
        ? '—'
        : DateFormat('dd.MM.yyyy HH:mm').format(created);

    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _changed) {
          // The route result is set by explicit pops. Back still reports change.
        }
      },
      child: Scaffold(
        backgroundColor: colors.surfacePrimary,
        appBar: AppBar(
          backgroundColor: colors.surfacePrimary,
          forceMaterialTransparency: true,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios, color: colors.iconPrimary, size: 24),
            onPressed: () => Navigator.pop(context, _changed),
          ),
          title: Text(
            l10n.translate('salary_document_no').replaceAll('{number}', _document.docNumber),
            style: TextStyle(
              fontSize: 20,
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            if (widget.canUpdate || widget.canDelete)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.canUpdate)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: l10n.translate('edit'),
                      onPressed: () async {
                        final saved = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                SalaryAccrualFormScreen(document: _document),
                          ),
                        );
                        if (saved == true && mounted) Navigator.pop(context, true);
                      },
                      icon: Image.asset(
                        'assets/icons/edit.png',
                        width: 24,
                        height: 24,
                        color: colors.iconPrimary,
                      ),
                    ),
                  if (widget.canDelete)
                    IconButton(
                      padding: const EdgeInsets.only(right: 8),
                      constraints: const BoxConstraints(),
                      tooltip: l10n.translate('delete'),
                      onPressed: _busy ? null : _delete,
                      icon: Image.asset(
                        'assets/icons/delete.png',
                        width: 24,
                        height: 24,
                        color: colors.iconPrimary,
                      ),
                    ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (widget.canApprove)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: StyledActionButton(
                  text: approved
                      ? l10n.translate('unapprove_document')
                      : l10n.translate('approve_document'),
                  icon: approved
                      ? Icons.cancel_outlined
                      : Icons.check_circle_outline,
                  color: approved ? colors.error : const Color(0xFF4CAF50),
                  onPressed: _busy ? () {} : () => _approve(!approved),
                ),
              ),
            _row(l10n.translate('created_at'), date),
            _row(
              l10n.translate('author'),
              _document.authorName.isEmpty ? '—' : _document.authorName,
            ),
            _row(l10n.translate('salary_month'), formatSalaryMonth(_document.month, l10n.translate)),
            _row(l10n.translate('employees'), '${_document.items.length}'),
            _row(l10n.translate('amount'), formatSalaryMoney(_document.payableSum)),
            _row(
              l10n.translate('status'),
              approved ? l10n.translate('approved') : l10n.translate('not_approved'),
            ),
            if ((_document.comment ?? '').trim().isNotEmpty)
              _row(l10n.translate('note'), _document.comment!),
            const SizedBox(height: 8),
            for (final item in _document.items) _employeeTable(item),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _employeeTable(SalaryAccrualItem item) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final columns = <({String label, String value, double width})>[
      (
        label: l10n.translate('salary_worked_days'),
        value: formatSalaryMoney(item.workedDays).replaceAll(',00', ''),
        width: 112,
      ),
      (
        label: l10n.translate('salary_base'),
        value: formatSalaryMoney(item.salary),
        width: 120,
      ),
      (
        label: l10n.translate('salary_bonus'),
        value: formatSalaryMoney(item.bonus),
        width: 112,
      ),
      (
        label: l10n.translate('salary_premium'),
        value: formatSalaryMoney(item.premium),
        width: 112,
      ),
      (
        label: l10n.translate('salary_other'),
        value: formatSalaryMoney(item.other),
        width: 112,
      ),
      (
        label: l10n.translate('salary_fine'),
        value: formatSalaryMoney(item.fine),
        width: 112,
      ),
    ];
    final tableWidth = columns.fold<double>(0, (sum, column) => sum + column.width);
    final name = item.employeeName.isEmpty
        ? l10n.translate('employee')
        : item.employeeName;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Text(
              name,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.fieldBorder),
              ),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: colors.surfacePrimary,
              ),
                child: SizedBox(
                  height: 76,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: tableWidth,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 34,
                            child: Row(
                              children: [
                                for (var i = 0; i < columns.length; i++)
                                  _gridCell(
                                    width: columns[i].width,
                                    header: true,
                                    last: i == columns.length - 1,
                                    child: Text(
                                      columns[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 42,
                            child: Row(
                              children: [
                                for (var i = 0; i < columns.length; i++)
                                  _gridCell(
                                    width: columns[i].width,
                                    last: i == columns.length - 1,
                                    bottom: false,
                                    child: Text(
                                      columns[i].value,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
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
            ),
          ),
          _summaryLine(l10n.translate('salary_total'), formatSalaryMoney(item.totalAccrued)),
          _summaryLine(l10n.translate('salary_payable'), formatSalaryMoney(item.payable)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _gridCell({
    required double width,
    required Widget child,
    bool header = false,
    bool last = false,
    bool bottom = true,
  }) {
    final colors = context.appColors;
    return Container(
      width: width,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: header ? colors.surfaceAccent : colors.surfacePrimary,
        border: Border(
          right: last
              ? BorderSide.none
              : BorderSide(color: colors.fieldBorder),
          bottom: bottom
              ? BorderSide(color: colors.fieldBorder)
              : BorderSide.none,
        ),
      ),
      child: child,
    );
  }

  Widget _summaryLine(String label, String value) {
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
}
