// models/order_model.dart
import 'package:flutter/material.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';

class OrderModel {
  final String id;
  final DateTime date;
  final String clientName;
  final String managerName;
  final List<OrderItem> items;
  final double totalAmount;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final DeliveryMethod deliveryMethod;
  final String? deliveryAddress;
  final String? clientComment;

  OrderModel({
    required this.id,
    required this.date,
    required this.clientName,
    required this.managerName,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.paymentMethod,
    required this.deliveryMethod,
    this.deliveryAddress,
    this.clientComment,
  });
}

class OrderItem {
  final String name;
  final int quantity;
  final double price;

  OrderItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  double get total => quantity * price;
}

enum OrderStatus {
  new_,
  awaitingPayment,
  paid,
  processing,
  shipped,
  completed,
  canceled
}

enum PaymentMethod {
  cash,
  online,
  card,
  other
}

enum DeliveryMethod {
  pickup,
  courier,
  post,
  other
}

extension OrderStatusExtension on OrderStatus {
  String get name {
    switch (this) {
      case OrderStatus.new_:
        return chessTr('new', 'Новый');
      case OrderStatus.awaitingPayment:
        return chessTr('status_order_type_awaiting_payment', 'Ожидает оплаты');
      case OrderStatus.paid:
        return chessTr('paid', 'Оплачен');
      case OrderStatus.processing:
        return chessTr('status_order_type_processing', 'В обработке');
      case OrderStatus.shipped:
        return chessTr('status_order_type_shipped', 'Отправлен');
      case OrderStatus.completed:
        return chessTr('status_order_type_completed', 'Завершен');
      case OrderStatus.canceled:
        return chessTr('status_order_type_canceled', 'Отменен');
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.new_:
        return Colors.blue;
      case OrderStatus.awaitingPayment:
        return Colors.orange;
      case OrderStatus.paid:
        return Colors.green;
      case OrderStatus.processing:
        return Colors.purple;
      case OrderStatus.shipped:
        return Colors.teal;
      case OrderStatus.completed:
        return Colors.green.shade800;
      case OrderStatus.canceled:
        return Colors.red;
    }
  }
}