import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/core/theme/theme_extensions.dart';
import 'package:crm_task_manager/models/page_2/order_payment_model.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/styled_action_button.dart';
import 'package:crm_task_manager/page_2/warehouse/order_payments/create_order_payment_screen.dart';
import 'package:crm_task_manager/page_2/widgets/document_confirm_dialog.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';

class OrderPaymentDetailsScreen extends StatefulWidget {
  final OrderPayment payment;
  final VoidCallback? onPaymentUpdated;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasApprovePermission;

  const OrderPaymentDetailsScreen({
    super.key,
    required this.payment,
    this.onPaymentUpdated,
    this.hasUpdatePermission = true,
    this.hasDeletePermission = true,
    this.hasApprovePermission = true,
  });

  @override
  State<OrderPaymentDetailsScreen> createState() => _OrderPaymentDetailsScreenState();
}

class _OrderPaymentDetailsScreenState extends State<OrderPaymentDetailsScreen> {
  final ApiService _api = ApiService();
  late OrderPayment _payment;
  bool _isButtonLoading = false;
  bool _updated = false;

  @override
  void initState() {
    super.initState();
    _payment = widget.payment;
  }

  void _openLead() {
    final leadId = _payment.leadId;
    if (leadId == null || leadId == 0) {
      showCustomSnackBar(context: context, message: AppLocalizations.of(context)!.translate('order_payments_lead_not_found'), isSuccess: false);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeadDetailsScreen(
          leadId: leadId.toString(),
          leadName: _payment.buyer ?? '',
          leadStatus: '',
          statusId: 0,
        ),
      ),
    );
  }

  Future<void> _openDeal() async {
    final orderId = _payment.orderId;
    if (orderId == 0) {
      showCustomSnackBar(context: context, message: AppLocalizations.of(context)!.translate('order_payments_deal_not_found'), isSuccess: false);
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    var loaderOpen = true;
    void closeLoader() {
      if (!loaderOpen || !mounted) return;
      loaderOpen = false;
      Navigator.of(context, rootNavigator: true).pop();
    }

    try {
      final order = await _api.getOrderDetails(orderId);
      final controller = ChessGridController.instance;
      Apartment? apartment;
      ParkingSpot? parking;
      for (final good in order.goods) {
        final ids = [good.good.id, good.goodId, good.variantGood?.id ?? 0];
        for (final id in ids) {
          if (id <= 0) continue;
          apartment ??= controller.findApartmentById(id);
          parking ??= controller.findParkingById(id);
        }
        if (apartment != null || parking != null) break;
      }
      if (apartment == null && parking == null && order.goods.isNotEmpty) {
        final good = order.goods.first;
        final goodId = good.good.id > 0 ? good.good.id : good.goodId;
        if (goodId > 0) {
          final payload = await _api.getGoodById(goodId);
          final parsed = Apartment.fromGood(payload, complexId: controller.complex.id);
          if (parsed.id > 0) apartment = parsed;
        }
      }
      closeLoader();
      if (!mounted) return;
      await OrderCreateSheet.show(
        context: context,
        apartment: apartment,
        parking: apartment == null ? parking : null,
        existingOrder: order,
      );
    } catch (e) {
      closeLoader();
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Future<void> _approvePayment() async {
    setState(() => _isButtonLoading = true);
    try {
      final allocation = _payment.allocations.isNotEmpty
          ? _payment.allocations.map((a) => a.toJson()).toList()
          : [
              {
                'amount': _payment.amount,
                'type': 'unallocated',
                'obligation_id': null,
                'schedule_line_id': null,
              }
            ];
      await _api.confirmInstallmentPayment(
        orderId: _payment.orderId,
        paymentId: _payment.id,
        allocations: allocation,
      );
      if (!mounted) return;
      setState(() {
        _payment = _payment.copyWith(status: 'confirmed', confirmedAt: DateTime.now().toIso8601String());
        _updated = true;
      });
      showCustomSnackBar(context: context, message: AppLocalizations.of(context)!.translate('order_payments_confirmed_success'), isSuccess: true);
      widget.onPaymentUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(context: context, message: e.toString().replaceFirst('Exception: ', ''), isSuccess: false);
    } finally {
      if (mounted) setState(() => _isButtonLoading = false);
    }
  }

  Future<void> _unapprovePayment() async {
    setState(() => _isButtonLoading = true);
    try {
      await _api.reverseInstallmentPayment(
        orderId: _payment.orderId,
        paymentId: _payment.id,
        reason: 'Отмена проведения из складского учёта',
      );
      if (!mounted) return;
      setState(() {
        _payment = _payment.copyWith(status: 'reversed');
        _updated = true;
      });
      showCustomSnackBar(context: context, message: AppLocalizations.of(context)!.translate('order_payments_unconfirmed_success'), isSuccess: true);
      widget.onPaymentUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(context: context, message: e.toString().replaceFirst('Exception: ', ''), isSuccess: false);
    } finally {
      if (mounted) setState(() => _isButtonLoading = false);
    }
  }

  Future<void> _deletePayment() async {
    final confirmed = await DocumentConfirmDialog.showDeleteConfirmation(
      context,
      _payment.documentNumber ?? _payment.id.toString(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isButtonLoading = true);
    try {
      await _api.deleteOrderPayment(orderId: _payment.orderId, paymentId: _payment.id);
      if (!mounted) return;
      showCustomSnackBar(context: context, message: AppLocalizations.of(context)!.translate('order_payments_deleted'), isSuccess: true);
      widget.onPaymentUpdated?.call();
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(context: context, message: e.toString().replaceFirst('Exception: ', ''), isSuccess: false);
    } finally {
      if (mounted) setState(() => _isButtonLoading = false);
    }
  }

  Future<void> _editPayment() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateOrderPaymentScreen(existingPayment: _payment),
      ),
    );
    if (result == true && mounted) {
      _updated = true;
      widget.onPaymentUpdated?.call();
      Navigator.pop(context, true);
    }
  }

  Widget _buildTopActionButtons(dynamic colors) {
    if (_isButtonLoading) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: colors.buttonPrimaryBg),
          ),
        ),
      );
    }

    final buttons = <Widget>[];

    // Черновик и отменённый платёж можно провести (как документы в «Учёте»)
    if ((_payment.isDraft || _payment.isReversed) && widget.hasApprovePermission) {
      buttons.add(
        StyledActionButton(
          text: AppLocalizations.of(context)!.translate('approve_document'),
          icon: Icons.check_circle_outline,
          color: const Color(0xFF16A34A),
          onPressed: _approvePayment,
        ),
      );
    } else if (_payment.isConfirmed && widget.hasApprovePermission) {
      buttons.add(
        StyledActionButton(
          text: AppLocalizations.of(context)!.translate('unapprove_document'),
          icon: Icons.cancel_outlined,
          color: const Color(0xFFDC2626),
          onPressed: _unapprovePayment,
        ),
      );
    }

    if (buttons.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: buttons,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final docTitle = AppLocalizations.of(context)!.translate('order_payments_payment_no')
        .replaceAll('{number}', '${_payment.id}');

    final details = [
      {'label': '${AppLocalizations.of(context)!.translate('status')}:', 'value': _payment.statusLabel, 'color': _payment.statusColor(colors)},
      {'label': '${AppLocalizations.of(context)!.translate('chess_grid_pay_col_payment_date')}:', 'value': _payment.formattedPaidAt},
      {'label': '${AppLocalizations.of(context)!.translate('amount')}:', 'value': _payment.formattedAmount, 'strong': true},
      {'label': '${AppLocalizations.of(context)!.translate('payment_method')}:', 'value': _payment.methodLabel},
      {'label': '${AppLocalizations.of(context)!.translate('client_label')}:', 'value': _payment.buyer ?? '—'},
      {
        'label': '${AppLocalizations.of(context)!.translate('chess_grid_pay_deal')}:',
        'value': AppLocalizations.of(context)!.translate('chess_grid_pay_deal_no')
            .replaceAll('{number}', '${_payment.orderNumber ?? _payment.orderId}'),
      },
      if (_payment.object != null && _payment.object!.trim().isNotEmpty)
        {'label': '${AppLocalizations.of(context)!.translate('chess_grid_pay_object')}:', 'value': _payment.object!},
      if (_payment.orderSum != null)
        {'label': '${AppLocalizations.of(context)!.translate('chess_grid_pay_deal_sum')}:', 'value': _payment.formattedOrderSum},
      {'label': '${AppLocalizations.of(context)!.translate('manager')}:', 'value': _payment.manager ?? '—'},
      {'label': '${AppLocalizations.of(context)!.translate('author')}:', 'value': _payment.author ?? '—'},
      {'label': '${AppLocalizations.of(context)!.translate('chess_grid_pay_allocation')}:', 'value': _payment.allocationsSummary},
      if (_payment.comment != null && _payment.comment!.trim().isNotEmpty)
        {'label': '${AppLocalizations.of(context)!.translate('note')}:', 'value': _payment.comment!},
      if (_payment.confirmedAt != null)
        {'label': '${AppLocalizations.of(context)!.translate('order_payments_confirmed_at')}:', 'value': _payment.confirmedAt!},
    ];

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _updated && widget.onPaymentUpdated != null) {
          widget.onPaymentUpdated!();
        }
      },
      child: Scaffold(
        backgroundColor: colors.surfacePrimary,
        appBar: AppBar(
          backgroundColor: colors.surfacePrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            onPressed: () => Navigator.pop(context, _updated),
          ),
          title: Text(
            docTitle,
            style: TextStyle(fontFamily: 'Gilroy', fontSize: 17, fontWeight: FontWeight.bold, color: colors.textPrimary),
          ),
          actions: [
            if (widget.hasUpdatePermission)
              IconButton(
                tooltip: AppLocalizations.of(context)!.translate('sp_edit'),
                icon: Image.asset('assets/icons/edit.png', width: 22, height: 22, color: colors.iconPrimary),
                onPressed: _editPayment,
              ),
            if (widget.hasDeletePermission)
              IconButton(
                tooltip: AppLocalizations.of(context)!.translate('delete'),
                icon: Image.asset('assets/icons/delete.png', width: 22, height: 22, color: const Color(0xFFDC2626)),
                onPressed: _deletePayment,
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            _buildTopActionButtons(colors),
            _buildDetailsCard(
              details.map((d) {
                return {
                  'label': d['label']?.toString() ?? '',
                  'value': d['value']?.toString() ?? '',
                };
              }).toList(),
              colors,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    required AppThemeColors colors,
  }) {
    final opensLead = label == '${AppLocalizations.of(context)!.translate('client_label')}:';
    final opensDeal = label == '${AppLocalizations.of(context)!.translate('chess_grid_pay_deal')}:';
    final opens = opensLead || opensDeal;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: opens ? colors.buttonPrimaryBg : colors.textPrimary,
                decoration: opens ? TextDecoration.underline : null,
                decorationColor: colors.buttonPrimaryBg,
              ),
            ),
          ),
        ],
      ),
    );

    if (!opens) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: opensLead ? _openLead : _openDeal,
      child: row,
    );
  }

  Widget _buildDetailsCard(List<Map<String, String>> details, AppThemeColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        children: [
          for (int i = 0; i < details.length; i++) ...[
            _buildDetailRow(
              label: details[i]['label'] ?? '',
              value: details[i]['value'] ?? '',
              colors: colors,
            ),
            if (i < details.length - 1)
              Divider(height: 1, color: colors.borderSubtle.withValues(alpha: 0.5)),
          ],
        ],
      ),
    );
  }
}
