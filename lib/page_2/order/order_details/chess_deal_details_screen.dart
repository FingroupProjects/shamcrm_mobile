import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/order_status/order_status_bloc.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/order_status/order_status_event.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/file_utils.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';
import 'package:crm_task_manager/models/page_2/order_status_model.dart';
import 'package:crm_task_manager/page_2/order/order_details/deal_contracts_section.dart';
import 'package:crm_task_manager/page_2/order/order_details/deal_installment_section.dart';
import 'package:crm_task_manager/page_2/order/order_details/new_chess_deal_screen.dart';
import 'package:crm_task_manager/page_2/order/order_details/residential_deal_store.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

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

class ChessDealDetailsScreen extends StatefulWidget {
  final int orderId;
  final Order order;
  final int? organizationId;
  final Function(int oldStatusId, int newStatusId)? onStatusUpdated;

  /// false — только просмотр (нет order.update): без редактирования и смены статуса.
  final bool canEdit;

  const ChessDealDetailsScreen({
    super.key,
    required this.orderId,
    required this.order,
    this.organizationId,
    this.onStatusUpdated,
    this.canEdit = true,
  });

  @override
  State<ChessDealDetailsScreen> createState() => _ChessDealDetailsScreenState();
}

class _ChessDealDetailsScreenState extends State<ChessDealDetailsScreen> {
  String _t(String key) => AppLocalizations.of(context)!.translate(key);

  final ApiService _api = ApiService();
  late Order _order;
  ResidentialDealData? _dealData;
  bool _isLoading = true;
  List<OrderStatus> _statuses = [];
  bool _isUpdatingStatus = false;
  bool _wasEdited = false;
  final bool _isDownloading = false;
  final Map<int, double> _downloadProgress = {};
  // tojsokhtmontj: показываем «Срок брони» (booking_days: 3 / 10).
  bool _isTojsokhtmontjTenant = false;

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    _api.isTojsokhtmontjTenant().then((value) {
      if (mounted && value) setState(() => _isTojsokhtmontjTenant = true);
    });
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Load latest order from API
      try {
        final fetched = await _api.getOrderDetails(widget.orderId);
        _order = fetched;
      } catch (_) {}

      // 2. Resolve residential deal data (server + local cache)
      _dealData = await ResidentialDealStore.resolve(_order);

      // 3. Load order statuses for status dropdown
      try {
        _statuses = await _api.getOrderStatuses();
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _changeStatus(int newStatusId) async {
    if (_isUpdatingStatus || newStatusId == _order.orderStatus.id) return;
    final oldStatusId = _order.orderStatus.id;
    setState(() => _isUpdatingStatus = true);

    try {
      final success = await _api.changeOrderStatus(
        orderId: _order.id,
        statusId: newStatusId,
        organizationId: widget.organizationId,
      );
      if (!success) {
        throw Exception(_t('deal_details_status_rejected'));
      }

      String statusName = _t('deal_details_status_n').replaceAll('{id}', '$newStatusId');
      for (final s in _statuses) {
        if (s.id == newStatusId) {
          statusName = s.name;
          break;
        }
      }

      setState(() {
        _order = _order.copyWith(
          orderStatus: OrderStatusName(id: newStatusId, name: statusName),
        );
      });

      widget.onStatusUpdated?.call(oldStatusId, newStatusId);
      context.read<OrderBloc>().add(FetchOrders(statusId: oldStatusId, forceRefresh: true));
      context.read<OrderBloc>().add(FetchOrders(statusId: newStatusId, forceRefresh: true));

      showCustomSnackBar(
        context: context,
        message: _t('deal_details_status_updated'),
        isSuccess: true,
      );
    } catch (e) {
      showCustomSnackBar(
        context: context,
        message: _t('deal_details_status_change_error').replaceAll('{error}', '$e'),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _openEdit() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewChessDealScreen(
          existingOrder: _order,
          existingData: _dealData,
        ),
      ),
    );

    if (result is Map && result['success'] == true) {
      _wasEdited = true;
      final newStatusId = result['statusId'] as int?;
      if (newStatusId != null && newStatusId != _order.orderStatus.id) {
        widget.onStatusUpdated?.call(_order.orderStatus.id, newStatusId);
      }
      await _loadInitialData();
      if (mounted) {
        showCustomSnackBar(
          context: context,
          message: _t('deal_details_deal_updated'),
          isSuccess: true,
        );
      }
    }
  }

  void _openLead() {
    if (_order.lead.id == 0) {
      showCustomSnackBar(context: context, message: _t('lead_not_found'), isSuccess: false);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeadDetailsScreen(
          leadId: _order.lead.id.toString(),
          leadName: _order.lead.name,
          leadStatus: '',
          statusId: 0,
        ),
      ),
    );
  }

  Future<void> _openOrderFile(OrderFile file) async {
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

  void _makeCall(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  String _formatPrice(double? price) {
    if (price == null) return '0';
    return NumberFormat('#,##0.00', 'ru_RU').format(price);
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final t = raw.trim();
    try {
      if (t.contains('-')) {
        final parsed = DateTime.parse(t);
        final dt = parsed.isUtc ? parsed.toLocal() : parsed;
        return DateFormat('dd.MM.yyyy').format(dt);
      }
    } catch (_) {}
    return t;
  }

  /// booking_days с сервера → «3 дня» / «10 дней»; null, если срока нет.
  String? _bookingTermLabel() {
    final days = int.tryParse(_order.rawJson?['booking_days']?.toString().trim() ?? '');
    if (days == null || days <= 0) return null;
    switch (days) {
      case 3:
        return _t('chess_grid_booking_term_3_days');
      case 10:
        return _t('chess_grid_booking_term_10_days');
    }
    return '$days';
  }

  String _dealTypeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'cash':
        return _t('chess_grid_order_deal_type_cash');
      case 'installment':
        return _t('chess_grid_order_deal_type_installment');
      case 'mixed':
        return _t('chess_grid_order_deal_type_mixed');
      default:
        return type;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final d = _dealData;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (_wasEdited) {
          widget.onStatusUpdated?.call(_order.orderStatus.id, _order.orderStatus.id);
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.textPrimary, size: 20),
            onPressed: () => Navigator.pop(context, {'success': _wasEdited}),
          ),
          title: Text(
            _t('chess_grid_res_deal_no').replaceAll('{number}', _order.orderNumber),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            if (widget.canEdit)
              IconButton(
                icon: Icon(Icons.edit_rounded, color: colors.buttonPrimaryBg),
                tooltip: _t('sp_edit'),
                onPressed: _openEdit,
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: colors.buttonPrimaryBg))
            : FestiveRefreshIndicator(
                onRefresh: _loadInitialData,
                color: colors.buttonPrimaryBg,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Bar & Date
                      _buildHeaderCard(colors),
                      const SizedBox(height: 14),

                      // Real Estate Property Card
                      _buildPropertyCard(colors, d),
                      const SizedBox(height: 14),

                      // Client & Manager Info
                      _buildClientCard(colors, d),
                      const SizedBox(height: 14),

                      // Owner Details (Passport, INN, Address)
                      _buildOwnerCard(colors, d),
                      const SizedBox(height: 14),
                      _buildFilesCard(colors),
                      const SizedBox(height: 14),

                      // Deal & Payment Parameters (Installment / Mixed)
                      _buildPaymentCard(colors, d),
                      if ((d?.dealType == 'installment' || d?.dealType == 'mixed')) ...[
                        const SizedBox(height: 14),
                        DealInstallmentSection(
                          orderId: widget.orderId,
                          currency: '',
                        ),
                      ],
                      const SizedBox(height: 14),
                      DealContractsSection(orderId: widget.orderId),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  String _formatCreatedDate() {
    DateTime? dt = _order.createdAt;
    final rawDate = _order.date;

    if (dt != null) {
      DateTime localDt;
      if (dt.isUtc) {
        localDt = dt.toLocal();
      } else {
        final rawStr = _order.rawJson?['created_at']?.toString() ?? rawDate ?? '';
        if (rawStr.endsWith('Z') || rawStr.endsWith('z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(rawStr)) {
          final parsed = DateTime.tryParse(rawStr);
          localDt = (parsed != null && parsed.isUtc) ? parsed.toLocal() : dt.toLocal();
        } else {
          // If server time has no timezone indicator in string, add local timezone offset (+5 for TJ/UZ)
          final offset = DateTime.now().timeZoneOffset;
          localDt = offset.inMinutes != 0 ? dt.add(offset) : dt.add(const Duration(hours: 5));
        }
      }
      return DateFormat('dd.MM.yyyy HH:mm').format(localDt);
    }

    if (rawDate != null && rawDate.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(rawDate.trim());
      if (parsed != null) {
        DateTime localDt;
        if (parsed.isUtc) {
          localDt = parsed.toLocal();
        } else if (rawDate.endsWith('Z') || rawDate.endsWith('z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(rawDate)) {
          localDt = parsed.toLocal();
        } else {
          final offset = DateTime.now().timeZoneOffset;
          localDt = offset.inMinutes != 0 ? parsed.add(offset) : parsed.add(const Duration(hours: 5));
        }
        return DateFormat('dd.MM.yyyy HH:mm').format(localDt);
      }
      return rawDate;
    }

    return '—';
  }

  Widget _buildHeaderCard(dynamic colors) {
    final statusList = _statuses.map((s) => _StatusOption(s.id, s.name)).toList();
    final selectedStatus = statusList.isNotEmpty
        ? statusList.firstWhere(
            (s) => s.id == _order.orderStatus.id,
            orElse: () => statusList.first,
          )
        : _StatusOption(_order.orderStatus.id, _order.orderStatus.name);

    final createdDateStr = _formatCreatedDate();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _t('deal_status'),
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              Text(
                _t('deal_details_created_at').replaceAll('{date}', createdDateStr),
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 11.5,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (statusList.isNotEmpty)
            CustomDropdown<_StatusOption>.search(
              key: ValueKey('status-drop-${_order.orderStatus.id}-${statusList.length}'),
              items: statusList,
              initialItem: selectedStatus,
              enabled: widget.canEdit && !_isUpdatingStatus,
              excludeSelected: false,
              canClear: false,
              overlayHeight: 280,
              searchHintText: _t('deal_details_search_status'),
              noResultFoundText: _t('chess_grid_nothing_found'),
              decoration: AppFieldStyle.dropdownDecoration(context),
              listItemPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              closedHeaderPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              listItemBuilder: (ctx, item, isSelected, onItemSelect) => Text(
                item.title,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
              headerBuilder: (ctx, selectedItem, enabled) => Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors.buttonPrimaryBg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    selectedItem.title,
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              onChanged: (value) {
                if (value != null) _changeStatus(value.id);
              },
            ),
        ],
      ),
    );
  }

  String _withoutStudio(String raw) {
    var value = raw.replaceAll(
      RegExp(r',?\s*(студи[яюи]|studio|studiya)', caseSensitive: false),
      '',
    );
    value = value
        .replaceAll(RegExp(r'\s+,'), ',')
        .replaceAll(RegExp(r',\s*$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return value.isEmpty ? raw.trim() : value;
  }

  Widget _buildPropertyCard(dynamic colors, ResidentialDealData? d) {
    final rawTitle = d?.goodName ??
        (_order.goods.isNotEmpty ? _order.goods.first.getCorrectGoodName() : _t('deal_details_unit_not_selected'));
    final goodTitle = _withoutStudio(rawTitle);
    final area = d?.totalArea ?? 0;
    final pricePerM2 = d?.pricePerM2 ?? 0;
    final total = d?.sum ?? _order.sum ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.buttonPrimaryBg.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.apartment_rounded, color: colors.buttonPrimaryBg, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goodTitle,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (d?.buildingName != null && d!.buildingName!.isNotEmpty)
                      Text(
                        d.buildingName!,
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          _buildInfoRow(_t('chess_grid_total_area'), area > 0 ? '$area м²' : '—', colors),
          const SizedBox(height: 8),
          _buildInfoRow(
            _t('chess_grid_res_price_per_square'),
            pricePerM2 > 0 ? '${_formatPrice(pricePerM2)}' : '—',
            colors,
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            _t('total_sum'),
            '${_formatPrice(total)}',
            colors,
            isHighlight: true,
          ),
        ],
      ),
    );
  }

  Widget _buildClientCard(dynamic colors, ResidentialDealData? d) {
    final phone = _order.phone.isNotEmpty
        ? _order.phone
        : (d?.phone?.isNotEmpty == true
            ? d!.phone!
            : (_order.lead.phone.isNotEmpty ? _order.lead.phone : ''));

    final managerName = _order.manager != null
        ? [
            _order.manager!.name,
            if (_order.manager!.lastname != null && _order.manager!.lastname!.trim().isNotEmpty)
              _order.manager!.lastname!.trim(),
          ].join(' ')
        : _t('deal_details_not_assigned');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLeadRow(colors),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _t('phone_use'),
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 13,
                  color: colors.textSecondary,
                ),
              ),
              Row(
                children: [
                  Text(
                    phone.isNotEmpty ? phone : '—',
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _makeCall(phone),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.phone_rounded, color: Colors.green, size: 16),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            _t('manager'),
            managerName.isNotEmpty ? managerName : _t('deal_details_not_assigned'),
            colors,
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            _t('author'),
            (_order.authorName ?? '').trim().isEmpty ? '—' : _order.authorName!.trim(),
            colors,
          ),
        ],
      ),
    );
  }

  Widget _buildLeadRow(dynamic colors) {
    final name = _order.lead.name.trim().isEmpty ? '—' : _order.lead.name.trim();
    final canOpen = _order.lead.id != 0;
    return GestureDetector(
      onTap: canOpen ? _openLead : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('deal_details_client_lead'),
            style: TextStyle(fontFamily: 'Golos', fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
                decoration: canOpen ? TextDecoration.underline : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilesCard(dynamic colors) {
    final files = _order.files.where((file) => file.name.trim().isNotEmpty || file.path.trim().isNotEmpty).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('deal_details_files'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (files.isEmpty)
            Text(
              _t('deal_details_no_file'),
              style: TextStyle(fontFamily: 'Golos', fontSize: 13, color: colors.textSecondary),
            )
          else
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: files.length,
                itemBuilder: (context, index) {
                  final file = files[index];
                  final extension = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'file';
                  return Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: GestureDetector(
                      onTap: file.path.trim().isEmpty || _isDownloading ? null : () => _openOrderFile(file),
                      child: SizedBox(
                        width: 100,
                        child: Column(
                          children: [
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Image.asset(
                                  'assets/icons/files/$extension.png',
                                  width: 60,
                                  height: 60,
                                  errorBuilder: (_, __, ___) => Image.asset('assets/icons/files/file.png', width: 60, height: 60),
                                ),
                                if (_downloadProgress.containsKey(file.id))
                                  CircularProgressIndicator(
                                    value: _downloadProgress[file.id],
                                    strokeWidth: 3,
                                    color: colors.buttonPrimaryBg,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              file.name.trim().isEmpty ? _t('file') : file.name.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, fontFamily: 'Gilroy', color: colors.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOwnerCard(dynamic colors, ResidentialDealData? d) {
    final owner = d?.ownerName ?? '';
    final gender = d?.gender == 'f' ? _t('deal_details_gender_female') : _t('deal_details_gender_male');
    final passport = d?.passport ?? '';
    final issuedBy = d?.passportIssuedBy ?? '';
    final issuedAt = _formatDate(d?.passportIssuedAt);
    final expiresAt = _formatDate(d?.passportExpiresAt);
    final birthDate = _formatDate(d?.ownerBirthDate);
    final inn = d?.inn != null && d!.inn! > 0 ? d.inn.toString() : '—';
    final address = d?.residenceAddress ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('deal_details_owner_data'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow(_t('chess_grid_res_owner_name'), owner.isNotEmpty ? owner : '—', colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('chess_grid_res_gender'), gender, colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('chess_grid_res_passport_series_number'), passport.isNotEmpty ? passport : '—', colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('deal_details_issued_by'), issuedBy.isNotEmpty ? issuedBy : '—', colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('chess_grid_res_issue_date'), issuedAt, colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('chess_grid_res_expiry_date'), expiresAt, colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('inn'), inn, colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('chess_grid_res_address'), address.isNotEmpty ? address : '—', colors),
          const SizedBox(height: 8),
          _buildInfoRow(_t('birth_date'), birthDate, colors),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(dynamic colors, ResidentialDealData? d) {
    final dealType = d?.dealType ?? 'cash';
    final isInstallment = dealType == 'installment' || dealType == 'mixed';
    final down = d?.downPayment ?? 0;
    final months = d?.installmentMonths ?? 12;
    final total = d?.sum ?? _order.sum ?? 0;
    final installment = (total - down).clamp(0.0, double.infinity);
    final monthly = months > 0 ? installment / months : 0.0;
    final firstPayment = _formatDate(d?.firstPaymentDate);
    final barter = d?.barterAmount ?? 0;
    final barterNote = d?.barterNote ?? '';
    final bookingTerm = _bookingTermLabel();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _t('deal_details_deal_params'),
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.buttonPrimaryBg.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _dealTypeLabel(dealType),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.buttonPrimaryBg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoRow(_t('chess_grid_res_deal_type'), _dealTypeLabel(dealType), colors),
          const SizedBox(height: 8),
          if (_isTojsokhtmontjTenant && bookingTerm != null) ...[
            _buildInfoRow(_t('chess_grid_booking_term'), bookingTerm, colors),
            const SizedBox(height: 8),
          ],
          _buildInfoRow(
            _t('chess_grid_order_total_cost'),
            '${_formatPrice(total)}',
            colors,
            isHighlight: true,
          ),

          if (isInstallment) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            _buildInfoRow(_t('chess_grid_order_down_payment'), '${_formatPrice(down)}', colors),
            const SizedBox(height: 8),
            _buildInfoRow(_t('chess_grid_pay_pdf_installment_term'), _t('chess_grid_pay_months_short').replaceAll('{months}', '$months'), colors),
            const SizedBox(height: 8),
            _buildInfoRow(_t('chess_grid_res_installment_sum'), '${_formatPrice(installment)}', colors),
            const SizedBox(height: 8),
            _buildInfoRow(_t('chess_grid_res_monthly_payment'), '${_formatPrice(monthly)}', colors),
            const SizedBox(height: 8),
            _buildInfoRow(_t('chess_grid_res_first_payment_date'), firstPayment, colors),

            if (dealType == 'mixed') ...[
              const SizedBox(height: 8),
              _buildInfoRow(_t('chess_grid_res_barter_value'), '${_formatPrice(barter)}', colors),
              if (barterNote.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildInfoRow(_t('deal_details_barter_note'), barterNote, colors),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, dynamic colors, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label:',
          style: TextStyle(
            fontFamily: 'Golos',
            fontSize: 13,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: isHighlight ? 15 : 13.5,
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
              color: isHighlight ? colors.buttonPrimaryBg : colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
