import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/custom_widget/custom_phone_number_input.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/building_form_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_delete_dialog.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/complex_cover_image.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/complex_map_picker_screen.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_location.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/work_schedule_selector.dart';
import 'package:crm_task_manager/widgets/required_field_slot.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ComplexAddSheet extends StatefulWidget {
  final ResidentialComplex? complex;

  const ComplexAddSheet({super.key, this.complex});

  static Future<void> show(BuildContext context, {ResidentialComplex? complex}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ComplexAddSheet(complex: complex),
      ),
    );
  }

  @override
  State<ComplexAddSheet> createState() => _ComplexAddSheetState();
}

class _BuildingDraft {
  final int id;
  final name = TextEditingController();
  final entrances = TextEditingController();
  final floors = TextEditingController();

  _BuildingDraft(this.id);

  void dispose() {
    name.dispose();
    entrances.dispose();
    floors.dispose();
  }
}

class _ComplexAddSheetState extends State<ComplexAddSheet> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _buildingCountController = TextEditingController();
  final _salesAddressController = TextEditingController();
  final _salesPhoneController = TextEditingController();
  Country? _selectedCountry;
  String _formattedPhone = '';
  final _salesEmailController = TextEditingController();
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 18, minute: 0);
  String _workingHoursSummary = 'Пн–Пт: 09:00 – 18:00';
  /// Сохранённый график ЖК (при редактировании) — чтобы не сбрасывать на Пн–Пт.
  List<DayScheduleItem>? _initialScheduleDays;
  List<DayScheduleItem> _scheduleDays = createDefaultDays();

  // TZ Section 1: Geolocation & Photos
  // Пусто, пока пользователь не выбрал точку (GPS или карта).
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  final List<String> _photos = [];
  // Required fields validation like LeadAddScreen
  Set<String> _missingFields = {};
  String? _firstMissingField;
  int _fieldErrorPulse = 0;

  bool _isLocating = false;
  bool _isSaving = false;
  final List<_BuildingDraft> _buildings = [];
  List<Building> _existingBuildings = [];
  int _buildingSeq = 0;

  bool get _isEdit => widget.complex != null;

  @override
  void initState() {
    super.initState();
    final c = widget.complex;
    if (c == null) {
      _addBuilding(notify: false);
    }
    if (c != null) {
      _existingBuildings = List.of(c.buildings);
      if (_existingBuildings.isEmpty) _loadExistingBuildings(c.id);
      _nameController.text = c.name;
      _addressController.text = c.address;
      _buildingCountController.text = c.buildingCount > 0 ? c.buildingCount.toString() : '';
      _salesAddressController.text = c.salesOffice.address;

      final parsed = parsePhoneCountryAndNumber(c.salesOffice.phone);
      _selectedCountry = parsed.country;
      _salesPhoneController.text = parsed.localNumber;
      _formattedPhone = c.salesOffice.phone;

      _salesEmailController.text = c.salesOffice.email;
      if (c.lat != 0 && c.lng != 0) {
        _latController.text = c.lat.toString();
        _lngController.text = c.lng.toString();
      }
      if (c.photos.isNotEmpty) {
        _photos.addAll(c.photos);
      }
      _workingHoursSummary = ResidentialComplex.formatScheduleString(c.salesOffice.workingHours);
      _initialScheduleDays = parseScheduleSummary(_workingHoursSummary);
      if (_initialScheduleDays != null) {
        _scheduleDays = _initialScheduleDays!.map((d) => d.copyWith()).toList();
      }
      if (c.startTime != null && c.startTime!.contains(':')) {
        final p = c.startTime!.split(':');
        _startTime = TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: int.tryParse(p[1]) ?? 0);
      }
      if (c.endTime != null && c.endTime!.contains(':')) {
        final p = c.endTime!.split(':');
        _endTime = TimeOfDay(hour: int.tryParse(p[0]) ?? 18, minute: int.tryParse(p[1]) ?? 0);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _buildingCountController.dispose();
    _salesAddressController.dispose();
    _salesPhoneController.dispose();
    _salesEmailController.dispose();
    _latController.dispose();
    _lngController.dispose();
    for (final building in _buildings) {
      building.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExistingBuildings(int complexId) async {
    try {
      final buildings = await ChessGridController.instance.buildingsOf(complexId);
      if (!mounted) return;
      setState(() => _existingBuildings = buildings);
    } catch (_) {}
  }

  void _addBuilding({bool notify = true}) {
    final draft = _BuildingDraft(++_buildingSeq);
    _buildings.add(draft);
    if (notify && mounted) setState(() {});
  }

  void _removeBuilding(_BuildingDraft draft) {
    setState(() => _buildings.remove(draft));
    draft.dispose();
  }

  Future<void> _detectCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final pos = await chessCurrentPosition(context);
      if (pos == null || !mounted) return;
      setState(() {
        _latController.text = pos.latitude.toStringAsFixed(6);
        _lngController.text = pos.longitude.toStringAsFixed(6);
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_coordinates_detected', fallback: 'Координаты определены'),
        isSuccess: true,
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }


  Future<void> _pickPhotos() async {
    try {
      final picker = ImagePicker();
      final images = await picker.pickMultiImage();
      if (images.isNotEmpty) {
        setState(() {
          _photos.addAll(images.map((img) => img.path));
        });
      }
    } catch (e) {
      debugPrint('Error picking photos: $e');
    }
  }

  Future<void> _pickFromMap() async {
    final lat = double.tryParse(_latController.text) ?? 41.311081;
    final lng = double.tryParse(_lngController.text) ?? 69.240562;
    final bCount = int.tryParse(_buildingCountController.text) ?? 3;
    final name = _nameController.text.trim();
    final result = await ComplexMapPickerScreen.show(
      context: context,
      initialLat: lat,
      initialLng: lng,
      initialAddress: _addressController.text.trim().isNotEmpty
          ? _addressController.text.trim()
          : null,
      complexName: name.isNotEmpty ? name : context.tr('chess_grid_new_complex', fallback: 'Новый ЖК'),
      buildingCount: bCount,
    );

    if (result != null && mounted) {
      setState(() {
        _latController.text = result.latitude.toStringAsFixed(6);
        _lngController.text = result.longitude.toStringAsFixed(6);
        if (_addressController.text.trim().isEmpty && result.address != null) {
          _addressController.text = result.address!;
        }
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_map_point_selected', fallback: 'Точка на карте выбрана'),
        isSuccess: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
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

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isEdit
                      ? context.tr('chess_grid_edit_complex', fallback: 'Редактировать жилой комплекс')
                      : context.tr('chess_grid_new_complex', fallback: 'Добавление объекта (ЖК)'),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: colors.textPrimary,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: colors.iconSecondary),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Form fields in Lead style
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RequiredFieldSlot(
                    invalid: _missingFields.contains('name'),
                    focus: _firstMissingField == 'name',
                    pulse: _fieldErrorPulse,
                    message: context.tr('chess_grid_specify_building_name', fallback: 'Укажите название ЖК'),
                    child: CustomTextField(
                      controller: _nameController,
                      hintText: context.tr('chess_grid_enter_complex_name', fallback: 'Введите название ЖК'),
                      label: context.tr('chess_grid_complex_name', fallback: 'Название объекта (ЖК) *'),
                      hasError: _missingFields.contains('name'),
                      onChanged: (val) {
                        if (val.trim().isNotEmpty && _missingFields.contains('name')) {
                          setState(() {
                            _missingFields.remove('name');
                            if (_firstMissingField == 'name') _firstMissingField = null;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  RequiredFieldSlot(
                    invalid: _missingFields.contains('address'),
                    focus: _firstMissingField == 'address',
                    pulse: _fieldErrorPulse,
                    message: context.tr('chess_grid_enter_complex_address', fallback: 'Укажите адрес ЖК'),
                    child: CustomTextField(
                      controller: _addressController,
                      hintText: context.tr('chess_grid_enter_complex_address', fallback: 'Введите адрес ЖК'),
                      label: context.tr('chess_grid_address', fallback: 'Адрес ЖК *'),
                      hasError: _missingFields.contains('address'),
                      onChanged: (val) {
                        if (val.trim().isNotEmpty && _missingFields.contains('address')) {
                          setState(() {
                            _missingFields.remove('address');
                            if (_firstMissingField == 'address') _firstMissingField = null;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  // [Количество корпусов закомментировано по требованию]
                  // CustomTextField(
                  //   controller: _buildingCountController,
                  //   hintText: 'Введите количество корпусов',
                  //   label: 'Количество корпусов ЖК',
                  //   keyboardType: TextInputType.number,
                  // ),
                  // const SizedBox(height: 20),

                  // Geolocation Block (TZ Section 1: GPS & Google Satellite Map)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr('chess_grid_geolocation_title', fallback: 'Геолокация объекта'),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: colors.textPrimary,
                        ),
                      ),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: _isLocating ? null : _detectCurrentLocation,
                            icon: _isLocating
                                ? const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.my_location_rounded, size: 15),
                            label: const Text(
                              'GPS',
                              style: TextStyle(fontFamily: 'Gilroy', fontSize: 12),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.buttonPrimaryBg,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pickFromMap,
                            icon: const Icon(Icons.map_outlined, size: 15),
                            label: Text(
                              context.tr('map', fallback: 'Карта'),
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.buttonPrimaryBg,
                              side: BorderSide(color: colors.buttonPrimaryBg.withValues(alpha: 0.6)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // [Ручной ввод широты и долготы закомментирован, задается через GPS или Карту]
                  if (_latController.text.isNotEmpty && _lngController.text.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_rounded, size: 18, color: colors.buttonPrimaryBg),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${context.tr('chess_grid_coordinates_label', fallback: 'Координаты')}: ${_latController.text}, ${_lngController.text}',
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  // Row(
                  //   children: [
                  //     Expanded(
                  //       child: CustomTextField(
                  //         controller: _latController,
                  //         label: 'Широта (Lat)',
                  //         hintText: '41.311081',
                  //         keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  //       ),
                  //     ),
                  //     const SizedBox(width: 10),
                  //     Expanded(
                  //       child: CustomTextField(
                  //         controller: _lngController,
                  //         label: 'Долгота (Lng)',
                  //         hintText: '69.240562',
                  //         keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  //       ),
                  //     ),
                  //   ],
                  // ),
                  const SizedBox(height: 20),

                  // Photos of Complex (TZ Section 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${context.tr('chess_grid_photos', fallback: 'Фотографии комплекса')} (${_photos.length})',
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: colors.textPrimary,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _pickPhotos,
                        icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                        label: Text(
                          context.tr('chess_grid_add_photo', fallback: 'Добавить фото'),
                          style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.buttonPrimaryBg,
                        ),
                      ),
                    ],
                  ),
                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 72,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (ctx, idx) {
                          final path = _photos[idx];
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  color: colors.surfaceElevated,
                                  child: ComplexCoverImage(
                                    photo: path,
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                    placeholder: Icon(
                                      Icons.broken_image_rounded,
                                      color: colors.iconSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => setState(() => _photos.removeAt(idx)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Sales Office Block (TZ Section 1)
                  Text(
                    context.tr('chess_grid_sales_dept_data', fallback: 'Данные отдела продаж'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  CustomTextField(
                    controller: _salesAddressController,
                    hintText: context.tr('chess_grid_enter_sales_address', fallback: 'Введите адрес офиса продаж'),
                    label: context.tr('chess_grid_sales_address', fallback: 'Адрес отдела продаж'),
                  ),
                  const SizedBox(height: 14),

                  CustomPhoneNumberInput(
                    controller: _salesPhoneController,
                    label: context.tr('chess_grid_phone', fallback: 'Телефон'),
                    initialCountry: _selectedCountry,
                    onInputChanged: (val) {
                      _formattedPhone = val;
                    },
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    controller: _salesEmailController,
                    hintText: context.tr('chess_grid_enter_email', fallback: 'Введите email'),
                    label: context.tr('chess_grid_email', fallback: 'Электронная почта'),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),

                  // Working Hours Interactive Schedule Selector
                  WorkScheduleSelector(
                    initialDays: _initialScheduleDays,
                    initialTimeFrom: _startTime,
                    initialTimeTo: _endTime,
                    onChanged: (summary, startTime, endTime, days) {
                      _workingHoursSummary = summary;
                      _startTime = startTime;
                      _endTime = endTime;
                      _scheduleDays = days;
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildBuildingsSection(colors),
                  const SizedBox(height: 16),
                  const SizedBox(height: 8),

                  // Submit button in Lead style
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.buttonPrimaryBg,
                        foregroundColor: colors.buttonPrimaryFg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 2,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              _isEdit
                                  ? context.tr('chess_grid_save_changes', fallback: 'Сохранить изменения')
                                  : context.tr('chess_grid_create_complex_full', fallback: 'Создать жилой комплекс'),
                              style: const TextStyle(
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBuildingsSection(dynamic colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('chess_grid_buildings_houses', fallback: 'Корпуса / Дома'),
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: colors.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _isSaving ? null : () => _addBuilding(),
              icon: Icon(Icons.add_rounded, size: 18, color: colors.buttonPrimaryBg),
              label: Text(
                context.tr('chess_grid_action_add_building', fallback: 'Добавить корпус'),
                style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 13, color: colors.buttonPrimaryBg),
              ),
            ),
          ],
        ),
        if (_existingBuildings.isEmpty && _buildings.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.tr('chess_grid_add_at_least_one_building', fallback: 'Добавьте хотя бы один корпус'),
              style: TextStyle(fontFamily: 'Golos', fontSize: 13, color: colors.error),
            ),
          ),
        for (final building in _existingBuildings) ...[
          _existingBuildingCard(colors, building),
          const SizedBox(height: 10),
        ],
        for (var i = 0; i < _buildings.length; i++) ...[
          _buildingCard(colors, _buildings[i], _existingBuildings.length + i + 1),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _existingBuildingCard(dynamic colors, Building building) {
    final access = ChessGridController.instance.access;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  building.name,
                  style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  context.trArgs('chess_grid_building_entrances_floors', fallback: 'Подъездов: {entrances} · Этажей: {floors}', args: {'entrances': building.entranceCount, 'floors': building.floorCount}),
                  style: TextStyle(fontFamily: 'Gilroy', fontSize: 13, fontWeight: FontWeight.w500, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          if (access.canEditBuilding)
            IconButton(
              onPressed: _isSaving ? null : () => _editExistingBuilding(building),
              icon: Icon(Icons.edit_outlined, color: colors.iconSecondary, size: 20),
              visualDensity: VisualDensity.compact,
            ),
          if (access.canRemoveBuilding)
            IconButton(
              onPressed: _isSaving ? null : () => _deleteExistingBuilding(building),
              icon: Icon(Icons.delete_outline_rounded, color: colors.error, size: 20),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Future<void> _editExistingBuilding(Building building) async {
    await BuildingFormSheet.show(
      context: context,
      existingBuilding: building,
      residentialComplexId: widget.complex?.id,
    );
    final complexId = widget.complex?.id;
    if (complexId != null) await _loadExistingBuildings(complexId);
  }

  Future<void> _deleteExistingBuilding(Building building) async {
    final confirmed = await showChessDeleteDialog(
      context,
      title: context.tr('chess_grid_delete_building', fallback: 'Удалить корпус'),
      message: context.tr('chess_grid_delete_building_confirm', fallback: 'Вы уверены, что хотите удалить этот корпус?'),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await ChessGridController.instance.deleteBuilding(building);
      if (!mounted) return;
      setState(() {
        _existingBuildings.removeWhere((item) => item.id == building.id || item.key == building.key);
        _isSaving = false;
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_building_deleted', fallback: 'Корпус удалён'),
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showCustomSnackBar(
        context: context,
        message: chessErrorText(context, e),
        isSuccess: false,
      );
    }
  }

  Widget _buildingCard(dynamic colors, _BuildingDraft building, int index) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.trArgs('chess_grid_building_n', fallback: 'Корпус {n}', args: {'n': index}),
                  style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary),
                ),
              ),
              IconButton(
                onPressed: _isSaving ? null : () => _removeBuilding(building),
                icon: Icon(Icons.delete_outline_rounded, color: colors.error, size: 20),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          RequiredFieldSlot(
            invalid: _missingFields.contains('building_${building.id}_name'),
            focus: _firstMissingField == 'building_${building.id}_name',
            pulse: _fieldErrorPulse,
            message: context.tr('chess_grid_enter_building_name', fallback: 'Укажите название корпуса'),
            child: CustomTextField(
              controller: building.name,
              label: '${context.tr('chess_grid_building_name', fallback: 'Название корпуса')} *',
              hintText: context.tr('chess_grid_enter_name', fallback: 'Введите название'),
              hasError: _missingFields.contains('building_${building.id}_name'),
            ),
          ),
          const SizedBox(height: 10),
          RequiredFieldSlot(
            invalid: _missingFields.contains('building_${building.id}_entrances'),
            focus: _firstMissingField == 'building_${building.id}_entrances',
            pulse: _fieldErrorPulse,
            message: context.tr('chess_grid_enter_count', fallback: 'Укажите количество'),
            child: CustomTextField(
              controller: building.entrances,
              label: '${context.tr('chess_grid_entrances_count', fallback: 'Количество подъездов')} *',
              hintText: context.tr('chess_grid_enter_count', fallback: 'Укажите количество'),
              keyboardType: TextInputType.number,
              hasError: _missingFields.contains('building_${building.id}_entrances'),
            ),
          ),
          const SizedBox(height: 10),
          RequiredFieldSlot(
            invalid: _missingFields.contains('building_${building.id}_floors'),
            focus: _firstMissingField == 'building_${building.id}_floors',
            pulse: _fieldErrorPulse,
            message: context.tr('chess_grid_enter_count', fallback: 'Укажите количество'),
            child: CustomTextField(
              controller: building.floors,
              label: '${context.tr('chess_grid_floors_count', fallback: 'Количество этажей')} *',
              hintText: context.tr('chess_grid_enter_count', fallback: 'Укажите количество'),
              keyboardType: TextInputType.number,
              hasError: _missingFields.contains('building_${building.id}_floors'),
            ),
          ),
        ],
      ),
    );
  }

  /// Координата из поля или null; 0 считается «не задано».
  static double? _parsedCoordinate(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null || value == 0) return null;
    return value;
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();

    final missing = <String>[];
    if (name.isEmpty) missing.add('name');
    if (address.isEmpty) missing.add('address');
    if (_existingBuildings.isEmpty && _buildings.isEmpty) missing.add('buildings');
    for (final building in _buildings) {
        if (building.name.text.trim().isEmpty) missing.add('building_${building.id}_name');
        final entrances = int.tryParse(building.entrances.text.trim()) ?? 0;
        final floors = int.tryParse(building.floors.text.trim()) ?? 0;
        if (entrances <= 0) missing.add('building_${building.id}_entrances');
        if (floors <= 0) missing.add('building_${building.id}_floors');
    }

    final scheduleError = validateScheduleDays(context, _scheduleDays);
    if (missing.isEmpty && scheduleError != null) {
      showCustomSnackBar(context: context, message: scheduleError, isSuccess: false);
      return;
    }

    if (missing.isNotEmpty) {
      setState(() {
        _missingFields = missing.toSet();
        _firstMissingField = missing.first;
        _fieldErrorPulse++;
      });
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_fill_required', fallback: 'Заполните обязательные поля'),
        isSuccess: false,
      );
      return;
    }

    if (_missingFields.isNotEmpty) {
      setState(() {
        _missingFields = {};
        _firstMissingField = null;
      });
    }

    final buildingCount = int.tryParse(_buildingCountController.text) ?? 1;

    final startTime = _formatClock(_startTime);
    final endTime = _formatClock(_endTime);
    final rawHours = _workingHoursSummary.isNotEmpty
        ? _workingHoursSummary
        : '$startTime – $endTime';

    final lat = _parsedCoordinate(_latController.text);
    final lng = _parsedCoordinate(_lngController.text);

    final localPhone = _salesPhoneController.text.trim();
    final dial = _selectedCountry?.dialCode ?? '';
    final rawPhone = _formattedPhone.isNotEmpty
        ? _formattedPhone
        : (dial.isNotEmpty && localPhone.isNotEmpty
            ? '$dial$localPhone'
            : localPhone);
    // Один код страны («+992») — это пустой телефон, не сохраняем его.
    final phoneDigits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final dialDigits = dial.replaceAll(RegExp(r'\D'), '');
    final phoneToSave = phoneDigits.length > dialDigits.length ? rawPhone : '';

    setState(() => _isSaving = true);

    try {
      final newBuildings = [
        for (final building in _buildings)
          (
            name: building.name.text.trim(),
            entrances: int.parse(building.entrances.text.trim()),
            floors: int.parse(building.floors.text.trim()),
          ),
      ];
      if (_isEdit) {
        final warning = await ChessGridController.instance.editComplex(
          id: widget.complex!.id,
          name: name,
          address: address,
          buildingCount: _existingBuildings.length + newBuildings.length,
          salesAddress: _salesAddressController.text.trim(),
          phone: phoneToSave,
          email: _salesEmailController.text.trim(),
          workingHours: rawHours,
          startTime: startTime,
          endTime: endTime,
          lat: lat,
          lng: lng,
          photos: _photos,
          buildings: newBuildings,
        );

        if (mounted) {
          Navigator.pop(context);
          showCustomSnackBar(
            context: context,
            message: warning ?? context.trArgs('chess_grid_complex_updated', fallback: 'Жилой комплекс «{name}» успешно обновлен!', args: {'name': name}),
            isSuccess: warning == null,
          );
        }
      } else {
        final warning = await ChessGridController.instance.addComplex(
          name: name,
          address: address,
          buildingCount: _buildings.isEmpty ? buildingCount : _buildings.length,
          salesAddress: _salesAddressController.text.trim(),
          phone: phoneToSave,
          email: _salesEmailController.text.trim(),
          workingHours: rawHours,
          startTime: startTime,
          endTime: endTime,
          lat: lat,
          lng: lng,
          photos: _photos,
          buildings: newBuildings,
        );

        if (mounted) {
          Navigator.pop(context);
          showCustomSnackBar(
            context: context,
            message: warning ?? context.trArgs('chess_grid_complex_created', fallback: 'Жилой комплекс «{name}» успешно создан!', args: {'name': name}),
            isSuccess: warning == null,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        showCustomSnackBar(
          context: context,
          message: context.trArgs('chess_grid_err_complex_save', fallback: 'Ошибка при сохранении ЖК: {error}', args: {'error': chessErrorText(context, e)}),
          isSuccess: false,
        );
      }
    }
  }

  String _formatClock(TimeOfDay? time) {
    if (time == null) return '';
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
