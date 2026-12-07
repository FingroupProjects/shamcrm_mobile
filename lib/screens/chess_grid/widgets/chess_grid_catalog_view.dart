import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:flutter/material.dart';

class ChessGridCatalogView extends StatelessWidget {
  final ChessGridController controller;
  final ValueChanged<Apartment> onSelectApartment;
  final ValueChanged<Apartment>? onOpenDeal;

  const ChessGridCatalogView({
    super.key,
    required this.controller,
    required this.onSelectApartment,
    this.onOpenDeal,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final apartments = controller.filteredApartments;

    if (apartments.isEmpty) {
      final filtersActive = !controller.filter.isDefault;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                filtersActive ? Icons.search_off_rounded : Icons.apartment_outlined,
                size: 48,
                color: colors.iconSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                filtersActive
                    ? context.tr('chess_grid_no_results', fallback: 'Нет квартир по выбранным фильтрам')
                    : context.tr('chess_grid_misc_no_apartments_yet', fallback: 'Квартир пока нет'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                filtersActive
                    ? context.tr('chess_grid_misc_try_reset_filters', fallback: 'Попробуйте сбросить фильтры или расширить диапазон цен и площади')
                    : context.tr('chess_grid_misc_no_apartments_in_building', fallback: 'В этом корпусе ещё нет квартир'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Golos',
                  fontSize: 12,
                  color: colors.textSecondary,
                ),
              ),
              if (filtersActive) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () => controller.resetFilter(),
                  child: Text(context.tr('chess_grid_misc_reset_filters', fallback: 'Сбросить фильтры')),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
      itemCount: apartments.length,
      itemBuilder: (context, index) {
        final apt = apartments[index];
        final isAvailable = apt.status == ApartmentStatus.available;
        final canEditDeal = apt.status == ApartmentStatus.booked ||
            apt.status == ApartmentStatus.reserved;
        final canOpenDeal = isAvailable || canEditDeal;
        final statusColor = apt.status.color;

        return GestureDetector(
          onTap: () => onSelectApartment(apt),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: colors.surfacePrimary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.6)),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card header
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: apt.status.bgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ChessGridL10n.statusLabel(context, apt.status),
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '№ ${apt.displayNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        apt.totalPrice.toStringAsFixed(0),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          color: colors.buttonPrimaryBg,
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    context.trArgs('chess_grid_misc_apt_location', fallback: '{building}, подъезд {entrance}, {floor} этаж', args: {'building': apt.buildingName, 'entrance': apt.entrance, 'floor': apt.floor}) +
                        (apt.rooms > 0 ? ' · ${context.trArgs('chess_grid_misc_rooms_n', fallback: '{n}-комн.', args: {'n': apt.rooms})}' : ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Golos',
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Specs chips row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      _buildChip(context, Icons.straighten_rounded, '${apt.totalArea} ${context.tr('chess_grid_sqm', fallback: 'м²')}'),
                      const SizedBox(width: 8),
                      _buildChip(context, Icons.meeting_room_outlined, context.trArgs('chess_grid_misc_area_living_short', fallback: '{area} м² жил.', args: {'area': apt.livingArea})),
                      const SizedBox(width: 8),
                      _buildChip(context, Icons.kitchen_outlined, context.trArgs('chess_grid_misc_area_kitchen_short', fallback: '{area} м² кух.', args: {'area': apt.kitchenArea})),
                      const Spacer(),
                      Text(
                        '${apt.pricePerSqm.toStringAsFixed(0)} / ${context.tr('chess_grid_sqm', fallback: 'м²')}',
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),

                // Action bottom row
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAvailable
                            ? context.tr('chess_grid_misc_free_for_deal', fallback: 'Свободно для сделки')
                            : canEditDeal
                                ? context.tr('chess_grid_misc_deal_editable', fallback: 'Можно изменить сделку')
                                : context.tr('chess_grid_misc_sold_not_editable', fallback: 'Проданную квартиру нельзя изменить'),
                        style: TextStyle(
                          fontFamily: 'Golos',
                          fontSize: 11,
                          color: canOpenDeal ? colors.success : colors.textMuted,
                          fontStyle: isAvailable ? FontStyle.normal : FontStyle.italic,
                        ),
                      ),
                      if (controller.access.canBookApartment)
                      ElevatedButton(
                        onPressed: !canOpenDeal
                            ? null
                            : isAvailable
                                ? () => OrderCreateSheet.show(context: context, apartment: apt)
                                : () => onOpenDeal?.call(apt),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.buttonPrimaryBg,
                          foregroundColor: colors.buttonPrimaryFg,
                          disabledBackgroundColor: colors.borderSubtle,
                          disabledForegroundColor: colors.textMuted,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: canOpenDeal ? 1 : 0,
                        ),
                        child: Text(
                          isAvailable
                              ? context.tr('chess_grid_create_order', fallback: 'Создать сделку')
                              : context.tr('chess_grid_misc_edit_deal', fallback: 'Редактировать сделку'),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChip(BuildContext context, IconData icon, String text) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: colors.iconSecondary),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Golos',
              fontWeight: FontWeight.w500,
              fontSize: 10.5,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

