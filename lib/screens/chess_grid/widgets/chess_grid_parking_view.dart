import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/order_create_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/parking_detail_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:flutter/material.dart';

class ChessGridParkingView extends StatelessWidget {
  final ChessGridController controller;
  final VoidCallback? onAddParking;

  const ChessGridParkingView({
    super.key,
    required this.controller,
    this.onAddParking,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final parkingSpots = controller.parkingSpots
        .where((spot) => spot.complexId == controller.selectedComplexId || spot.complexId == 0)
        .toList();

    return Column(
      children: [
        // Top summary & Add button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.trArgs('chess_grid_misc_parking_spots_count', fallback: 'Парковочные места ({count})', args: {'count': parkingSpots.length}),
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: colors.textPrimary,
                ),
              ),
              if (onAddParking != null)
              ElevatedButton.icon(
                onPressed: onAddParking,
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.tr('chess_grid_misc_add_spot', fallback: 'Добавить место')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.buttonPrimaryBg,
                  foregroundColor: colors.buttonPrimaryFg,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Grid of parking spots
        Expanded(
          child: parkingSpots.isEmpty
              ? Center(
                  child: Text(
                    context.tr('chess_grid_misc_no_parking_spots', fallback: 'Нет добавленных парковочных мест'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      color: colors.textSecondary,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: parkingSpots.length,
                  itemBuilder: (context, index) {
                    final spot = parkingSpots[index];
                    return _buildParkingCard(context, spot);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildParkingCard(BuildContext context, ParkingSpot spot) {
    final colors = context.appColors;
    final statusColor = spot.status.color;
    final isAvailable = spot.status == ApartmentStatus.available;

    Apartment? linkedApt;
    if (spot.linkedApartmentId != null) {
      linkedApt = controller.findApartmentById(spot.linkedApartmentId);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => ParkingDetailSheet.show(
          context: context,
          spot: spot,
          canBook: controller.access.canBookApartment,
          onCreateOrder: () {
            if (!controller.access.canBookApartment) return;
            OrderCreateSheet.show(context: context, parking: spot);
          },
        ),
        child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.local_parking_rounded, size: 20, color: colors.buttonPrimaryBg),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.trArgs('chess_grid_parking_place_no', fallback: 'Место {number}', args: {'number': spot.number}),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          '${context.trArgs('chess_grid_misc_parking_of_type', fallback: '{type} парковка', args: {'type': _parkingTypeLabel(context, spot.type)})} · ${context.trArgs('chess_grid_building_n', fallback: 'Корпус {n}', args: {'n': spot.buildingKey})}',
                          style: TextStyle(
                            fontFamily: 'Golos',
                            fontSize: 11.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: spot.status.bgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        ChessGridL10n.statusLabel(context, spot.status),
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
              ],
            ),
            const SizedBox(height: 10),

            // Specs & link
            Row(
              children: [
                Text(
                  context.trArgs('chess_grid_misc_area_value', fallback: 'Площадь: {area} м²', args: {'area': spot.area}),
                  style: TextStyle(fontFamily: 'Golos', fontSize: 12, color: colors.textSecondary),
                ),
                const SizedBox(width: 16),
                if (linkedApt != null)
                  Expanded(
                    child: Text(
                      context.trArgs('chess_grid_misc_linked_apt', fallback: 'Привязано: кв. № {number}', args: {'number': linkedApt.number}),
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: colors.buttonPrimaryBg,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  Text(
                    context.tr('chess_grid_no_link', fallback: 'Без привязки'),
                    style: TextStyle(fontFamily: 'Golos', fontSize: 11.5, color: colors.textMuted),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // Price & Order Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  spot.price.toStringAsFixed(0),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: colors.textPrimary,
                  ),
                ),
                if (controller.access.canBookApartment)
                ElevatedButton(
                  onPressed: isAvailable
                      ? () => OrderCreateSheet.show(context: context, parking: spot)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.buttonPrimaryBg,
                    foregroundColor: colors.buttonPrimaryFg,
                    disabledBackgroundColor: colors.borderSubtle,
                    disabledForegroundColor: colors.textMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: isAvailable ? 1 : 0,
                  ),
                  child: Text(
                    context.tr('chess_grid_create_order', fallback: 'Создать сделку'),
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
      ),
    );
  }
}

/// Тип парковки хранится по-русски («Подземная»…) — переводим только для показа.
String _parkingTypeLabel(BuildContext context, String type) {
  switch (type) {
    case 'Подземная':
      return context.tr('chess_grid_parking_underground', fallback: type);
    case 'Открытая':
      return context.tr('chess_grid_parking_open', fallback: type);
    case 'Закрытая':
      return context.tr('chess_grid_parking_closed', fallback: type);
  }
  return type;
}
