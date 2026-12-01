import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/country_data_list.dart';
import 'package:crm_task_manager/custom_widget/custom_phone_number_input.dart';
import 'package:crm_task_manager/custom_widget/custom_textfield.dart';
import 'package:crm_task_manager/screens/chess_grid/controllers/chess_grid_controller.dart';
import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/apartment_form_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/building_form_sheet.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/chess_delete_dialog.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/work_schedule_selector.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';

class ChessGridAdminView extends StatefulWidget {
  final ChessGridController controller;

  const ChessGridAdminView({super.key, required this.controller});

  @override
  State<ChessGridAdminView> createState() => _ChessGridAdminViewState();
}

class _ChessGridAdminViewState extends State<ChessGridAdminView> {
  int _selectedSubTab = 0; // 0=ЖК, 1=Дома, 2=Объекты

  // Complex Form Controllers
  late TextEditingController _complexNameController;
  late TextEditingController _complexAddrController;
  late TextEditingController _complexLatController;
  late TextEditingController _complexLngController;
  late TextEditingController _salesAddrController;
  late TextEditingController _salesMailController;
  late TextEditingController _salesPhoneController;
  Country? _selectedSalesCountry;
  late TextEditingController _salesHoursController;
  String _formattedSalesPhone = '';
  int? _boundComplexId;
  bool _isSavingComplex = false;

  // Nomenclature filter
  String _nomType = 'all'; // all, flat, park
  final _nomSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final c = widget.controller.complex;
    _complexNameController = TextEditingController();
    _complexAddrController = TextEditingController();
    _complexLatController = TextEditingController();
    _complexLngController = TextEditingController();
    _salesAddrController = TextEditingController();
    _salesMailController = TextEditingController();
    _salesPhoneController = TextEditingController();
    _salesHoursController = TextEditingController();
    _applyComplex(c);
    widget.controller.addListener(_onControllerChanged);
  }

  void _applyComplex(ResidentialComplex c) {
    _boundComplexId = c.id;
    _complexNameController.text = c.name;
    _complexAddrController.text = c.address;
    _complexLatController.text = '${c.lat}';
    _complexLngController.text = '${c.lng}';
    _salesAddrController.text = c.salesOffice.address;
    _salesMailController.text = c.salesOffice.email;
    final parsedPhone = parsePhoneCountryAndNumber(c.salesOffice.phone);
    _selectedSalesCountry = parsedPhone.country;
    _salesPhoneController.text = parsedPhone.localNumber;
    _formattedSalesPhone = c.salesOffice.phone;
    _salesHoursController.text = ResidentialComplex.formatScheduleString(c.salesOffice.workingHours);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final current = widget.controller.complex;
    if (current.id == _boundComplexId) return;
    _applyComplex(current);
    setState(() {});
  }

  @override
  void dispose() {
    _complexNameController.dispose();
    _complexAddrController.dispose();
    _complexLatController.dispose();
    _complexLngController.dispose();
    _salesAddrController.dispose();
    _salesMailController.dispose();
    _salesPhoneController.dispose();
    _salesHoursController.dispose();
    _nomSearchController.dispose();
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return Column(
      children: [
        // Sub-tabs bar: [ ЖК ] [ Дома ] [ Объекты ]
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              _buildSubTab(0, 'Комплекс'),
              if (widget.controller.access.canOpenBuildings) ...[
                const SizedBox(width: 6),
                _buildSubTab(1, 'Дома'),
              ],
              if (widget.controller.access.canOpenApartmentAdmin) ...[
                const SizedBox(width: 6),
                _buildSubTab(2, 'Объекты'),
              ],
            ],
          ),
        ),

        // Sub-tab content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
            child: _buildSubTabContent(context),
          ),
        ),
      ],
    );
  }

  Widget _buildSubTab(int index, String label) {
    final colors = context.appColors;
    final isSelected = _selectedSubTab == index;

    return Expanded(
      flex: isSelected ? 3 : 2,
      child: GestureDetector(
        onTap: () => setState(() => _selectedSubTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 34,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? colors.buttonPrimaryBg : colors.surfacePrimary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? colors.buttonPrimaryBg : colors.borderSubtle,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12.5,
                color: isSelected ? colors.buttonPrimaryFg : colors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubTabContent(BuildContext context) {
    final access = widget.controller.access;
    switch (_selectedSubTab) {
      case 1:
        return access.canOpenBuildings
            ? _buildBuildingsTab(context)
            : _buildComplexTab(context);
      case 2:
        return access.canOpenApartmentAdmin
            ? _buildNomenclatureTab(context)
            : _buildComplexTab(context);
      case 0:
      default:
        return _buildComplexTab(context);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 1: RESIDENTIAL COMPLEX (ЖК)
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildComplexTab(BuildContext context) {
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCard(
          title: 'Параметры жилого комплекса (ЖК)',
          child: Column(
            children: [
              _buildTextField(_complexNameController, 'Название ЖК *'),
              const SizedBox(height: 10),
              _buildTextField(_complexAddrController, 'Адрес ЖК *'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(_complexLatController, 'Широта', keyboardType: TextInputType.number),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildTextField(_complexLngController, 'Долгота', keyboardType: TextInputType.number),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Блок: Отдел продаж',
                style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 13, color: colors.textPrimary),
              ),
              const SizedBox(height: 8),
              _buildTextField(_salesAddrController, 'Адрес офиса'),
              const SizedBox(height: 10),
              _buildTextField(_salesMailController, 'Email'),
              const SizedBox(height: 10),
              CustomPhoneNumberInput(
                controller: _salesPhoneController,
                label: 'Телефон',
                initialCountry: _selectedSalesCountry,
                onInputChanged: (value) => _formattedSalesPhone = value,
              ),
              const SizedBox(height: 10),
              _buildWorkingHoursField(context),
              if (widget.controller.access.canEditComplex) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _isSavingComplex ? null : _saveComplex,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.buttonPrimaryBg,
                      foregroundColor: colors.buttonPrimaryFg,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isSavingComplex
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(colors.buttonPrimaryFg),
                            ),
                          )
                        : Text(
                            context.tr('chess_grid_save_changes_btn', fallback: 'Сохранить изменения'),
                            style: const TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                  ),
                ),
              ],
              if (widget.controller.access.canRemoveComplex) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _isSavingComplex ? null : _deleteComplex,
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: colors.error),
                    label: Text(
                      context.tr('chess_grid_delete_complex', fallback: 'Удалить ЖК'),
                      style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 14, color: colors.error),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colors.error.withValues(alpha: 0.45)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 2: BUILDINGS (ДОМА)
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildBuildingsTab(BuildContext context) {
    final colors = context.appColors;
    final controller = widget.controller;
    final buildings = controller.complex.buildings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Список корпусов (${buildings.length})',
              style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 15, color: colors.textPrimary),
            ),
            if (controller.access.canCreateBuilding)
              ElevatedButton.icon(
                onPressed: () => BuildingFormSheet.show(context: context),
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.tr('chess_grid_action_add_building', fallback: 'Добавить корпус')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.buttonPrimaryBg,
                  foregroundColor: colors.buttonPrimaryFg,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        for (final b in buildings) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfacePrimary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.buttonPrimaryBg.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.domain_rounded, color: colors.buttonPrimaryBg, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.name,
                        style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 15, color: colors.textPrimary),
                      ),
                      Text(
                        '${b.entranceCount} подъезда · ${b.floorCount} этажей · ${b.apartsPerFloor} кв. на этаже',
                        style: TextStyle(fontFamily: 'Golos', fontSize: 12, color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (controller.access.canEditBuilding)
                  IconButton(
                    onPressed: () => BuildingFormSheet.show(
                      context: context,
                      existingBuilding: b,
                      residentialComplexId: controller.complex.id,
                    ),
                    icon: Icon(Icons.edit_outlined, size: 18, color: colors.iconSecondary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                if (controller.access.canRemoveBuilding)
                  IconButton(
                    onPressed: () => _deleteBuilding(b),
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: colors.error),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildObjectTypeSwitch(BuildContext context) {
    final colors = context.appColors;
    const options = <(String, String)>[
      ('all', 'Все'),
      ('flat', 'Квартиры'),
      ('park', 'Парковки'),
    ];

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              flex: _nomType == option.$1 ? 3 : 2,
              child: GestureDetector(
                onTap: () => setState(() => _nomType = option.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: _nomType == option.$1 ? colors.buttonPrimaryBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      option.$2,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontWeight: _nomType == option.$1 ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 12.5,
                        color: _nomType == option.$1 ? colors.buttonPrimaryFg : colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 3: OBJECTS (ОБЪЕКТЫ)
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildNomenclatureTab(BuildContext context) {
    final colors = context.appColors;
    final controller = widget.controller;

    final query = _nomSearchController.text.trim().toLowerCase();

    final flatItems = controller.apartments.where((a) {
      if (_nomType == 'park') return false;
      if (query.isNotEmpty && !a.number.toLowerCase().contains(query)) return false;
      return true;
    }).toList();

    final parkItems = controller.parkingSpots.where((p) {
      if (_nomType == 'flat') return false;
      if (query.isNotEmpty && !p.number.toLowerCase().contains(query)) return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top filter bar
        _buildObjectTypeSwitch(context),
        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nomSearchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Поиск',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  filled: true,
                  fillColor: colors.surfacePrimary,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            if (controller.access.canCreateApartment) ...[
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => ApartmentFormSheet.show(context: context, isParkingMode: _nomType == 'park'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.buttonPrimaryBg,
                foregroundColor: colors.buttonPrimaryFg,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Icon(Icons.add, size: 20),
            ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // List of items
        for (final a in flatItems) ...[
          _buildNomRow(
            context,
            title: 'Квартира № ${a.number}',
            subtitle: '${a.buildingName}, ${a.floor} эт., ${a.rooms}к, ${a.totalArea} м²',
            price: a.totalPrice.toStringAsFixed(0),
            status: a.status,
            onEdit: controller.access.canUpdateApartment
                ? () => ApartmentFormSheet.show(context: context, existingApartment: a)
                : null,
            onDelete: controller.access.canDeleteApartment
                ? () {
                    final ok = controller.deleteApartment(a.id);
                    if (ok) {
                      showCustomSnackBar(context: context, message: 'Квартира удалена', isSuccess: true);
                    } else {
                      showCustomSnackBar(context: context, message: 'Нельзя удалить: есть активная сделка', isSuccess: false);
                    }
                  }
                : null,
          ),
        ],

        for (final p in parkItems) ...[
          _buildNomRow(
            context,
            title: 'Место ${p.number}',
            subtitle: '${p.type} парковка · Корпус ${p.buildingKey} · ${p.area} м²',
            price: p.price.toStringAsFixed(0),
            status: p.status,
            onEdit: controller.access.canUpdateApartment
                ? () => ApartmentFormSheet.show(context: context, existingParking: p)
                : null,
            onDelete: controller.access.canDeleteApartment
                ? () {
                    final ok = controller.deleteParkingSpot(p.id);
                    if (ok) {
                      showCustomSnackBar(context: context, message: 'Парковка удалена', isSuccess: true);
                    } else {
                      showCustomSnackBar(context: context, message: 'Нельзя удалить: есть активная сделка', isSuccess: false);
                    }
                  }
                : null,
          ),
        ],
      ],
    );
  }

  Widget _buildNomRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String price,
    required ApartmentStatus status,
    required VoidCallback? onEdit,
    required VoidCallback? onDelete,
  }) {
    final colors = context.appColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: status.color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 13.5, color: colors.textPrimary),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontFamily: 'Golos', fontSize: 11.5, color: colors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Сумма  ',
                        style: TextStyle(fontFamily: 'Golos', fontSize: 11.5, color: colors.textSecondary),
                      ),
                      TextSpan(
                        text: price,
                        style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 13, color: colors.buttonPrimaryBg),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onEdit != null)
          IconButton(
            icon: Icon(Icons.edit_outlined, size: 18, color: colors.iconSecondary),
            onPressed: onEdit,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          if (onDelete != null) ...[
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.delete_outline, size: 18, color: colors.error),
            onPressed: onDelete,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          ],
        ],
      ),
    );
  }

  Future<void> _saveComplex() async {
    final name = _complexNameController.text.trim();
    final address = _complexAddrController.text.trim();
    if (name.isEmpty || address.isEmpty) {
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_fill_required', fallback: 'Заполните обязательные поля'),
        isSuccess: false,
      );
      return;
    }

    final current = widget.controller.complex;
    final times = RegExp(r'(\d{1,2}:\d{2})')
        .allMatches(_salesHoursController.text)
        .map((match) => match.group(1)!)
        .toList();
    final start = times.isNotEmpty ? times.first : (current.startTime ?? '09:00');
    final end = times.length > 1 ? times.last : (current.endTime ?? '18:00');
    final localPhone = _salesPhoneController.text.trim();
    final dial = _selectedSalesCountry?.dialCode ?? '';
    final phone = _formattedSalesPhone.isNotEmpty
        ? _formattedSalesPhone
        : (dial.isNotEmpty && localPhone.isNotEmpty ? '$dial$localPhone' : localPhone);

    setState(() => _isSavingComplex = true);
    try {
      await widget.controller.editComplex(
        id: current.id,
        name: name,
        address: address,
        buildingCount: current.buildings.isNotEmpty ? current.buildings.length : current.buildingCount,
        salesAddress: _salesAddrController.text.trim(),
        phone: phone,
        email: _salesMailController.text.trim(),
        workingHours: _salesHoursController.text.trim(),
        startTime: start,
        endTime: end,
        lat: double.tryParse(_complexLatController.text.trim()),
        lng: double.tryParse(_complexLngController.text.trim()),
      );
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_complex_saved', fallback: 'ЖК сохранён'),
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _isSavingComplex = false);
    }
  }

  Future<void> _deleteComplex() async {
    final current = widget.controller.complex;
    final confirmed = await showChessDeleteDialog(
      context,
      title: context.tr('chess_grid_delete_complex', fallback: 'Удалить ЖК'),
      message: 'Вы уверены, что хотите удалить этот ЖК?',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSavingComplex = true);
    try {
      await widget.controller.deleteComplex(current.id);
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_complex_deleted', fallback: 'ЖК удалён'),
        isSuccess: true,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingComplex = false);
      showCustomSnackBar(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Future<void> _deleteBuilding(Building building) async {
    final confirmed = await showChessDeleteDialog(
      context,
      title: context.tr('chess_grid_delete_building', fallback: 'Удалить корпус'),
      message: 'Вы уверены, что хотите удалить этот корпус?',
    );
    if (!confirmed || !mounted) return;

    try {
      await widget.controller.deleteBuilding(building);
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: context.tr('chess_grid_building_deleted', fallback: 'Корпус удалён'),
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    }
  }

  Widget _buildCard({required String title, required Widget child}) {
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildWorkingHoursField(BuildContext context) {
    final colors = context.appColors;
    return CustomTextField(
      controller: _salesHoursController,
      label: 'Режим работы',
      hintText: 'Например: Пн–Пт: 09:00 – 18:00',
      suffixIcon: IconButton(
        icon: Icon(Icons.edit_calendar_rounded, color: colors.buttonPrimaryBg, size: 20),
        tooltip: 'Настроить режим работы',
        onPressed: () async {
          final res = await WorkScheduleSelector.showPickerBottomSheet(
            context: context,
            currentSchedule: _salesHoursController.text.trim(),
          );
          if (res != null && res.isNotEmpty) {
            setState(() {
              _salesHoursController.text = res;
            });
          }
        },
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, {TextInputType? keyboardType}) {
    return CustomTextField(
      controller: controller,
      label: label,
      hintText: 'Введите ${label.toLowerCase()}',
      keyboardType: keyboardType ?? TextInputType.text,
    );
  }
}
