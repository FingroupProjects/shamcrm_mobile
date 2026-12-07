import 'package:crm_task_manager/core/theme/background/app_background_overlay.dart';
import 'package:crm_task_manager/core/theme/background/app_background_preset.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_bar_shell.dart';
import 'package:crm_task_manager/page_2/warehouse/order_payments/order_payments_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/apartment_detail_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/apartment_form_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/building_form_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_delete_dialog.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/complex_add_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_grid_admin_view.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/apartment_preview_tooltip.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_grid_catalog_view.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_matrix_canvas.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_deal_filter_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_grid_filter_dialog.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart' as deal;
import 'package:crm_task_manager/page_2/order/order_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_grid_parking_view.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_payments_view.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_grid_settings_view.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/parking_detail_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid_v2/model3d/chess_grid_3d_view.dart';
import 'package:crm_task_manager/utils/safe_converters.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';

enum ChessViewMode {
  sections,
  model3D,
  matrix,
  list,
  orders,
  payments,
  orderPayments,
  parking,
  admin,
  settings,
}

class ComplexChessScreen extends StatefulWidget {
  final ResidentialComplex complex;
  final ChessViewMode initialView;

  /// Флаг включения/скрытия 3D режима в Шахматка 1 (можно скрыть в любой момент, выставив false)
  static const bool is3DEnabled = true;

  const ComplexChessScreen({
    super.key,
    required this.complex,
    this.initialView = ChessViewMode.sections,
  });

  @override
  State<ComplexChessScreen> createState() => _ComplexChessScreenState();
}

class _ComplexChessScreenState extends State<ComplexChessScreen> {
  late final ChessGridController _controller;
  late final TransformationController _transformationController;
  final GlobalKey _complexTitleKey = GlobalKey();
  final TextEditingController _dealSearchController = TextEditingController();
  final FocusNode _dealSearchFocus = FocusNode();
  final ChessDealFilterHandle _dealFilterHandle = ChessDealFilterHandle();
  bool _dealSearchOpen = false;
  bool _dealFiltersActive = false;
  late ChessViewMode _currentView;
  bool _toldNoApartmentAccess = false;
  ApartmentStatus? _quickStatusFilter;
  final ChessZoomLevel _zoomLevel = ChessZoomLevel.standard100;

  @override
  void initState() {
    super.initState();
    _currentView = widget.initialView;
    _transformationController = TransformationController();
    _controller = ChessGridController.instance;
    _controller.addListener(_onControllerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.loadAccess();
        _controller.loadComplexDetails(widget.complex.id);
      }
    });
  }

  bool _isApartmentSurface(ChessViewMode mode) {
    return mode == ChessViewMode.model3D ||
        mode == ChessViewMode.matrix ||
        mode == ChessViewMode.list ||
        mode == ChessViewMode.parking;
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    final blocked = _controller.accessReady &&
        !_controller.access.canViewChess &&
        _isApartmentSurface(_currentView);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        if (blocked) _currentView = ChessViewMode.sections;
      });
      if (blocked && !_toldNoApartmentAccess) {
        _toldNoApartmentAccess = true;
        showCustomSnackBar(
          context: context,
          message: context.tr('chess_grid_no_view_access', fallback: 'Нет доступа к просмотру квартир и шахматки'),
          isSuccess: false,
        );
      }
    });
  }

  @override
  void dispose() {
    _dealSearchController.dispose();
    _dealSearchFocus.dispose();
    _transformationController.dispose();
    _controller.removeListener(_onControllerUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final complex = _controller.complex;
    final building = _controller.currentBuilding;

    final selectedEntrance = _controller.filter.entrance;
    final complexApts = _controller.getApartmentsForComplex(complex.id);
    // Выбранные в фильтре корпуса (по умолчанию — все).
    final shownBuildings = _controller.visibleBuildings;
    final shownKeys = shownBuildings.map((b) => b.key).toSet();
    final shownIds = shownBuildings.map((b) => b.id).whereType<int>().toSet();
    final visibleApts = complexApts.where((apt) {
      if (shownBuildings.isNotEmpty) {
        final sameBuilding = shownKeys.contains(apt.buildingKey) ||
            (apt.buildingId != null && shownIds.contains(apt.buildingId));
        if (!sameBuilding) return false;
      }
      if (selectedEntrance != 0 && apt.entrance != selectedEntrance) return false;
      // Тот же фильтр, что у сетки, иначе цифры в чипах не совпадают
      // с тем, что видно на экране.
      if (!_controller.filter.matches(apt)) return false;
      return true;
    }).toList();
    final visibleParking = _controller.parkingSpots.where((spot) {
      if (!_controller.filter.matchesParking(spot)) return false;
      if (building == null) {
        final buildingIds = complex.buildings.map((item) => item.id).whereType<int>().toSet();
        final keys = complex.buildings.map((item) => item.key).toSet();
        return buildingIds.contains(spot.buildingId) ||
            keys.contains(spot.buildingKey) ||
            spot.complexId == complex.id;
      }
      return shownIds.contains(spot.buildingId) || shownKeys.contains(spot.buildingKey);
    }).toList();

    int countByStatus(ApartmentStatus status) {
      return visibleApts.where((apt) => apt.status == status).length +
          visibleParking.where((spot) => spot.status == status).length;
    }

    final totalCount = visibleApts.length + visibleParking.length;
    final freeCount = countByStatus(ApartmentStatus.available);
    final bookedCount = countByStatus(ApartmentStatus.booked);
    final soldCount = countByStatus(ApartmentStatus.sold);
    final reservedCount = countByStatus(ApartmentStatus.reserved);

    final hasActiveFilter = !_controller.filter.isDefault || _quickStatusFilter != null;

    return PopScope(
      canPop: _currentView == ChessViewMode.sections,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) {
          setState(() => _currentView = ChessViewMode.sections);
        }
      },
      child: Scaffold(
      backgroundColor: colors.backgroundPrimary,
      // Обои уходят под прозрачный AppBar, как на списке ЖК
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(context, complex, building, hasActiveFilter),
      floatingActionButton: (_currentView == ChessViewMode.matrix ||
                  _currentView == ChessViewMode.list) &&
              (_controller.access.canCreateApartment ||
                  _controller.access.canCreateBuilding)
          ? FloatingActionButton.extended(
              onPressed: () => _showQuickCreateMenu(context),
              backgroundColor: colors.buttonPrimaryBg,
              foregroundColor: colors.buttonPrimaryFg,
              elevation: 4,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(
                context.tr('chess_grid_action_add', fallback: 'Добавить'),
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            )
          : null,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Container(color: colors.backgroundPrimary),
          ),
          const Positioned.fill(
            child: AppBackgroundOverlay(
              preset: AppBackgroundPreset.aurora,
              forceRender: true,
            ),
          ),
          // Верх уже занят SizedBox под AppBar — вложенным экранам
          // (Сделки, Платежи и т.д.) отступ сверху не нужен.
          MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Тело начинается под AppBar (он теперь поверх обоев)
                SizedBox(
                  height: MediaQuery.of(context).padding.top + _appBarHeight + 4,
                ),

                if (_isApartmentSurface(_currentView) && !_controller.accessReady)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (_currentView == ChessViewMode.sections ||
                    (_isApartmentSurface(_currentView) && !_controller.access.canViewChess))
                  Expanded(child: _buildSectionGrid(context))
                else ...[
                  if (_currentView == ChessViewMode.matrix || _currentView == ChessViewMode.list)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildStatusFilterChip(
                              status: null,
                              label: context.tr('chess_grid_filter_all', fallback: 'Все'),
                              count: totalCount,
                              color: colors.buttonPrimaryBg,
                            ),
                            const SizedBox(width: 6),
                            _buildStatusFilterChip(
                              status: ApartmentStatus.available,
                              label: context.tr('chess_grid_filter_available', fallback: 'Свободно'),
                              count: freeCount,
                              color: ApartmentStatus.available.color,
                            ),
                            const SizedBox(width: 6),
                            _buildStatusFilterChip(
                              status: ApartmentStatus.booked,
                              label: context.tr('chess_grid_filter_booked', fallback: 'Бронь'),
                              count: bookedCount,
                              color: ApartmentStatus.booked.color,
                            ),
                            const SizedBox(width: 6),
                            _buildStatusFilterChip(
                              status: ApartmentStatus.sold,
                              label: context.tr('chess_grid_filter_sold', fallback: 'Продано'),
                              count: soldCount,
                              color: ApartmentStatus.sold.color,
                            ),
                            if (reservedCount > 0) ...[
                              const SizedBox(width: 6),
                              _buildStatusFilterChip(
                                status: ApartmentStatus.reserved,
                                label: context.tr('chess_grid_filter_reserved', fallback: 'Резерв'),
                                count: reservedCount,
                                color: ApartmentStatus.reserved.color,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    child: (_controller.isLoadingComplex || _controller.isLoadingApartments)
                        ? const Center(child: CircularProgressIndicator())
                        : _buildCurrentViewBody(context, building),
                  ),
                ],
              ],
            ),
          ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildSectionGrid(BuildContext context) {
    final colors = context.appColors;
    final canViewChess = _controller.accessReady && _controller.access.canViewChess;
    final tiles = <({ChessViewMode mode, String label, IconData icon})>[
      if (canViewChess && ComplexChessScreen.is3DEnabled)
        (mode: ChessViewMode.model3D, label: '3D', icon: Icons.view_in_ar_rounded),
      if (canViewChess)
        (
          mode: ChessViewMode.matrix,
          label: context.tr('chess_grid_tab_chess', fallback: 'Шахматка'),
          icon: Icons.grid_view_rounded,
        ),
      // «Сделки» — права как у раздела «Заказы» (любой order.*).
      if (_controller.access.canAccessOrders)
        (
          mode: ChessViewMode.orders,
          label: context.tr('chess_grid_tab_orders', fallback: 'Сделки'),
          icon: Icons.receipt_long_rounded,
        ),
      // Раздел «Платежи» — только с правом installment.read.
      if (_controller.access.canReadInstallments)
        (
          mode: ChessViewMode.orderPayments,
          label: context.tr('chess_grid_tab_payments', fallback: 'Платежи'),
          icon: Icons.payments_outlined,
        ),
      if (_controller.access.canOpenAdmin)
        (
          mode: ChessViewMode.admin,
          label: context.tr('chess_grid_tab_management', fallback: 'Управление'),
          icon: Icons.domain_add_rounded,
        ),
      // Колонка «Настройки» скрыта даже при доступе canManageBookingSettings.
      // if (_controller.access.canManageBookingSettings)
      //   (
      //     mode: ChessViewMode.settings,
      //     label: context.tr('chess_grid_tab_settings', fallback: 'Настройки'),
      //     icon: Icons.tune_rounded,
      //   ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 600
            ? 2
            : constraints.maxWidth < 900
                ? 3
                : 4;
        const spacing = 10.0;
        final itemWidth = (constraints.maxWidth - 32 - spacing * (columns - 1)) / columns;
        final itemHeight = itemWidth / (constraints.maxWidth < 400 ? 1.0 : 1.1);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (final tile in tiles)
                SizedBox(
                  width: itemWidth,
                  height: itemHeight,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        if (tile.mode == ChessViewMode.orderPayments) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OrderPaymentsScreen(
                                permissions: _paymentPermissions(),
                                onOpenReport: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const ChessPaymentsPage()),
                                  );
                                },
                              ),
                            ),
                          );
                          return;
                        }
                        setState(() => _currentView = tile.mode);
                      },
                      child: Ink(
                        decoration: BoxDecoration(
                          color: colors.surfacePrimary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.borderSubtle),
                          boxShadow: [
                            BoxShadow(
                              color: colors.shadow.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: colors.buttonPrimaryBg.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(tile.icon, size: 24, color: colors.buttonPrimaryBg),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                tile.label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCurrentViewBody(BuildContext context, Building? building) {
    final colors = context.appColors;

    switch (_currentView) {
      case ChessViewMode.sections:
        return const SizedBox.shrink();
      case ChessViewMode.model3D:
        final currentComplex = _controller.complex.buildings.isNotEmpty
            ? _controller.complex
            : widget.complex;
        // Нет корпусов или загрузка упала — то же состояние, что и в 2D,
        // вместо пустой 3D-сцены.
        if (currentComplex.buildings.isEmpty) {
          return _buildNoBuildingsOrError(context, colors);
        }
        return _withLoadWarning(context, ChessGrid3DView(
          complex: currentComplex,
          apartments: _controller.getApartmentsForComplex(_controller.complex.id),
          parkingSpots: _controller.parkingSpots.where((spot) {
            final buildingIds = currentComplex.buildings.map((item) => item.id).whereType<int>().toSet();
            final keys = currentComplex.buildings.map((item) => item.key).toSet();
            return buildingIds.contains(spot.buildingId) || keys.contains(spot.buildingKey);
          }).toList(),
          onSwitchTo2D: () {
            setState(() {
              _currentView = ChessViewMode.matrix;
            });
          },
          onToggleReserve: _controller.access.canBookApartment
              ? _toggleReserve
              : null,
          onCreateOrder: _controller.access.canBookApartment
              ? _createOrderForApartment
              : null,
          onOpenApartmentDetail: _openApartmentDetail,
          onParkingTap: _openParkingDetail,
        ));

      case ChessViewMode.matrix:
        final shown = _controller.visibleBuildings;
        if (building == null || shown.isEmpty) return _buildNoBuildingsOrError(context, colors);
        return _withLoadWarning(context, _buildMatrix(context, shown));

      case ChessViewMode.list:
        return building == null
            ? _buildNoBuildingsOrError(context, colors)
            : ChessGridCatalogView(
                controller: _controller,
                onSelectApartment: _openApartmentDetail,
                onOpenDeal: _openApartmentDeal,
              );

      case ChessViewMode.orders:
        return OrderScreen(
          title: context.tr('chess_grid_tab_orders', fallback: 'Сделка'),
          hideAppBar: true,
          residentialDeal: true,
          // Права как у «Заказов»: создание — order.create (проверяет сам
          // экран), открытие сделки на редактирование — order.update.
          canManageDeals: _controller.access.canUpdateOrder,
          externalSearchController: _dealSearchController,
          dealFilterHandle: _dealFilterHandle,
          onDealFilterActive: (active) {
            if (!mounted || _dealFiltersActive == active) return;
            setState(() => _dealFiltersActive = active);
          },
        );

      case ChessViewMode.payments:
        return const ChessPaymentsView();

      case ChessViewMode.orderPayments:
        if (!_controller.access.canReadInstallments) return const SizedBox.shrink();
        return OrderPaymentsScreen(
          permissions: _paymentPermissions(),
          onOpenReport: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChessPaymentsPage()),
            );
          },
        );

      case ChessViewMode.parking:
        return ChessGridParkingView(
          controller: _controller,
          onAddParking: _controller.access.canCreateApartment
              ? () => ApartmentFormSheet.show(
                    context: context,
                    isParkingMode: true,
                  )
              : null,
        );

      case ChessViewMode.admin:
        return ChessGridAdminView(controller: _controller);

      case ChessViewMode.settings:
        return ChessGridSettingsView(controller: _controller);
    }
  }

  /// Нет корпусов: если это ошибка загрузки — показываем ошибку и
  /// «Повторить», а не «пустой ЖК» с кнопкой «Добавить корпус»
  /// (иначе при плохом интернете создают дубли корпусов).
  Widget _buildNoBuildingsOrError(BuildContext context, dynamic colors) {
    final error = _controller.complexLoadError;
    if (error == null) return _buildEmptyBuildingsState(context, colors);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: colors.iconSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              chessErrorText(context, error),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _retryLoadComplex,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('retry', fallback: 'Повторить попытку')),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.buttonPrimaryBg,
                foregroundColor: colors.buttonPrimaryFg,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Данные есть, но часть не обновилась — тонкая плашка с повтором.
  Widget _withLoadWarning(BuildContext context, Widget child) {
    final error = _controller.complexLoadError;
    if (error == null) return child;
    final colors = context.appColors;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          decoration: BoxDecoration(
            color: colors.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, size: 16, color: colors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  chessErrorText(context, error),
                  style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, color: colors.textPrimary),
                ),
              ),
              TextButton(
                onPressed: _retryLoadComplex,
                child: Text(context.tr('retry', fallback: 'Повторить попытку')),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  void _retryLoadComplex() {
    _controller.loadComplexDetails(_controller.complex.id);
  }

  Widget _buildEmptyBuildingsState(BuildContext context, dynamic colors) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.domain_disabled_rounded,
            size: 52,
            color: colors.iconSecondary.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('chess_grid_no_buildings', fallback: 'В этом ЖК пока нет корпусов'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: colors.textSecondary,
            ),
          ),
          if (_controller.access.canCreateBuilding) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => BuildingFormSheet.show(context: context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                context.tr('chess_grid_action_add_building', fallback: 'Добавить корпус'),
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.buttonPrimaryBg,
                foregroundColor: colors.buttonPrimaryFg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusFilterChip({
    required ApartmentStatus? status,
    required String label,
    required int count,
    required Color color,
  }) {
    final colors = context.appColors;
    final isSelected = _quickStatusFilter == status;

    return GestureDetector(
      onTap: () {
        setState(() {
          if (_quickStatusFilter == status) {
            _quickStatusFilter = null;
          } else {
            _quickStatusFilter = status;
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          // Непрозрачная подложка: на обоях полупрозрачный цвет терялся
          color: isSelected
              ? Color.alphaBlend(
                  color.withValues(alpha: 0.16),
                  colors.surfacePrimary,
                )
              : colors.surfacePrimary.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? color
                : colors.borderSubtle.withValues(alpha: 0.5),
            width: isSelected ? 1.4 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.18),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12,
                color: isSelected ? colors.textPrimary : colors.textSecondary,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: TextStyle(
                fontFamily: 'Golos',
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 11.5,
                color: isSelected
                    ? color
                    : colors.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Все выбранные корпуса один под другим: корпус 1 сверху, ниже — следующий.
  Widget _buildMatrix(BuildContext context, List<Building> buildings) {
    final colors = context.appColors;
    final sections = [
      for (final b in buildings) ChessMatrixSection(b.name, _buildMatrixScene(context, b)),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.borderSubtle.withValues(alpha: 0.5),
        ),
        boxShadow: context.appShadows.card,
      ),
      // Отдельный слой: перерисовка шахматки не трогает фон и app bar.
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned.fill(
                child: ChessMatrixCanvas(
                  sections: sections,
                  transformationController: _transformationController,
                  colors: colors,
                  onApartmentTap: _openApartmentDetail,
                  onApartmentLongPress: (apt) {
                    ApartmentPreviewTooltip.show(
                      context: context,
                      apartment: apt,
                      onOpenCard: () => _openApartmentDetail(apt),
                    );
                  },
                  onParkingTap: _openParkingDetail,
                ),
              ),
              // Слушает только трансформацию — пересобирается лишь эта кнопка,
              // а не весь экран, как раньше через setState.
              Positioned(
                bottom: 12,
                right: 12,
                child: ValueListenableBuilder<Matrix4>(
                  valueListenable: _transformationController,
                  builder: (context, matrix, _) {
                    final scale = matrix.getMaxScaleOnAxis();
                    if ((scale - 1.0).abs() <= 0.05) return const SizedBox.shrink();
                    return GestureDetector(
                      onTap: () => _transformationController.value = Matrix4.identity(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: colors.borderSubtle.withValues(alpha: 0.6),
                          ),
                          boxShadow: context.appShadows.card,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.restart_alt_rounded,
                              size: 14,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(scale * 100).round()}%',
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Собирает данные шахматки за O(N): квартиры раскладываются в индекс
  /// (подъезд, этаж, позиция) → квартира, вместо поиска перебором для
  /// каждой ячейки (было O(N²) на каждый build).
  ChessMatrixScene _buildMatrixScene(BuildContext context, Building building) {
    final complexApts = _controller.getApartmentsForComplex(_controller.complex.id);
    bool inBuilding(Apartment a) =>
        a.buildingKey == building.key || (building.id != null && a.buildingId == building.id);

    final selectedEntrance = _controller.filter.entrance;
    final dialogFilterActive = !_controller.filter.isDefault;

    final visible = <(int, int, int), Apartment>{};
    for (final a in complexApts) {
      if (!inBuilding(a)) continue;
      if (selectedEntrance != 0 && a.entrance != selectedEntrance) continue;
      if (_quickStatusFilter != null && a.status != _quickStatusFilter) continue;
      if (dialogFilterActive && !_controller.filter.matches(a)) continue;
      visible.putIfAbsent((a.entrance, a.floor, a.position), () => a);
    }

    // Отфильтрованные квартиры показываем «призраками».
    final complexId = _controller.complex.id;
    final all = <(int, int, int), Apartment>{};
    for (final a in _controller.apartments) {
      if (!(a.complexId == complexId || complexId == 0)) continue;
      if (!inBuilding(a)) continue;
      all.putIfAbsent((a.entrance, a.floor, a.position), () => a);
    }

    final effectiveEntranceCount = building.getEffectiveEntranceCount(complexApts);
    final effectiveFloorCount = building.getEffectiveFloorCount(complexApts);
    // Подземные этажи (-1, -2…) рисуем ниже первого.
    final minFloor = building.getEffectiveMinFloor(complexApts);
    final effectiveApartsPerFloor = building.getApartsPerFloorForEntrance(complexApts);

    final entrances = selectedEntrance == 0
        ? List.generate(effectiveEntranceCount, (i) => i + 1)
        : [selectedEntrance];

    final parkingSpots = _parkingForMatrix(building);
    final rawSlots = entrances.length * effectiveApartsPerFloor;
    final columns = rawSlots < 1 ? 1 : rawSlots;
    final parkingRowCount = parkingSpots.isEmpty
        ? 0
        : (parkingSpots.length + columns - 1) ~/ columns;

    final floorBadge = context.tr('chess_grid_floor_badge', fallback: 'эт');
    final units = ChessUnits(
      million: context.tr('chess_grid_unit_million', fallback: 'млн'),
      thousand: context.tr('chess_grid_unit_thousand', fallback: 'тыс'),
      roomsShort: context.tr('chess_grid_unit_rooms_short', fallback: 'к'),
      sqm: context.tr('chess_grid_unit_sqm', fallback: 'м²'),
    );
    final entranceLabel = context.tr('chess_grid_entrance_label', fallback: 'Подъезд');

    final rowLabels = <ChessMatrixRowLabel>[];
    final slots = <ChessMatrixSlot>[];

    for (int floor = effectiveFloorCount; floor >= minFloor; floor--) {
      if (floor == 0) continue; // нулевого этажа нет: после 1 сразу -1
      rowLabels.add(ChessMatrixRowLabel('$floor', floorBadge));
      for (final e in entrances) {
        for (int p = 0; p < effectiveApartsPerFloor; p++) {
          final key = (e, floor, p);
          final apt = visible[key];
          if (apt != null) {
            slots.add(ChessMatrixSlot.apartment(apt, _zoomLevel, units));
            continue;
          }
          final ghost = all[key];
          slots.add(ghost != null ? ChessMatrixSlot.ghost(ghost) : ChessMatrixSlot.empty);
        }
      }
    }

    for (int row = 0; row < parkingRowCount; row++) {
      rowLabels.add(ChessMatrixRowLabel(
        'P',
        parkingRowCount == 1 ? context.tr('chess_grid_parking_row_short', fallback: 'парк') : '-${row + 1}',
        isParking: true,
      ));
      for (int slot = 0; slot < columns; slot++) {
        final i = row * columns + slot;
        slots.add(i < parkingSpots.length
            ? ChessMatrixSlot.parking(parkingSpots[i], units)
            : ChessMatrixSlot.empty);
      }
    }

    return ChessMatrixScene(
      zoom: _zoomLevel,
      entranceLabels: [for (final e in entrances) '$entranceLabel $e'],
      slotsPerEntrance: effectiveApartsPerFloor,
      columns: columns,
      rowLabels: rowLabels,
      slots: slots,
    );
  }

  void _openParkingDetail(ParkingSpot spot) {
    ParkingDetailSheet.show(
      context: context,
      spot: spot,
      onCreateOrder: () {
        if (!_controller.access.canBookApartment) return;
        OrderCreateSheet.show(context: context, parking: spot).then((_) {
          if (mounted) setState(() {});
        });
      },
      canBook: _controller.access.canBookApartment,
    );
  }

  List<ParkingSpot> _parkingForMatrix(Building building) {
    return _controller.parkingSpots.where((spot) {
      final sameBuilding = (building.id != null && spot.buildingId == building.id) ||
          spot.buildingKey == building.key;
      if (!sameBuilding) return false;
      if (_quickStatusFilter != null && spot.status != _quickStatusFilter) return false;
      if (!_controller.filter.matchesParking(spot)) return false;
      return true;
    }).toList();
  }

  Future<void> _openApartmentDetail(Apartment apt) async {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    Apartment fresh;
    try {
      fresh = await _controller.loadApartmentById(apt);
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        showCustomSnackBar(
          context: context,
          message: chessErrorText(context, e),
          isSuccess: false,
        );
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    ApartmentDetailSheet.show(
      context: context,
      apartment: fresh,
      canBook: _controller.access.canBookApartment,
      onCreateOrder: () => _createOrderForApartment(fresh),
      onToggleReserve: () {
        if (!_controller.access.canBookApartment) return;
        _toggleReserve(fresh);
      },
    );
  }

  /// Сделка по квартире: новая для свободной, существующая для брони/резерва.
  /// Общая точка для 2D-карточки и 3D.
  Future<void> _createOrderForApartment(Apartment apt) async {
    if (!_controller.access.canBookApartment || !mounted) return;
    if (apt.status == ApartmentStatus.available) {
      await OrderCreateSheet.show(context: context, apartment: apt);
      if (mounted) setState(() {});
      return;
    }
    if (apt.status == ApartmentStatus.booked || apt.status == ApartmentStatus.reserved) {
      await _openApartmentDeal(apt);
    }
  }

  /// Права на платежи рассрочки (payment.*) для экрана платежей.
  OrderPaymentPermissions _paymentPermissions() {
    final access = _controller.access;
    return OrderPaymentPermissions(
      create: access.canCreatePayment,
      update: access.canUpdatePayment,
      delete: access.canDeletePayment,
      approve: access.canConfirmPayment,
    );
  }

  /// Резерв сохраняется на сервере; сообщение об успехе — только после ответа.
  Future<void> _toggleReserve(Apartment apt) async {
    try {
      final status = await _controller.toggleApartmentReserve(apt);
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: status == ApartmentStatus.reserved
            ? context.tr('chess_grid_reserved_success', fallback: 'Квартира поставлена в резерв')
            : context.tr('chess_grid_unreserved_success', fallback: 'Квартира снята с резерва'),
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: chessErrorText(context, e),
        isSuccess: false,
      );
    }
  }

  Future<void> _openApartmentDeal(Apartment apartment) async {
    if (!mounted) return;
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
      final order = await _findApartmentOrder(api, apartment);
      closeLoader();
      if (!mounted) return;
      if (order == null) {
        // Сделки по квартире нет (сервер вернул пустой список) — это нормально:
        // базу квартир часто заводят целиком со статусами, а сделки добавляют
        // потом по одной. Открываем пустую форму сделки на эту квартиру.
        final navResult = await OrderCreateSheet.show(
          context: context,
          apartment: apartment,
        );
        if (mounted && navResult is Map && navResult['success'] == true) {
          _controller.loadComplexDetails(_controller.complex.id, showLoading: false);
        }
        return;
      }
      if (!mounted) return;
      final navResult = await OrderCreateSheet.show(
        context: context,
        apartment: apartment,
        existingOrder: order,
      );
      if (navResult is Map && navResult['success'] == true) {
        if (mounted) {
          _controller.loadComplexDetails(_controller.complex.id, showLoading: false);
        }
      }
    } catch (e) {
      closeLoader();
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: chessErrorText(context, e),
        isSuccess: false,
      );
    }
  }

  Future<deal.Order?> _findApartmentOrder(ApiService api, Apartment apartment) async {
    if (apartment.order != null) return apartment.order;
    final cachedOrder = _controller.getOrderByGoodId(apartment.id);
    if (cachedOrder != null) return cachedOrder;

    try {
      final directOrder = await api.getOrderByGoodId(apartment.id);
      if (directOrder != null) return directOrder;
    } catch (e) {
      debugPrint('ApiService: error getting order by good id #${apartment.id}: $e');
    }

    var orderId = apartment.orderId;
    if (orderId == null || orderId <= 0) {
      final localOrder = _controller.orders.firstWhereOrNull(
        (o) => o.apartmentId == apartment.id,
      );
      if (localOrder != null) {
        orderId = int.tryParse(localOrder.id);
      }
    }
    if (orderId == null || orderId <= 0) {
      try {
        final good = await api.getGoodById(apartment.id);
        orderId = _orderIdFromGood(good);
      } catch (e) {
        debugPrint('ApiService: error getting good by id #${apartment.id}: $e');
      }
    }
    if (orderId == null || orderId <= 0) {
      try {
        final orderResp = await api.getOrders(query: apartment.number, perPage: 15);
        for (final o in orderResp.data) {
          // Только точное совпадение по id квартиры. Сравнение по номеру
          // («5» входит в «15», «25», другие корпуса) открывало чужую сделку,
          // а сохранение перезаписывало её данными этой квартиры.
          final hasGood = o.goods.any(
            (g) => g.goodId == apartment.id || g.good.id == apartment.id,
          );
          if (hasGood) {
            orderId = o.id;
            break;
          }
        }
      } catch (e) {
        debugPrint('ApiService: error searching order fallback: $e');
      }
    }
    if (orderId == null || orderId <= 0) return null;
    return api.getOrderDetails(orderId);
  }

  int? _orderIdFromGood(Map<String, dynamic> good) {
    final nested = good['good'] is Map ? Map<String, dynamic>.from(good['good'] as Map) : good;
    final direct = SafeConverters.toIntOrNull(
      nested['deal_id'] ??
      good['deal_id'] ??
      nested['order_id'] ??
      good['order_id'] ??
      nested['dealId'] ??
      good['dealId'] ??
      nested['orderId'] ??
      good['orderId'] ??
      nested['active_deal_id'] ??
      good['active_deal_id'] ??
      nested['active_order_id'] ??
      good['active_order_id'] ??
      nested['last_deal_id'] ??
      good['last_deal_id'] ??
      nested['last_order_id'] ??
      good['last_order_id'],
    );
    if (direct != null && direct > 0) return direct;

    for (final key in ['deal', 'order', 'active_deal', 'active_order', 'latest_deal', 'latest_order']) {
      final value = nested[key] ?? good[key];
      if (value is Map) {
        final id = SafeConverters.toIntOrNull(
          value['id'] ?? value['deal_id'] ?? value['order_id'] ?? value['dealId'] ?? value['orderId'],
        );
        if (id != null && id > 0) return id;
      } else if (value is num || (value is String && int.tryParse(value) != null)) {
        final id = SafeConverters.toIntOrNull(value);
        if (id != null && id > 0) return id;
      }
    }

    for (final listKey in ['deals', 'orders', 'good_orders', 'order_goods']) {
      final list = nested[listKey] ?? good[listKey];
      if (list is List && list.isNotEmpty) {
        final first = list.first;
        if (first is Map) {
          final id = SafeConverters.toIntOrNull(
            first['id'] ?? first['deal_id'] ?? first['order_id'] ?? first['dealId'] ?? first['orderId'],
          );
          if (id != null && id > 0) return id;
        } else if (first is num || (first is String && int.tryParse(first) != null)) {
          final id = SafeConverters.toIntOrNull(first);
          if (id != null && id > 0) return id;
        }
      }
    }

    final attrs = nested['attributes'] ?? good['attributes'] ?? nested['attribute_values'] ?? good['attribute_values'];
    if (attrs is List) {
      for (final a in attrs) {
        if (a is Map) {
          final name = (a['attribute'] is Map ? a['attribute']['name'] : a['name'])?.toString().toLowerCase() ?? '';
          if (name.contains('deal') || name.contains('order') || name.contains('сделк') || name.contains('заказ')) {
            final val = SafeConverters.toIntOrNull(a['value'] ?? a['val']);
            if (val != null && val > 0) return val;
          }
        }
      }
    }

    return null;
  }

  String _complexAppBarTitle(String name) {
    final value = name.trim();
    final prefix = context.tr('chess_grid_complex_prefix', fallback: 'ЖК');
    if (value.toLowerCase().startsWith('жк') || value.toLowerCase().startsWith(prefix.toLowerCase())) return value;
    return '$prefix $value';
  }

  void _closeDealSearch() {
    _dealSearchFocus.unfocus();
    _dealSearchController.clear();
    if (_dealSearchOpen) setState(() => _dealSearchOpen = false);
  }

  Widget _buildComplexSwitchCapsule(
    BuildContext context, {
    required ResidentialComplex complex,
    required dynamic colors,
    required Color primaryText,
    required List<Color> appBarGradient,
    required Color subtleBorder,
  }) {
    return AppBarShell.capsule(
      context,
      gradientColors: appBarGradient,
      borderColor: subtleBorder,
      child: InkWell(
        key: _complexTitleKey,
        onTap: () => _showComplexPicker(context),
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _complexAppBarTitle(complex.name),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: primaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: colors.buttonPrimaryBg,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showComplexPicker(BuildContext context) async {
    final complexes = _controller.complexes;
    if (complexes.isEmpty) {
      await _controller.loadDataFromApi();
    }
    if (!mounted || _controller.complexes.isEmpty) return;

    final selectedId = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ComplexPickerSheet(
        complexes: List<ResidentialComplex>.from(_controller.complexes),
        selectedId: _controller.complex.id,
      ),
    );

    if (selectedId != null && selectedId != _controller.complex.id) {
      await _controller.loadComplexDetails(selectedId);
      _transformationController.value = Matrix4.identity();
      if (mounted) setState(() {});
    }
  }

  static const double _appBarHeight = 74;

  AppBar _buildAppBar(
    BuildContext context,
    ResidentialComplex complex,
    Building? building,
    bool hasActiveFilter,
  ) {
    final colors = context.appColors;
    final appBarGradient = [
      colors.surfacePrimary.withValues(alpha: 0.88),
      colors.surfaceElevated.withValues(alpha: 0.72),
    ];
    final primaryText = colors.textPrimary;
    final subtleBorder = colors.borderSubtle.withValues(alpha: 0.36);

    final shownBuildings = _controller.visibleBuildings;
    final multiBuildings = shownBuildings.length > 1;
    final buildingName = multiBuildings
        ? (_controller.showsAllBuildings
            ? context.tr('chess_grid_all_buildings', fallback: 'Все корпуса')
            : shownBuildings.map((b) => b.name).join(', '))
        : (building?.name ?? context.tr('chess_grid_building', fallback: 'Корпус'));
    final entranceNum = _controller.filter.entrance;
    final entranceText = entranceNum == 0
        ? context.tr('chess_grid_all_entrances', fallback: 'Все подъезды')
        : '${context.tr('chess_grid_entrance_label', fallback: 'Подъезд')} $entranceNum';

    final isSettings = _currentView == ChessViewMode.settings;
    final isAdmin = _currentView == ChessViewMode.admin;
    final isPayments = _currentView == ChessViewMode.payments;
    final isOrders = _currentView == ChessViewMode.orders;
    final isSections = _currentView == ChessViewMode.sections;

    Widget centerWidget;
    Widget? trailingWidget;

    if (isSettings) {
      centerWidget = AppBarShell.capsule(
        context,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: Center(
          child: Text(
            context.tr('chess_grid_tab_settings', fallback: 'Настройки'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: primaryText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else if (isAdmin) {
      centerWidget = AppBarShell.capsule(
        context,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: Center(
          child: Text(
            context.tr('chess_grid_tab_management', fallback: 'Управление'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: primaryText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else if (isPayments) {
      centerWidget = AppBarShell.capsule(
        context,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: Center(
          child: Text(
            context.tr('chess_grid_tab_payments', fallback: 'Платежи'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: primaryText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else if (isOrders) {
      if (_dealSearchOpen) {
        centerWidget = AppBarShell.capsule(
          context,
          gradientColors: appBarGradient,
          borderColor: subtleBorder,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: TextField(
            controller: _dealSearchController,
            focusNode: _dealSearchFocus,
            autofocus: true,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: primaryText,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: context.tr('search', fallback: 'Поиск'),
              hintStyle: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
        );
        trailingWidget = AppBarShell.capsule(
          context,
          width: AppBarShell.orbSize,
          padding: EdgeInsets.zero,
          gradientColors: appBarGradient,
          borderColor: subtleBorder,
          child: IconButton(
            onPressed: _closeDealSearch,
            icon: Icon(Icons.close_rounded, size: 20, color: primaryText),
          ),
        );
      } else {
        centerWidget = _buildComplexSwitchCapsule(
          context,
          complex: complex,
          colors: colors,
          primaryText: primaryText,
          appBarGradient: appBarGradient,
          subtleBorder: subtleBorder,
        );
        trailingWidget = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBarShell.capsule(
              context,
              width: AppBarShell.orbSize,
              padding: EdgeInsets.zero,
              gradientColors: appBarGradient,
              borderColor: subtleBorder,
              child: IconButton(
                onPressed: () => _dealFilterHandle.open?.call(),
                icon: Image.asset(
                  'assets/icons/AppBar/filter.png',
                  width: 20,
                  height: 20,
                  color: _dealFiltersActive ? colors.buttonPrimaryBg : primaryText,
                ),
              ),
            ),
            const SizedBox(width: 10),
            AppBarShell.capsule(
              context,
              width: AppBarShell.orbSize,
              padding: EdgeInsets.zero,
              gradientColors: appBarGradient,
              borderColor: subtleBorder,
              child: IconButton(
                onPressed: () {
                  setState(() => _dealSearchOpen = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _dealSearchFocus.requestFocus();
                  });
                },
                icon: Icon(Icons.search_rounded, size: 22, color: primaryText),
              ),
            ),
          ],
        );
      }
    } else if (isSections) {
      final canEdit = _controller.access.canEditComplex;
      final canDelete = _controller.access.canRemoveComplex;
      centerWidget = AppBarShell.capsule(
        context,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: InkWell(
          key: _complexTitleKey,
          onTap: () => _showComplexPicker(context),
          borderRadius: BorderRadius.circular(16),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _complexAppBarTitle(complex.name),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: primaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: colors.buttonPrimaryBg,
                ),
              ],
            ),
          ),
        ),
      );
      if (canEdit || canDelete) {
        trailingWidget = _buildComplexActionsMenu(
          context,
          complex: complex,
          primaryText: primaryText,
          appBarGradient: appBarGradient,
          subtleBorder: subtleBorder,
          canEdit: canEdit,
          canDelete: canDelete,
        );
      }
    } else {
      centerWidget = AppBarShell.capsule(
        context,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                key: _complexTitleKey,
                onTap: () => _showComplexPicker(context),
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _complexAppBarTitle(complex.name),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          color: primaryText,
                          letterSpacing: 0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: colors.buttonPrimaryBg,
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => ChessGridFilterDialog.show(
                  context: context,
                  controller: _controller,
                ),
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        multiBuildings ? buildingName : '$buildingName · $entranceText',
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.buttonPrimaryBg.withValues(alpha: 0.85),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.tune_rounded,
                      size: 11,
                      color: colors.buttonPrimaryBg.withValues(alpha: 0.85),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      trailingWidget = AppBarShell.capsule(
        context,
        width: AppBarShell.orbSize,
        padding: EdgeInsets.zero,
        gradientColors: appBarGradient,
        borderColor: subtleBorder,
        child: IconButton(
          onPressed: () => ChessGridFilterDialog.show(
            context: context,
            controller: _controller,
          ),
          icon: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Image.asset(
                'assets/icons/AppBar/filter.png',
                width: 20,
                height: 20,
                color: hasActiveFilter ? colors.buttonPrimaryBg : primaryText,
              ),
              if (hasActiveFilter)
                Positioned(
                  top: -1,
                  right: -1,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: colors.buttonPrimaryBg,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: colors.overlay.withValues(alpha: 0),
      forceMaterialTransparency: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: colors.overlay.withValues(alpha: 0),
      shadowColor: colors.overlay.withValues(alpha: 0),
      centerTitle: false,
      toolbarHeight: _appBarHeight,
      titleSpacing: 16,
      title: AppBarShell(
        leading: AppBarShell.capsule(
          context,
          width: AppBarShell.orbSize,
          padding: EdgeInsets.zero,
          gradientColors: appBarGradient,
          borderColor: subtleBorder,
          child: IconButton(
            onPressed: () {
              if (_dealSearchOpen) {
                _closeDealSearch();
              }
              if (_currentView != ChessViewMode.sections) {
                setState(() => _currentView = ChessViewMode.sections);
                return;
              }
              Navigator.pop(context);
            },
            icon: Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: primaryText,
            ),
          ),
        ),
        center: centerWidget,
        trailing: trailingWidget,
      ),
    );
  }

  Widget _buildComplexActionsMenu(
    BuildContext context, {
    required ResidentialComplex complex,
    required Color primaryText,
    required List<Color> appBarGradient,
    required Color subtleBorder,
    required bool canEdit,
    required bool canDelete,
  }) {
    final colors = context.appColors;
    return AppBarShell.capsule(
      context,
      width: AppBarShell.orbSize,
      padding: EdgeInsets.zero,
      gradientColors: appBarGradient,
      borderColor: subtleBorder,
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        tooltip: '',
        color: colors.surfacePrimary,
        surfaceTintColor: colors.surfacePrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (value) {
          switch (value) {
            case 'edit':
              ComplexAddSheet.show(context, complex: complex);
            case 'delete':
              _deleteCurrentComplex(complex);
            default:
              break;
          }
        },
        itemBuilder: (ctx) => [
          if (canEdit)
            PopupMenuItem<String>(
              value: 'edit',
              height: 46,
              child: Row(
                children: [
                  Icon(Icons.edit_rounded, size: 19, color: colors.iconSecondary),
                  const SizedBox(width: 12),
                  Text(
                    ctx.tr('chess_grid_edit_complex', fallback: 'Редактировать'),
                    style: TextStyle(
                      fontSize: 14,
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          if (canDelete)
            PopupMenuItem<String>(
              value: 'delete',
              height: 46,
              child: Row(
                children: [
                  Icon(Icons.delete_outline_rounded, size: 19, color: colors.error),
                  const SizedBox(width: 12),
                  Text(
                    ctx.tr('chess_grid_delete', fallback: 'Удалить'),
                    style: TextStyle(
                      fontSize: 14,
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w600,
                      color: colors.error,
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: Center(
          child: Icon(Icons.more_vert_rounded, color: primaryText, size: 20),
        ),
      ),
    );
  }

  Future<void> _deleteCurrentComplex(ResidentialComplex complex) async {
    final confirmed = await showChessDeleteDialog(
      context,
      title: context.tr('chess_grid_delete_complex', fallback: 'Удалить ЖК'),
      message: context.tr('chess_grid_delete_complex_confirm', fallback: 'Вы уверены, что хотите удалить этот ЖК?'),
    );
    if (!confirmed || !mounted) return;

    try {
      await _controller.deleteComplex(complex.id);
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_complex_deleted', fallback: 'ЖК удалён'),
        isSuccess: true,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: chessErrorText(context, e),
        isSuccess: false,
      );
    }
  }

  void _showQuickCreateMenu(BuildContext context) {
    final colors = context.appColors;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: colors.surfacePrimary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: colors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              context.tr('chess_grid_action_add_to_object', fallback: 'Добавить в объект'),
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            if (_controller.access.canCreateBuilding) ...[
              _buildCreateMenuItem(
                context: ctx,
                icon: Icons.domain_rounded,
                color: colors.buttonPrimaryBg,
                title: context.tr('chess_grid_action_add_building', fallback: 'Добавить корпус'),
                subtitle: context.tr('chess_grid_action_add_building_sub', fallback: 'Создать новый блок, этажи и квартиры на этаже'),
                onTap: () {
                  Navigator.pop(ctx);
                  BuildingFormSheet.show(context: context);
                },
              ),
              const SizedBox(height: 10),
            ],
            if (_controller.access.canCreateApartment) ...[
              _buildCreateMenuItem(
                context: ctx,
                icon: Icons.meeting_room_rounded,
                color: ApartmentStatus.available.color,
                title: context.tr('chess_grid_action_add_apartment', fallback: 'Добавить квартиру'),
                subtitle: context.tr('chess_grid_action_add_apartment_sub', fallback: 'Указать номер, комнатность, площадь, цену и фото'),
                onTap: () {
                  Navigator.pop(ctx);
                  ApartmentFormSheet.show(context: context);
                },
              ),
              const SizedBox(height: 10),
              _buildCreateMenuItem(
                context: ctx,
                icon: Icons.local_parking_rounded,
                color: Colors.blueAccent,
                title: context.tr('chess_grid_action_add_parking', fallback: 'Добавить парковочное место'),
                subtitle: context.tr('chess_grid_action_add_parking_sub', fallback: 'Подземная, крытая или открытая парковка'),
                onTap: () {
                  Navigator.pop(ctx);
                  ApartmentFormSheet.show(context: context, isParkingMode: true);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCreateMenuItem({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    return Material(
      color: colors.surfaceElevated.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Golos',
                        fontSize: 11.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.iconSecondary, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComplexPickerSheet extends StatefulWidget {
  const _ComplexPickerSheet({
    required this.complexes,
    required this.selectedId,
  });

  final List<ResidentialComplex> complexes;
  final int selectedId;

  @override
  State<_ComplexPickerSheet> createState() => _ComplexPickerSheetState();
}

class _ComplexPickerSheetState extends State<_ComplexPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final query = _search.text.trim().toLowerCase();
    final items = widget.complexes.where((complex) {
      if (query.isEmpty) return true;
      return complex.name.toLowerCase().contains(query);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
        decoration: BoxDecoration(
          color: colors.surfacePrimary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.tr('chess_grid_residential_complexes', fallback: 'Жилые комплексы'),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                autofocus: widget.complexes.length > 6,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: context.tr('chess_grid_search', fallback: 'Поиск'),
                  hintStyle: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                  prefixIcon: Icon(Icons.search, color: colors.iconSecondary),
                  filled: true,
                  fillColor: colors.fieldBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.buttonPrimaryBg),
                  ),
                ),
              ),
            ),
            Flexible(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                      child: Text(
                        context.tr('chess_grid_nothing_found', fallback: 'Ничего не найдено'),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 14,
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final complex = items[index];
                        final selected = complex.id == widget.selectedId;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pop(context, complex.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: selected
                                    ? colors.buttonPrimaryBg.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      complex.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                        fontSize: 15,
                                        color: selected ? colors.buttonPrimaryBg : colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Icon(Icons.check_rounded, size: 18, color: colors.buttonPrimaryBg),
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
      ),
    );
  }
}
