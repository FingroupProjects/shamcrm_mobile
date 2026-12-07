import 'package:crm_task_manager/page_2/order/order_details/chess_deal_details_screen.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/core/theme/theme_extensions.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';
import 'package:crm_task_manager/models/user/author_data_response.dart';
import 'package:crm_task_manager/page_2/order/order_details/order_details_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart' hide Order;
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/page_2/order/order_details/order_dropdown_bottom_dialog.dart';
import 'package:crm_task_manager/page_2/order/order_details/payment_status_style.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OrderCard extends StatefulWidget {
  final Order order;
  final int? organizationId;
  final void Function(int oldStatusId, int newStatusId) onStatusUpdated;
  final void Function(int newStatusId) onStatusId;
  final Function(int) onTabChange;
  final bool residentialDeal;

  /// false — сделку нельзя открыть на редактирование и сменить статус
  /// (в Шахматке нет права «Бронирование квартир»).
  final bool canManageDeals;

  const OrderCard({
    required this.order,
    this.organizationId,
    required this.onStatusUpdated,
    required this.onStatusId,
    required this.onTabChange,
    this.residentialDeal = false,
    this.canManageDeals = true,
    super.key,
  });

  @override
  _OrderCardState createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  late String dropdownValue; 
  late int statusId;  
  int? currencyId;
  bool _hideTojsokhtmontjOrderPaymentBadges = false;

  // Одна загрузка валюты на все карточки списка.
  // Иначе каждая карточка бьёт в API и после скролла вызывает setState уже уничтоженная.
  static int? _sharedCurrencyId;
  static Future<int?>? _sharedCurrencyRequest;
  static final Map<int, String> _authorNames = {};
  static Future<void>? _authorsRequest;
  String? _resolvedAuthorName;

  @override
  void initState() {
    super.initState();
    statusId = widget.order.orderStatus.id;
    dropdownValue = widget.order.orderStatus.name;
    _loadTenantFlags();
    _loadCurrencyId();
    if (widget.residentialDeal) _loadAuthorName();
  }

  @override
  void didUpdateWidget(covariant OrderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.residentialDeal) return;
    if (oldWidget.order.id != widget.order.id ||
        oldWidget.order.authorId != widget.order.authorId ||
        oldWidget.order.authorName != widget.order.authorName) {
      _resolvedAuthorName = null;
      _loadAuthorName();
    }
  }

  Future<void> _loadAuthorName() async {
    final existing = (widget.order.authorName ?? '').trim();
    if (existing.isNotEmpty) return;
    final id = widget.order.authorId;
    if (id == null || id <= 0) return;

    final cached = _authorNames[id];
    if (cached != null) {
      if (!mounted) return;
      setState(() => _resolvedAuthorName = cached);
      return;
    }

    try {
      await (_authorsRequest ??= _loadAuthorsOnce());
    } catch (_) {
      _authorsRequest = null;
    }
    if (!mounted) return;
    final name = _authorNames[id];
    if (name == null || name.isEmpty) return;
    setState(() => _resolvedAuthorName = name);
  }

  static Future<void> _loadAuthorsOnce() async {
    final response = await ApiService().getAllAuthor();
    for (final AuthorData author in response.result ?? const <AuthorData>[]) {
      final name = [author.name, author.lastname]
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(' ');
      if (name.isNotEmpty) _authorNames[author.id] = name;
    }
  }

  Future<void> _loadTenantFlags() async {
    final shouldHideOrderPaymentBadges =
        await ApiService().isTojsokhtmontjTenant();
    if (!mounted) return;

    setState(() {
      _hideTojsokhtmontjOrderPaymentBadges = shouldHideOrderPaymentBadges;
    });
  }

  Future<void> _loadCurrencyId() async {
    try {
      final resolvedCurrencyId = await _resolveCurrencyId();
      if (!mounted || resolvedCurrencyId == null) return;

      setState(() {
        currencyId = resolvedCurrencyId;
      });
    } catch (e) {
      if (kDebugMode) {
        //print('OrderCard: Ошибка загрузки currency_id: $e');
      }
      if (!mounted) return;
      setState(() {
        currencyId = 1;
      });
    }
  }

  static Future<int?> _resolveCurrencyId() {
    final cached = _sharedCurrencyId;
    if (cached != null && cached != 0) {
      return Future<int?>.value(cached);
    }

    return _sharedCurrencyRequest ??= _loadCurrencyIdOnce();
  }

  static Future<int?> _loadCurrencyIdOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCurrencyId = prefs.getInt('currency_id');
      if (savedCurrencyId != null && savedCurrencyId != 0) {
        _sharedCurrencyId = savedCurrencyId;
        return savedCurrencyId;
      }

      final apiService = ApiService();
      final organizationId = await apiService.getSelectedOrganization();
      final settingsList = await apiService.getMiniAppSettings(organizationId);
      if (settingsList.isEmpty) return savedCurrencyId ?? 1;

      final loadedCurrencyId = settingsList.first.currencyId;
      await prefs.setInt('currency_id', loadedCurrencyId);
      _sharedCurrencyId = loadedCurrencyId;
      return loadedCurrencyId;
    } catch (_) {
      _sharedCurrencyRequest = null;
      rethrow;
    }
  }

  String get _dealAuthorName {
    final fromOrder = (widget.order.authorName ?? '').trim();
    if (fromOrder.isNotEmpty) return fromOrder;
    return (_resolvedAuthorName ?? '').trim();
  }

  String _formatDate(DateTime? date) {
    if (date == null) return AppLocalizations.of(context)!.translate('no_date');
    final local = date.isUtc ? date.toLocal() : date;
    return DateFormat('dd.MM.yyyy').format(local);
  }

  String _formatSum(double? sum) {
    if (sum == null) sum = 0;

    if (widget.residentialDeal || _hideTojsokhtmontjOrderPaymentBadges) {
      return NumberFormat('#,##0.00', 'ru_RU').format(sum);
    }

    String symbol = '₽';

    switch (currencyId) {
      case 1:
        symbol = '\$';
        break;
      case 2:
        symbol = '€';
        break;
      case 3:
        symbol = 'UZS';
        break;
      case 4:
        symbol = 'TJS';
        break;
      default:
        symbol = '\$';
    }

    return '${NumberFormat('#,##0.00', 'ru_RU').format(sum)} $symbol';
  }

  bool _isContentLong() {
    final orderNumber = 'Заказ №${widget.order.orderNumber}';
    final clientName = widget.order.lead.name;
    final phone = widget.order.phone;
    final managerName = widget.order.manager?.name ?? 'Система';

    return orderNumber.length > 15 ||
        clientName.length > 20 ||
        phone.length > 15 ||
        managerName.length > 15;
  }

  Future<void> _openResidentialDeal() async {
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
      final api = ApiService();
      final order = await api.getOrderDetails(widget.order.id);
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
          final payload = await api.getGoodById(goodId);
          final parsed = Apartment.fromGood(payload, complexId: controller.complex.id);
          if (parsed.id > 0) apartment = parsed;
        }
      }
      closeLoader();
      if (!mounted) return;
      final result = await OrderCreateSheet.show(
        context: context,
        apartment: apartment,
        parking: apartment == null ? parking : null,
        existingOrder: order,
      );
      if (result is Map && result['success'] == true && mounted) {
        final oldStatusId = widget.order.orderStatus.id;
        final newStatusId = result['statusId'] as int? ?? oldStatusId;
        widget.onStatusUpdated(oldStatusId, newStatusId);
      }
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

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cardBg = colors.surfacePrimary;
    final primaryText = context.adaptiveForegroundOn(cardBg);
    final secondaryText = context.adaptiveHintOn(cardBg);

    return GestureDetector(
      onTap: () async {
        if (widget.residentialDeal) {
          // Как у заказа: без order.update сделку только смотрим.
          if (!widget.canManageDeals) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ChessDealDetailsScreen(
                  orderId: widget.order.id,
                  order: widget.order,
                  organizationId: widget.organizationId,
                  canEdit: false,
                ),
              ),
            );
            return;
          }
          await _openResidentialDeal();
          return;
        }
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OrderDetailsScreen(
              orderId: widget.order.id,
              categoryName: '',
              order: widget.order,
              organizationId: widget.organizationId,
            ),
          ),
        );

        if (result != null &&
            result is Map &&
            result['success'] == true &&
            mounted) {
          final oldStatusId =
              result['statusId'] as int? ?? widget.order.orderStatus.id;
          final newStatusId = result['newStatusId'] as int? ?? oldStatusId;

          widget.onStatusUpdated(oldStatusId, newStatusId);
        }
      },
      child: widget.residentialDeal
          ? _buildDealCard(context, colors, cardBg, primaryText, secondaryText)
          : _buildClassicOrderCard(context, colors, cardBg, primaryText, secondaryText),
    );
  }

  Widget _buildDealCard(
    BuildContext context,
    AppThemeColors colors,
    Color cardBg,
    Color primaryText,
    Color secondaryText,
  ) {
    return Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.borderSubtle.withValues(alpha: 0.45),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    AppLocalizations.of(context)!.translate('chess_grid_res_deal_no').replaceAll('{number}', widget.order.orderNumber),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          AppLocalizations.of(context)!.translate('deal_details_created_at').replaceAll('{date}', _formatDate(widget.order.createdAt)),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: secondaryText,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: () {
                      if (!widget.canManageDeals) return;
                      OrderDropdownBottomSheet(
                        context,
                        dropdownValue,
                        (String newValue, int newStatusId) {
                          if (!mounted) return;
                          setState(() {
                            dropdownValue = newValue;
                            statusId = newStatusId;
                          });
                          widget.onStatusUpdated(
                            widget.order.orderStatus.id,
                            newStatusId,
                          );
                        },
                        widget.order,
                        onTabChange: widget.onTabChange,
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: colors.borderSubtle.withValues(alpha: 0.6),
                          width: 0.8,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        color: colors.fieldBg.withValues(alpha: 0.55),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              dropdownValue,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w500,
                                color: primaryText,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: colors.iconSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Text(
                    _formatSum(widget.order.sum),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  color: secondaryText,
                  size: 16,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    widget.order.lead.name,
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.phone_outlined,
                  color: secondaryText,
                  size: 14,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    widget.order.phone.isNotEmpty
                        ? widget.order.phone
                        : AppLocalizations.of(context)!.translate('no_phone'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: secondaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: colors.borderSubtle.withValues(alpha: 0.4),
                          width: 0.6,
                        ),
                      ),
                      child: Text(
                        widget.order.manager?.name ?? AppLocalizations.of(context)!.translate('system_text'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_dealAuthorName.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    AppLocalizations.of(context)!.translate('author'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: secondaryText,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _dealAuthorName,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
    );
  }

  Widget _buildClassicOrderCard(
    BuildContext context,
    AppThemeColors colors,
    Color cardBg,
    Color primaryText,
    Color secondaryText,
  ) {
    final hasLongContent = _isContentLong();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  AppLocalizations.of(context)!.translate('deal_details_order_no').replaceAll('{number}', widget.order.orderNumber),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        AppLocalizations.of(context)!.translate('deal_details_created_at').replaceAll('{date}', _formatDate(widget.order.createdAt)),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!_hideTojsokhtmontjOrderPaymentBadges) ...[
                      const SizedBox(width: 4),
                      SizedBox(
                        width: 32,
                        height: 18,
                        child: getPaymentStatusStyle(
                                widget.order.paymentStatus, context)
                            .content,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: hasLongContent ? 18 : 14),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: () {
                    OrderDropdownBottomSheet(
                      context,
                      dropdownValue,
                      (String newValue, int newStatusId) {
                        if (!mounted) return;
                        setState(() {
                          dropdownValue = newValue;
                          statusId = newStatusId;
                        });
                        widget.onStatusUpdated(
                          widget.order.orderStatus.id,
                          newStatusId,
                        );
                      },
                      widget.order,
                      onTabChange: widget.onTabChange,
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: colors.borderSubtle,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      color: colors.fieldBg.withValues(alpha: 0.55),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            dropdownValue,
                            style: TextStyle(
                              fontSize: 15,
                              fontFamily: 'Gilroy',
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: colors.iconSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Text(
                  _formatSum(widget.order.sum),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          SizedBox(height: hasLongContent ? 20 : 16),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.42,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                widget.order.manager?.name ?? AppLocalizations.of(context)!.translate('system_text'),
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: secondaryText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          SizedBox(height: hasLongContent ? 20 : 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Icon(
                      Icons.person,
                      color: secondaryText,
                      size: 22,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.order.lead.name,
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: primaryText,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  widget.order.phone.isNotEmpty
                      ? widget.order.phone
                      : AppLocalizations.of(context)!.translate('no_phone'),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
