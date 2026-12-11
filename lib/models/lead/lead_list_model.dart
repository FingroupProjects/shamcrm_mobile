import 'dart:convert';

import 'package:crm_task_manager/utils/safe_converters.dart';

class LeadData {
  final int id;
  final String name;
  final int? managerId;
  final num? debt; // ← Добавляем поле долга
  final String? phone; // ← Добавляем поле телефон
  final int? currencyId;
  final LeadListCurrency? currency;

  LeadData({
    required this.id,
    required this.name,
    this.managerId,
    this.debt, // ← Добавляем в конструктор
    this.phone, // ← Добавляем в конструктор
    this.currencyId,
    this.currency,
  });

  factory LeadData.fromJson(Map<String, dynamic> json) => LeadData(
        id: json["id"],
        name: json['name'] is String ? json['name'] : 'Без имени',
        managerId: _managerIdFromJson(json),
        debt: SafeConverters.toNumOrNull(json['debt']),
        phone: _phoneFromJson(json),
        currencyId: SafeConverters.toIntOrNull(json['currency_id']),
        currency: json['currency'] != null
            ? LeadListCurrency.fromJson(json['currency'])
            : null,
      );

  static int? _managerIdFromJson(Map<String, dynamic> json) {
    if (json['manager'] is Map) {
      final id = json['manager']['id'];
      if (id != null) return int.tryParse(id.toString());
    }
    if (json['manager_id'] != null) {
      return int.tryParse(json['manager_id'].toString());
    }
    if (json['manager'] is int) {
      return json['manager'] as int;
    }
    if (json['manager'] is String) {
      return int.tryParse(json['manager'] as String);
    }
    return null;
  }

  static String? _phoneFromJson(Map<String, dynamic> json) {
    final candidates = <dynamic>[
      json['phone'],
      json['telephone'],
      json['mobile'],
      json['phone_number'],
      json['wa_phone'],
    ];
    final contact = json['contact'];
    if (contact is Map) {
      candidates.addAll([
        contact['phone'],
        contact['telephone'],
        contact['mobile'],
      ]);
    }
    for (final raw in candidates) {
      if (raw == null) continue;
      final phone = raw.toString().trim();
      if (phone.isNotEmpty && phone.toLowerCase() != 'null') {
        return phone;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        "id": id,
        "name": name,
        "managerId": managerId,
        "debt": debt, // ← Добавляем в toJson
        "phone": phone, // ← Добавляем в toJson
        "currency_id": currencyId,
        "currency": currency?.toJson(),
      };

  @override
  String toString() {
    return 'LeadData{id: $id, name: $name, managerId: $managerId, debt: $debt, phone: $phone}';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeadData && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode ^ name.hashCode;
}

class LeadListCurrency {
  final int? id;
  final String? name;
  final int? digitalCode;
  final String? symbolCode;
  final int? organizationId;
  final String? createdAt;
  final String? updatedAt;

  LeadListCurrency({
    this.id,
    this.name,
    this.digitalCode,
    this.symbolCode,
    this.organizationId,
    this.createdAt,
    this.updatedAt,
  });

  factory LeadListCurrency.fromJson(Map<String, dynamic> json) {
    return LeadListCurrency(
      id: json['id'],
      name: json['name']?.toString(),
      digitalCode: json['digital_code'],
      symbolCode: json['symbol_code']?.toString(),
      organizationId: json['organization_id'],
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'digital_code': digitalCode,
      'symbol_code': symbolCode,
      'organization_id': organizationId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class Pagination {
  final int? total;
  final int? count;
  final int? perPage;
  final int? currentPage;
  final int? totalPages;

  Pagination({
    this.total,
    this.count,
    this.perPage,
    this.currentPage,
    this.totalPages,
  });

  factory Pagination.fromJson(Map<String, dynamic> json) => Pagination(
        total: json["total"],
        count: json["count"],
        perPage: json["per_page"],
        currentPage: json["current_page"],
        totalPages: json["total_pages"],
      );

  Map<String, dynamic> toJson() => {
        "total": total,
        "count": count,
        "per_page": perPage,
        "current_page": currentPage,
        "total_pages": totalPages,
      };

  @override
  String toString() {
    return 'Pagination{total: $total, count: $count, perPage: $perPage, currentPage: $currentPage, totalPages: $totalPages}';
  }
}

LeadsDataResponse leadsDataResponseFromJson(String str) =>
    LeadsDataResponse.fromJson(json.decode(str));

String leadsDataResponseToJson(LeadsDataResponse data) =>
    json.encode(data.toJson());

class LeadsDataResponse {
  List<LeadData>? result;
  dynamic errors;
  final Pagination? pagination;

  LeadsDataResponse({
    this.result,
    this.errors,
    this.pagination,
  });

  factory LeadsDataResponse.fromJson(Map<String, dynamic> json) {
    return LeadsDataResponse(
      result: json["result"] != null && json["result"]["data"] != null
          ? List<LeadData>.from(
              (json["result"]["data"] as List).map((x) => LeadData.fromJson(x)))
          : [],
      errors: json["errors"],
      pagination: json["result"] != null && json["result"]["pagination"] != null
          ? Pagination.fromJson(json["result"]["pagination"])
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        "result": result == null
            ? []
            : List<dynamic>.from(result!.map((x) => x.toJson())),
        "errors": errors,
        "pagination": pagination?.toJson(),
      };
}
