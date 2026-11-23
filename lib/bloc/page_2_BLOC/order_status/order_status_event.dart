import 'package:crm_task_manager/models/common/file_helper.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';

abstract class OrderEvent {}

class FetchOrderStatuses extends OrderEvent {
  final bool forceRefresh;
  final bool resetChessFilters;

  FetchOrderStatuses({
    this.forceRefresh = false,
    this.resetChessFilters = false,
  });
}

class FetchOrderStatusesWithFilters extends OrderEvent {
  final List<String>? managerIds;
  final List<String>? regionsIds;
  final List<String>? leadIds;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String? status;
  final String? paymentMethod;
  final String? deliveryType;
  final List<int>? reasonForRefusalIds;
  final Map<String, List<String>>? customFieldFilters;
  final Map<String, dynamic>? chessFilters;
  final bool replaceChessFilters;

  FetchOrderStatusesWithFilters({
    this.managerIds,
    this.regionsIds,
    this.leadIds,
    this.fromDate,
    this.toDate,
    this.status,
    this.paymentMethod,
    this.deliveryType,
    this.reasonForRefusalIds,
    this.customFieldFilters,
    this.chessFilters,
    this.replaceChessFilters = false,
  });
}

class FetchOrders extends OrderEvent {
  final int? statusId;
  final int page;
  final int perPage;
  final String? query;
  final bool forceRefresh;
  final List<String>? managerIds;
  final List<String>? regionsIds;
  final List<String>? leadIds;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String? status;
  final String? paymentMethod;
  final String? deliveryType;
  final List<int>? reasonForRefusalIds;
  final Map<String, List<String>>? customFieldFilters;

  FetchOrders({
    this.statusId,
    this.page = 1,
    this.perPage = 20,
    this.query,
    this.forceRefresh = false,
    this.managerIds,
    this.regionsIds,
    this.leadIds,
    this.fromDate,
    this.toDate,
    this.status,
    this.paymentMethod,
    this.deliveryType,
    this.reasonForRefusalIds,
    this.customFieldFilters,
  });
}

class FetchMoreOrders extends OrderEvent {
  final int? statusId;
  final int page;
  final int perPage;
  final String? query;

  FetchMoreOrders({
    this.statusId,
    this.page = 1,
    this.perPage = 20,
    this.query,
  });
}

class FetchOrderDetails extends OrderEvent {
  final int orderId;

  FetchOrderDetails(this.orderId);
}

class CreateOrder extends OrderEvent {
  final String phone;
  final int? leadId;
  final int? dealId;
  final bool delivery;
  final String? deliveryAddress;
  final int? deliveryAddressId;
  final List<Map<String, dynamic>> goods;
  final int organizationId;
  final int statusId;
  final int? branchId;
  final String? commentToCourier;
  final int? managerId; // Новое поле
  final int? integrationId;
  final String? paymentType;
  final double sum;
  final List<Map<String, dynamic>>? customFields;
  final List<Map<String, int>>? directoryValues;
  final List<FileHelper>? files;
  final Map<String, dynamic>? extraFields;

  CreateOrder({
    required this.phone,
    this.leadId,
    this.dealId,
    required this.delivery,
    this.deliveryAddress,
    this.deliveryAddressId,
    required this.goods,
    required this.organizationId,
    required this.statusId,
    this.branchId,
    this.commentToCourier,
    this.managerId, // Добавляем в конструктор
    this.integrationId,
    this.paymentType,
    required this.sum,
    this.customFields,
    this.directoryValues,
    this.files,
    this.extraFields,
  });
}

class UpdateOrder extends OrderEvent {
  final int orderId;
  final String phone;
  final int? leadId;
  final int? dealId;
  final bool delivery;
  final String? deliveryAddress;
  final int? deliveryAddressId;
  final List<Map<String, dynamic>> goods;
  final int organizationId;
  final int? branchId;
  final String? commentToCourier;
  final int? managerId; // Новое поле
  final int? integrationId;
  final int? statusId; // Добавлено для обновления списка
  final String? paymentType;
  final double sum;
  final List<Map<String, dynamic>>? customFields;
  final List<Map<String, int>>? directoryValues;
  final List<String>? filePaths;
  final List<OrderFile>? existingFiles;

  UpdateOrder({
    required this.orderId,
    required this.phone,
    this.leadId,
    this.dealId,
    required this.delivery,
    this.deliveryAddress,
    this.deliveryAddressId,
    required this.goods,
    required this.organizationId,
    this.branchId,
    this.commentToCourier,
    this.managerId,
    this.integrationId,
    this.statusId,
    this.paymentType,
    required this.sum,
    this.customFields,
    this.directoryValues,
    this.filePaths,
    this.existingFiles,
  });
}

class DeleteOrder extends OrderEvent {
  final int orderId;
  final int? organizationId;

  DeleteOrder({
    required this.orderId,
    this.organizationId,
  });
}

class ChangeOrderStatus extends OrderEvent {
  final int orderId;
  final int statusId;
  final int? organizationId;
  final int? reasonForRefusalId;
  final String? reasonForRefusal;

  ChangeOrderStatus({
    required this.orderId,
    required this.statusId,
    this.organizationId,
    this.reasonForRefusalId,
    this.reasonForRefusal,
  });
}

class CreateOrderStatus extends OrderEvent {
  final String title;
  final String notificationMessage;
  final bool isSuccess;
  final bool isFailed;
  final bool? isBooked;
  final bool? isReserved;

  CreateOrderStatus({
    required this.title,
    required this.notificationMessage,
    required this.isSuccess,
    required this.isFailed,
    this.isBooked,
    this.isReserved,
  });
}

class UpdateOrderStatus extends OrderEvent {
  final int statusId;
  final String title;
  final String notificationMessage;
  final bool isSuccess;
  final bool isFailed;
  final bool? isBooked;
  final bool? isReserved;

  UpdateOrderStatus({
    required this.statusId,
    required this.title,
    required this.notificationMessage,
    required this.isSuccess,
    required this.isFailed,
    this.isBooked,
    this.isReserved,
  });
}

class DeleteOrderStatus extends OrderEvent {
  final int statusId;

  DeleteOrderStatus({required this.statusId});
}

class AddMiniAppAddress extends OrderEvent {
  final String address;
  final int? leadId;
  final int? dealId;

  AddMiniAppAddress({
    required this.address,
    this.leadId,
    this.dealId,
  });
}
