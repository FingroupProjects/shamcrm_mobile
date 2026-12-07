import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:flutter/material.dart';

class ChessGridFilterDialog extends StatefulWidget {
  final dynamic controller;

  const ChessGridFilterDialog({super.key, required this.controller});

  static Future<void> show({
    required BuildContext context,
    required dynamic controller,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ChessGridFilterDialog(controller: controller),
      ),
    );
  }

  @override
  State<ChessGridFilterDialog> createState() => _ChessGridFilterDialogState();
}

class _ChessGridFilterDialogState extends State<ChessGridFilterDialog> {
  late int _complexId;
  bool _isLoadingComplex = false;
  late String _buildingKey;

  /// Мультивыбор корпусов. Пусто — «Все корпуса».
  late Set<String> _buildingKeys;
  late int _entrance;
  late Set<int> _rooms;
  int _selectedRoom = 0;
  late TextEditingController _minPriceController;
  late TextEditingController _maxPriceController;
  late TextEditingController _minAreaController;
  late TextEditingController _maxAreaController;
  late Set<ApartmentStatus> _statuses;
  ApartmentStatus? _selectedStatus;

  @override
  void initState() {
    super.initState();
    final f = widget.controller.filter;
    _complexId = widget.controller.complex.id;
    final List<Building> buildings = (widget.controller.complex.buildings as Iterable).cast<Building>().toList();
    _buildingKey = f.buildingKey.isNotEmpty
        ? f.buildingKey
        : (buildings.isNotEmpty ? buildings.first.key : '');
    _buildingKeys = Set<String>.from(widget.controller.selectedBuildingKeys);
    _entrance = f.entrance;
    _rooms = Set<int>.from(f.rooms);
    _selectedRoom = _rooms.length == 1 ? _rooms.first : 0;
    _minPriceController = TextEditingController(text: f.minPrice != null ? '${f.minPrice!.toInt()}' : '');
    _maxPriceController = TextEditingController(text: f.maxPrice != null ? '${f.maxPrice!.toInt()}' : '');
    _minAreaController = TextEditingController(text: f.minArea != null ? _plain(f.minArea!) : '');
    _maxAreaController = TextEditingController(text: f.maxArea != null ? _plain(f.maxArea!) : '');
    _statuses = Set<ApartmentStatus>.from(f.statuses);
    _selectedStatus = _statuses.length == 1 ? _statuses.first : null;

    if (widget.controller.complexes.isEmpty) {
      widget.controller.loadDataFromApi().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  /// 45.0 → «45», 45.5 → «45.5».
  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _onComplexChanged(int newComplexId) async {
    if (newComplexId == _complexId) return;

    setState(() {
      _complexId = newComplexId;
      _isLoadingComplex = true;
    });

    try {
      await widget.controller.loadComplexDetails(newComplexId);
      final List<Building> buildings =
          (widget.controller.complex.buildings as Iterable).cast<Building>().toList();
      if (mounted) {
        setState(() {
          _buildingKey = buildings.isNotEmpty ? buildings.first.key : '';
          _buildingKeys = <String>{};
          _entrance = 0;
          _rooms.clear();
          _selectedRoom = 0;
        });
      }
    } catch (e) {
      debugPrint('Error loading complex $newComplexId: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingComplex = false);
      }
    }
  }

  @override
  void dispose() {
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _minAreaController.dispose();
    _maxAreaController.dispose();
    super.dispose();
  }

  ButtonStyle _buildActionButtonStyle() {
    return TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      backgroundColor:
          context.appColors.buttonSecondaryBg.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      side: BorderSide(color: context.appColors.buttonPrimaryBg, width: 0.5),
    );
  }

  /// «45,5», «82 000», «82000.5» → число; пусто или мусор → null.
  static double? _parseNumber(String text) {
    final cleaned = text.replaceAll(RegExp(r'[\s\u00A0]'), '').replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    return value != null && value >= 0 ? value : null;
  }

  void _applyFilters() {
    var minP = _parseNumber(_minPriceController.text);
    var maxP = _parseNumber(_maxPriceController.text);
    var minA = _parseNumber(_minAreaController.text);
    var maxA = _parseNumber(_maxAreaController.text);

    // «от» больше «до» — пользователь перепутал поля, меняем местами,
    // а не показываем пустую шахматку.
    if (minP != null && maxP != null && minP > maxP) {
      final t = minP;
      minP = maxP;
      maxP = t;
    }
    if (minA != null && maxA != null && minA > maxA) {
      final t = minA;
      minA = maxA;
      maxA = t;
    }

    // Новый фильтр целиком: пустое поле = граница снята (copyWith её бы
    // сохранил, и цену/площадь было бы невозможно сбросить).
    // controller здесь dynamic — приводим типы явно, иначе Set<dynamic>.
    final List<Building> buildings =
        (widget.controller.complex.buildings as Iterable).cast<Building>().toList();
    final List<Building> picked =
        buildings.where((b) => _buildingKeys.contains(b.key)).toList();
    final single = picked.length == 1 || buildings.length == 1;
    final primaryKey = picked.isNotEmpty
        ? picked.first.key
        : (buildings.isNotEmpty ? buildings.first.key : _buildingKey);
    widget.controller.setFilter(ChessGridFilter(
      buildingKey: primaryKey,
      entrance: single ? _entrance : 0,
      rooms: Set<int>.from(_rooms),
      minPrice: minP,
      maxPrice: maxP,
      minArea: minA,
      maxArea: maxA,
      // «Все статусы» = пустой набор, иначе фильтр считается активным.
      statuses: _statuses.length == ApartmentStatus.values.length
          ? <ApartmentStatus>{}
          : Set<ApartmentStatus>.from(_statuses),
    ));
    widget.controller.setSelectedBuildings(picked.map((b) => b.key).toSet().cast<String>());

    Navigator.pop(context);
  }

  void _resetFilters() {
    setState(() {
      _buildingKeys = <String>{};
      _entrance = 0;
      _rooms.clear();
      _selectedRoom = 0;
      _minPriceController.clear();
      _maxPriceController.clear();
      _minAreaController.clear();
      _maxAreaController.clear();
      _statuses = <ApartmentStatus>{};
      _selectedStatus = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final controller = widget.controller;
    final List<ResidentialComplex> complexes =
        (controller.complexes as Iterable).cast<ResidentialComplex>().toList();
    final List<ResidentialComplex> allComplexes = complexes.isNotEmpty
        ? complexes
        : (controller.complex.id != 0 ? [controller.complex] : <ResidentialComplex>[]);

    final List<Building> buildings = (controller.complex.buildings as Iterable).cast<Building>().toList();

    // Подъезд выбирается только когда выбран один корпус.
    final pickedBuildings = buildings.where((b) => _buildingKeys.contains(b.key)).toList();
    final Building? building = pickedBuildings.length == 1
        ? pickedBuildings.first
        : (buildings.length == 1 ? buildings.first : null);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header in the exact CRM style (Лиды / Сделки / Задачи)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('chess_grid_filter_title', fallback: 'Фильтр'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      fontFamily: 'Gilroy',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _resetFilters,
                  style: _buildActionButtonStyle(),
                  child: Text(
                    context.tr('chess_grid_reset_filters', fallback: 'Сбросить'),
                    style: context.appTextStyles.labelLg.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.buttonPrimaryBg,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _applyFilters,
                  style: _buildActionButtonStyle(),
                  child: Text(
                    context.tr('chess_grid_apply', fallback: 'Применить'),
                    style: context.appTextStyles.labelLg.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.buttonPrimaryBg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 0. Complex (ЖК) Dropdown
                  _buildDropdown<int>(
                    key: ValueKey('complex_$_complexId'),
                    label: context.tr('chess_grid_complex_label', fallback: 'ЖК'),
                    value: _complexId,
                    items: allComplexes.map((c) {
                      return DropdownMenuItem<int>(
                        value: c.id,
                        child: Text(
                          c.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _isLoadingComplex
                        ? (_) {}
                        : (val) {
                            if (val != null && val != _complexId) {
                              _onComplexChanged(val);
                            }
                          },
                  ),
                  if (_isLoadingComplex) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        minHeight: 2.5,
                        backgroundColor: colors.fieldBg,
                        valueColor: AlwaysStoppedAnimation<Color>(colors.buttonPrimaryBg),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // 1. Корпуса — мультивыбор («Все» или несколько)
                  _buildBuildingsField(buildings),
                  const SizedBox(height: 14),

                  // 2. Entrance Dropdown
                  if (building != null && building.entranceCount > 0) ...[
                    _buildDropdown<int>(
                      label: context.tr('chess_grid_entrance_label', fallback: 'Подъезд'),
                      value: _entrance,
                      items: [
                        DropdownMenuItem(
                          value: 0,
                          child: Text(context.tr('chess_grid_all_entrances', fallback: 'Все подъезды')),
                        ),
                        for (int e = 1; e <= building.entranceCount; e++)
                          DropdownMenuItem(
                            value: e,
                            child: Text('${context.tr('chess_grid_entrance_label', fallback: 'Подъезд')} $e'),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _entrance = val);
                      },
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 3. Rooms Dropdown
                  _buildDropdown<int>(
                    label: context.tr('chess_grid_rooms_count_label', fallback: 'Количество комнат'),
                    value: _selectedRoom,
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text(context.tr('chess_grid_all_rooms', fallback: 'Все комнаты')),
                      ),
                      DropdownMenuItem(
                        value: 1,
                        child: Text(context.tr('chess_grid_room_1', fallback: '1 комната')),
                      ),
                      DropdownMenuItem(
                        value: 2,
                        child: Text(context.tr('chess_grid_rooms_2_label', fallback: '2 комнаты')),
                      ),
                      DropdownMenuItem(
                        value: 3,
                        child: Text(context.tr('chess_grid_rooms_3_label', fallback: '3 комнаты')),
                      ),
                      DropdownMenuItem(
                        value: 4,
                        child: Text(context.tr('chess_grid_rooms_4plus_label', fallback: '4+ комнат')),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedRoom = val;
                          if (val == 0) {
                            _rooms.clear();
                          } else {
                            _rooms = {val};
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),

                  // 4. Status Dropdown
                  _buildDropdown<ApartmentStatus?>(
                    label: context.tr('chess_grid_apartment_status_filter', fallback: 'Статус квартиры'),
                    value: _selectedStatus,
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(context.tr('chess_grid_all_statuses', fallback: 'Все статусы')),
                      ),
                      ...ApartmentStatus.values.map((s) {
                        return DropdownMenuItem<ApartmentStatus?>(
                          value: s,
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Text(s.localizedLabel(context)),
                            ],
                          ),
                        );
                      }),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedStatus = val;
                        if (val == null) {
                          _statuses = <ApartmentStatus>{};
                        } else {
                          _statuses = {val};
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),

                  // 5. Price Range (каждое поле на отдельной строке)
                  CustomTextField(
                    controller: _minPriceController,
                    label: context.tr('chess_grid_price_from', fallback: 'Цена от'),
                    hintText: context.tr('chess_grid_min_price_hint', fallback: 'Введите минимальную сумму'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _maxPriceController,
                    label: context.tr('chess_grid_price_to', fallback: 'Цена до'),
                    hintText: context.tr('chess_grid_max_price_hint', fallback: 'Введите максимальную сумму'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 14),

                  // 6. Area Range (каждое поле на отдельной строке)
                  CustomTextField(
                    controller: _minAreaController,
                    label: context.tr('chess_grid_area_from', fallback: 'Общая площадь от, м²'),
                    hintText: context.tr('chess_grid_min_area_hint', fallback: 'Введите минимальную площадь'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _maxAreaController,
                    label: context.tr('chess_grid_area_to', fallback: 'Общая площадь до, м²'),
                    hintText: context.tr('chess_grid_max_area_hint', fallback: 'Введите максимальную площадь'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _buildingsSummary(List<Building> buildings) {
    final picked = buildings.where((b) => _buildingKeys.contains(b.key)).toList();
    if (picked.isEmpty || picked.length == buildings.length) {
      return context.tr('chess_grid_all_buildings', fallback: 'Все корпуса');
    }
    return picked.map((b) => b.name).join(', ');
  }

  Widget _buildBuildingsField(List<Building> buildings) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('chess_grid_building', fallback: 'Корпус'),
          style: TextStyle(
            fontSize: 13,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: AppFieldStyle.radius,
          onTap: buildings.isEmpty ? null : () => _pickBuildings(buildings),
          child: InputDecorator(
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: colors.fieldBg,
              contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              border: AppFieldStyle.outline(context),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppFieldStyle.radius,
                borderSide: AppFieldStyle.side(context),
              ),
              suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: colors.iconSecondary),
              suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 20),
            ),
            child: Text(
              _buildingsSummary(buildings),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickBuildings(List<Building> buildings) async {
    final colors = context.appColors;
    var selected = Set<String>.from(_buildingKeys);
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      backgroundColor: colors.surfacePrimary,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final allSelected = selected.isEmpty || selected.length == buildings.length;
          TextStyle itemStyle(bool bold) => TextStyle(
                fontSize: 15,
                fontFamily: 'Gilroy',
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: colors.textPrimary,
              );
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('chess_grid_building', fallback: 'Корпус'),
                            style: itemStyle(true).copyWith(fontSize: 17),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, selected),
                          style: _buildActionButtonStyle(),
                          child: Text(
                            context.tr('chess_grid_apply', fallback: 'Применить'),
                            style: context.appTextStyles.labelLg.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.buttonPrimaryBg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        CheckboxListTile(
                          value: allSelected,
                          activeColor: colors.buttonPrimaryBg,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            context.tr('chess_grid_all_buildings', fallback: 'Все корпуса'),
                            style: itemStyle(true),
                          ),
                          onChanged: (_) => setSheetState(() => selected = <String>{}),
                        ),
                        const Divider(height: 1),
                        for (final b in buildings)
                          CheckboxListTile(
                            value: !allSelected && selected.contains(b.key),
                            activeColor: colors.buttonPrimaryBg,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(b.name, style: itemStyle(false)),
                            onChanged: (checked) => setSheetState(() {
                              if (allSelected) selected = <String>{};
                              if (checked == true) {
                                selected.add(b.key);
                              } else {
                                selected.remove(b.key);
                              }
                              // Отмечены все — это «Все».
                              if (selected.length == buildings.length) selected = <String>{};
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _buildingKeys = result;
      _entrance = 0;
      final first = buildings.where((b) => result.contains(b.key)).firstOrNull;
      if (first != null) _buildingKey = first.key;
    });
  }

  Widget _buildDropdown<T>({
    Key? key,
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    final colors = context.appColors;
    final T? selectedValue = items.any((i) => i.value == value)
        ? value
        : (items.isNotEmpty ? items.first.value : null);

    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        DropdownButtonFormField<T>(
          initialValue: selectedValue,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.fieldBg,
            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            border: AppFieldStyle.outline(context),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppFieldStyle.radius,
              borderSide: AppFieldStyle.side(context),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppFieldStyle.radius,
              borderSide: AppFieldStyle.side(context, focused: true),
            ),
          ),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: colors.iconSecondary),
          dropdownColor: colors.surfacePrimary,
          style: TextStyle(
            fontSize: 14,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}

