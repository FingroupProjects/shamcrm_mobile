import 'package:crm_task_manager/api/service/api_service.dart';

/// Права недвижимости. Шахматка и 3D открываются только по `apartment.read`.
/// Право на жилой комплекс само по себе сетку квартир не показывает.
class ChessGridAccess {
  const ChessGridAccess({
    required this.canReadApartment,
    required this.canCreateApartment,
    required this.canUpdateApartment,
    required this.canDeleteApartment,
    required this.canBookApartment,
    required this.canReadComplex,
    required this.canReadBuilding,
    required this.canCreateComplex,
    required this.canUpdateComplex,
    required this.canDeleteComplex,
    required this.canCreateBuilding,
    required this.canUpdateBuilding,
    required this.canDeleteBuilding,
    required this.canManageBookingSettings,
    required this.canReadContract,
    required this.canCreateContract,
    required this.canUpdateContract,
    required this.canUploadSignedContract,
    required this.canDeleteContract,
    required this.canManageContractSettings,
    required this.canViewDepartmentKpi,
    required this.canUpdateKpiPlan,
    this.canReadInstallments = false,
    this.canCreatePayment = false,
    this.canUpdatePayment = false,
    this.canDeletePayment = false,
    this.canConfirmPayment = false,
    this.canAccessOrders = false,
    this.canCreateOrder = false,
    this.canUpdateOrder = false,
  });

  final bool canReadApartment;
  final bool canCreateApartment;
  final bool canUpdateApartment;
  final bool canDeleteApartment;
  final bool canBookApartment;
  final bool canReadComplex;
  final bool canReadBuilding;
  final bool canCreateComplex;
  final bool canUpdateComplex;
  final bool canDeleteComplex;
  final bool canCreateBuilding;
  final bool canUpdateBuilding;
  final bool canDeleteBuilding;
  final bool canManageBookingSettings;
  final bool canReadContract;
  final bool canCreateContract;
  final bool canUpdateContract;
  final bool canUploadSignedContract;
  final bool canDeleteContract;
  final bool canManageContractSettings;
  final bool canViewDepartmentKpi;
  final bool canUpdateKpiPlan;

  /// installment.read — раздел «Платежи» (рассрочки и платежи) виден.
  final bool canReadInstallments;

  /// payment.create — кнопка добавления платежа.
  final bool canCreatePayment;

  /// payment.update — редактирование платежа.
  final bool canUpdatePayment;

  /// payment.delete — удаление (отмена) платежа.
  final bool canDeletePayment;

  /// payment.confirm — подтверждение (проведение) платежа.
  final bool canConfirmPayment;

  /// Вкладка «Сделки» — как раздел «Заказы»: любой доступ order.*.
  final bool canAccessOrders;

  /// order.create — создание сделки.
  final bool canCreateOrder;

  /// order.update — редактирование сделки (без него — только просмотр).
  final bool canUpdateOrder;

  static const modulePermissionKeys = <String>[
    'residential_complex.read',
    'residential_complex.create',
    'residential_complex.update',
    'residential_complex.delete',
    'building.read',
    'building.create',
    'building.update',
    'building.delete',
    'apartment.read',
    'apartment.create',
    'apartment.update',
    'apartment.delete',
    'apartment.book',
    'booking_setting.manage',
    // Права договоров, KPI и рассрочек бывают и без шахматки,
    // поэтому по ним вкладку в меню не показываем.
    // 'contract.read',
    // 'contract.create',
    // 'contract.update',
    // 'contract.upload_signed',
    // 'contract.delete',
    // 'contract.manage_settings',
    // 'kpi.view.department',
    // 'kpi.plan.update',
    // 'installment.read',
  ];

  static const none = ChessGridAccess(
    canReadApartment: false,
    canCreateApartment: false,
    canUpdateApartment: false,
    canDeleteApartment: false,
    canBookApartment: false,
    canReadComplex: false,
    canReadBuilding: false,
    canCreateComplex: false,
    canUpdateComplex: false,
    canDeleteComplex: false,
    canCreateBuilding: false,
    canUpdateBuilding: false,
    canDeleteBuilding: false,
    canManageBookingSettings: false,
    canReadContract: false,
    canCreateContract: false,
    canUpdateContract: false,
    canUploadSignedContract: false,
    canDeleteContract: false,
    canManageContractSettings: false,
    canViewDepartmentKpi: false,
    canUpdateKpiPlan: false,
  );

  bool get canManageApartments =>
      canCreateApartment || canUpdateApartment || canDeleteApartment;

  bool get canViewChess => canReadApartment;

  bool get canOpenBuildings =>
      canReadBuilding || canCreateBuilding || canUpdateBuilding || canDeleteBuilding;

  bool get canOpenApartmentAdmin => canReadApartment || canManageApartments;

  bool get canOpenAdmin =>
      canReadComplex ||
      canCreateComplex ||
      canUpdateComplex ||
      canDeleteComplex ||
      canOpenBuildings ||
      canOpenApartmentAdmin;

  bool get canEditComplex => canUpdateComplex;

  bool get canRemoveComplex => canDeleteComplex;

  bool get canEditBuilding => canUpdateBuilding;

  bool get canRemoveBuilding => canDeleteBuilding;

  static Future<bool> _allow(ApiService api, String permission) {
    return api.hasPermission(permission);
  }

  static Future<ChessGridAccess> load(ApiService api) async {
    final permissions = await api.getPermissions();
    return ChessGridAccess(
      canReadApartment: await _allow(api, 'apartment.read'),
      canCreateApartment: await _allow(api, 'apartment.create'),
      canUpdateApartment: await _allow(api, 'apartment.update'),
      canDeleteApartment: await _allow(api, 'apartment.delete'),
      canBookApartment: await _allow(api, 'apartment.book'),
      canReadComplex: await _allow(api, 'residential_complex.read'),
      canReadBuilding: await _allow(api, 'building.read'),
      canCreateComplex: await _allow(api, 'residential_complex.create'),
      canUpdateComplex: await _allow(api, 'residential_complex.update'),
      canDeleteComplex: await _allow(api, 'residential_complex.delete'),
      canCreateBuilding: await _allow(api, 'building.create'),
      canUpdateBuilding: await _allow(api, 'building.update'),
      canDeleteBuilding: await _allow(api, 'building.delete'),
      canManageBookingSettings: await _allow(api, 'booking_setting.manage'),
      canReadContract: await _allow(api, 'contract.read'),
      canCreateContract: await _allow(api, 'contract.create'),
      canUpdateContract: await _allow(api, 'contract.update'),
      canUploadSignedContract: await _allow(api, 'contract.upload_signed'),
      canDeleteContract: await _allow(api, 'contract.delete'),
      canManageContractSettings: await _allow(api, 'contract.manage_settings'),
      canViewDepartmentKpi: await _allow(api, 'kpi.view.department'),
      canUpdateKpiPlan: await _allow(api, 'kpi.plan.update'),
      canReadInstallments: await _allow(api, 'installment.read'),
      canCreatePayment: await _allow(api, 'payment.create'),
      canUpdatePayment: await _allow(api, 'payment.update'),
      canDeletePayment: await _allow(api, 'payment.delete'),
      canConfirmPayment: await _allow(api, 'payment.confirm'),
      canAccessOrders: permissions.any((p) => p.startsWith('order.')),
      canCreateOrder: permissions.contains('order.create'),
      canUpdateOrder: permissions.contains('order.update'),
    );
  }
}
