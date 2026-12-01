import 'package:crm_task_manager/screens/analytics/utils/safe_converters.dart';

enum RefusalEntityType { lead, deal, order }

extension RefusalEntityTypeApi on RefusalEntityType {
  String get apiValue {
    switch (this) {
      case RefusalEntityType.lead:
        return 'lead';
      case RefusalEntityType.deal:
        return 'deal';
      case RefusalEntityType.order:
        return 'order';
    }
  }
}

class RefusalReasonItem {
  const RefusalReasonItem({
    required this.reasonId,
    required this.text,
    required this.count,
    required this.percent,
  });

  final int? reasonId;
  final String text;
  final int count;
  final double percent;

  String get seriesKey => reasonId == null ? 'none' : '$reasonId';

  factory RefusalReasonItem.fromJson(Map<String, dynamic> json) {
    return RefusalReasonItem(
      reasonId: SafeConverters.toIntOrNull(json['reason_id']),
      text: SafeConverters.toSafeString(json['text']),
      count: SafeConverters.toInt(json['count']),
      percent: SafeConverters.toDouble(json['percent']),
    );
  }
}

class RefusalTrendPoint {
  const RefusalTrendPoint({
    required this.month,
    required this.reasonId,
    required this.count,
    required this.percent,
  });

  final String month;
  final int? reasonId;
  final int count;
  final double percent;

  String get seriesKey => reasonId == null ? 'none' : '$reasonId';

  factory RefusalTrendPoint.fromJson(Map<String, dynamic> json) {
    return RefusalTrendPoint(
      month: SafeConverters.toSafeString(json['month']),
      reasonId: SafeConverters.toIntOrNull(json['reason_id']),
      count: SafeConverters.toInt(json['count']),
      percent: SafeConverters.toDouble(json['percent']),
    );
  }
}

class RefusalReasonsResponse {
  const RefusalReasonsResponse({
    required this.enabled,
    required this.total,
    required this.reasons,
    required this.trend,
  });

  final bool enabled;
  final int total;
  final List<RefusalReasonItem> reasons;
  final List<RefusalTrendPoint> trend;

  factory RefusalReasonsResponse.fromJson(Map<String, dynamic> json) {
    final result = json['result'];
    if (result is! Map) {
      return const RefusalReasonsResponse(
        enabled: false,
        total: 0,
        reasons: [],
        trend: [],
      );
    }
    final map = Map<String, dynamic>.from(result);
    final reasonsRaw = map['reasons'];
    final trendRaw = map['trend'];
    return RefusalReasonsResponse(
      enabled: SafeConverters.toBool(map['enabled'], defaultValue: true),
      total: SafeConverters.toInt(map['total']),
      reasons: reasonsRaw is List
          ? reasonsRaw
              .whereType<Map>()
              .map((item) =>
                  RefusalReasonItem.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      trend: trendRaw is List
          ? trendRaw
              .whereType<Map>()
              .map((item) =>
                  RefusalTrendPoint.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
    );
  }

  RefusalReasonItem? get mainReason {
    if (reasons.isEmpty) return null;
    final sorted = List<RefusalReasonItem>.from(reasons)
      ..sort((a, b) => b.count.compareTo(a.count));
    return sorted.first;
  }

  int countFor(String month, String seriesKey) {
    for (final point in trend) {
      if (point.month == month && point.seriesKey == seriesKey) {
        return point.count;
      }
    }
    return 0;
  }
}

class RefusalDetailsPagination {
  const RefusalDetailsPagination({
    required this.total,
    required this.count,
    required this.perPage,
    required this.currentPage,
    required this.totalPages,
  });

  final int total;
  final int count;
  final int perPage;
  final int currentPage;
  final int totalPages;

  bool get hasMore => currentPage < totalPages;

  factory RefusalDetailsPagination.fromJson(Map<String, dynamic> json) {
    return RefusalDetailsPagination(
      total: SafeConverters.toInt(json['total']),
      count: SafeConverters.toInt(json['count']),
      perPage: SafeConverters.toInt(json['per_page']),
      currentPage: SafeConverters.toInt(json['current_page']),
      totalPages: SafeConverters.toInt(json['total_pages']),
    );
  }
}

class RefusalDetailItem {
  const RefusalDetailItem({
    required this.id,
    required this.type,
    required this.name,
    required this.clientName,
    required this.reasonId,
    required this.reason,
    required this.comment,
    required this.stage,
    required this.manager,
    required this.source,
    required this.refusalAt,
    required this.createdAt,
    required this.daysForRefusal,
    required this.sum,
  });

  final int id;
  final String type;
  final String name;
  final String clientName;
  final int? reasonId;
  final String reason;
  final String comment;
  final String stage;
  final String manager;
  final String source;
  final String refusalAt;
  final String createdAt;
  final int? daysForRefusal;
  final double? sum;

  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    return clientName.trim();
  }

  factory RefusalDetailItem.fromJson(Map<String, dynamic> json) {
    return RefusalDetailItem(
      id: SafeConverters.toInt(json['id']),
      type: SafeConverters.toSafeString(json['type']),
      name: SafeConverters.toSafeString(json['name']),
      clientName: SafeConverters.toSafeString(json['client_name']),
      reasonId: SafeConverters.toIntOrNull(json['reason_id']),
      reason: SafeConverters.toSafeString(json['reason']),
      comment: SafeConverters.toSafeString(json['comment']),
      stage: SafeConverters.toSafeString(json['stage']),
      manager: SafeConverters.toSafeString(json['manager']),
      source: SafeConverters.toSafeString(json['source']),
      refusalAt: SafeConverters.toSafeString(json['refusal_at']),
      createdAt: SafeConverters.toSafeString(json['created_at']),
      daysForRefusal: SafeConverters.toIntOrNull(json['days_for_refusal']),
      sum: SafeConverters.toDoubleOrNull(json['sum']),
    );
  }
}

class RefusalDetailsResponse {
  const RefusalDetailsResponse({
    required this.enabled,
    required this.items,
    required this.pagination,
  });

  final bool enabled;
  final List<RefusalDetailItem> items;
  final RefusalDetailsPagination pagination;

  factory RefusalDetailsResponse.fromJson(Map<String, dynamic> json) {
    final result = json['result'];
    if (result is! Map) {
      return const RefusalDetailsResponse(
        enabled: false,
        items: [],
        pagination: RefusalDetailsPagination(
          total: 0,
          count: 0,
          perPage: 20,
          currentPage: 1,
          totalPages: 0,
        ),
      );
    }
    final map = Map<String, dynamic>.from(result);
    final data = map['data'];
    final paginationRaw = map['pagination'];
    return RefusalDetailsResponse(
      enabled: SafeConverters.toBool(map['enabled'], defaultValue: true),
      items: data is List
          ? data
              .whereType<Map>()
              .map((item) =>
                  RefusalDetailItem.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      pagination: paginationRaw is Map
          ? RefusalDetailsPagination.fromJson(
              Map<String, dynamic>.from(paginationRaw),
            )
          : const RefusalDetailsPagination(
              total: 0,
              count: 0,
              perPage: 20,
              currentPage: 1,
              totalPages: 0,
            ),
    );
  }
}

class RefusalDateRange {
  const RefusalDateRange({this.from, this.to});

  final DateTime? from;
  final DateTime? to;
}

/// Maps the CRM dashboard app-bar filter onto the refusals query.
class RefusalDashboardQuery {
  const RefusalDashboardQuery._();

  static const String defaultPeriod = 'current_year';

  static RefusalDateRange rangeForPeriod(
    String? period, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    switch (period) {
      case 'all':
        return const RefusalDateRange();
      case 'week':
        return RefusalDateRange(
          from: today.subtract(const Duration(days: 6)),
          to: today,
        );
      case 'month':
        return RefusalDateRange(
          from: today.subtract(const Duration(days: 29)),
          to: today,
        );
      case '3month':
        return RefusalDateRange(
          from: today.subtract(const Duration(days: 89)),
          to: today,
        );
      case 'last_year':
        return RefusalDateRange(
          from: DateTime(today.year - 1, 1, 1),
          to: DateTime(today.year - 1, 12, 31),
        );
      case 'current_year':
      case null:
      case '':
        return RefusalDateRange(
          from: DateTime(today.year, 1, 1),
          to: today,
        );
      default:
        return RefusalDateRange(
          from: DateTime(today.year, 1, 1),
          to: today,
        );
    }
  }

  static String dateOnly(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static List<String> monthKeysBetween(DateTime from, DateTime to) {
    final start = DateTime(from.year, from.month);
    final end = DateTime(to.year, to.month);
    if (end.isBefore(start)) return const [];
    final months = <String>[];
    var cursor = start;
    while (!cursor.isAfter(end) && months.length < 36) {
      months.add(dateOnly(cursor).substring(0, 7));
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return months;
  }

  static List<String> chartMonths({
    required RefusalReasonsResponse data,
    required RefusalDateRange range,
  }) {
    if (range.from != null && range.to != null) {
      // Период внутри одного года — всегда показываем все 12 месяцев,
      // даже если сейчас январь.
      if (range.from!.year == range.to!.year) {
        final year = range.from!.year;
        return monthKeysBetween(DateTime(year, 1, 1), DateTime(year, 12, 1));
      }
      final spanned = monthKeysBetween(range.from!, range.to!);
      if (spanned.isNotEmpty) return spanned;
    }
    final keys = <String>{};
    for (final point in data.trend) {
      if (point.month.length >= 7) keys.add(point.month.substring(0, 7));
    }
    final sorted = keys.toList()..sort();
    return sorted;
  }

  static List<String> _stringList(dynamic value) {
    if (value is Iterable) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    if (value == null) return const [];
    final single = value.toString().trim();
    if (single.isEmpty) return const [];
    return [single];
  }

  static String? _string(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    return text;
  }

  static Map<String, List<String>> parameters({
    required String type,
    Map<String, dynamic>? analyticsFilters,
    DateTime? now,
    String? search,
    int? page,
    int? perPage,
    bool includeSort = false,
  }) {
    final filters = analyticsFilters ?? const <String, dynamic>{};
    final period = _string(filters['period']) ?? defaultPeriod;
    final range = rangeForPeriod(period, now: now);
    final params = <String, List<String>>{
      'type': [type],
    };

    if (range.from != null) {
      params['date_from'] = [dateOnly(range.from!)];
    }
    if (range.to != null) {
      params['date_to'] = [dateOnly(range.to!)];
    }

    final organizationId = _string(filters['organization_id']);
    if (organizationId != null) {
      params['organization_id'] = [organizationId];
    }

    final funnelIds = _stringList(filters['salesFunnels']);
    final funnelId = funnelIds.isNotEmpty
        ? funnelIds.first
        : _string(filters['sales_funnel_id']);
    if (funnelId != null) {
      params['sales_funnel_id'] = [funnelId];
    }

    final managers = _stringList(filters['managers']);
    if (managers.length == 1) {
      params['manager_id'] = [managers.first];
    } else if (managers.length > 1) {
      params['manager_id[]'] = managers;
    }

    final sources = _stringList(filters['sources']);
    if (sources.length == 1) {
      params['source_id'] = [sources.first];
    } else if (sources.length > 1) {
      params['source_id[]'] = sources;
    }

    final trimmedSearch = search?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      params['search'] = [trimmedSearch];
    }
    if (page != null) params['page'] = ['$page'];
    if (perPage != null) params['per_page'] = ['$perPage'];
    if (includeSort) {
      params['sort_by'] = ['refusal_at'];
      params['sort_dir'] = ['desc'];
    }
    return params;
  }

  static String encode(Map<String, List<String>> params) {
    final parts = <String>[];
    params.forEach((key, values) {
      for (final value in values) {
        parts.add(
          '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
        );
      }
    });
    return parts.join('&');
  }

  static Map<String, List<String>> detailsParameters({
    required String type,
    Map<String, dynamic>? analyticsFilters,
    DateTime? refusalFrom,
    DateTime? refusalTo,
    DateTime? createdFrom,
    DateTime? createdTo,
    List<String> sourceIds = const [],
    List<String> managerIds = const [],
    String? stageId,
    String? reasonId,
    List<String> reasonIds = const [],
    bool withoutReason = false,
    String? search,
    int? page,
    int? perPage,
    String sortBy = 'refusal_at',
    String sortDir = 'desc',
  }) {
    final filters = analyticsFilters ?? const <String, dynamic>{};
    final params = <String, List<String>>{
      'type': [type],
    };

    if (refusalFrom != null) {
      params['date_from'] = [dateOnly(refusalFrom)];
    }
    if (refusalTo != null) {
      params['date_to'] = [dateOnly(refusalTo)];
    }
    if (createdFrom != null) {
      params['from'] = [dateOnly(createdFrom)];
    }
    if (createdTo != null) {
      params['to'] = [dateOnly(createdTo)];
    }

    final organizationId = _string(filters['organization_id']);
    if (organizationId != null) {
      params['organization_id'] = [organizationId];
    }
    final funnelIds = _stringList(filters['salesFunnels']);
    final funnelId = funnelIds.isNotEmpty
        ? funnelIds.first
        : _string(filters['sales_funnel_id']);
    if (funnelId != null) {
      params['sales_funnel_id'] = [funnelId];
    }

    if (sourceIds.length == 1) {
      params['detail_source_id'] = [sourceIds.first];
    } else if (sourceIds.length > 1) {
      params['detail_source_id'] = sourceIds;
    }
    if (managerIds.isNotEmpty) {
      params['detail_manager_id'] = managerIds;
      params['detail_manager_ids'] = managerIds;
    }
    if (stageId != null && stageId.isNotEmpty) {
      params['detail_stage_id'] = [stageId];
    }
    final selectedReasons = reasonIds.isNotEmpty
        ? reasonIds
        : (reasonId != null && reasonId.isNotEmpty
            ? <String>[reasonId]
            : const <String>[]);
    if (!withoutReason && selectedReasons.length == 1) {
      params['detail_reason_id'] = [selectedReasons.first];
    } else if (!withoutReason && selectedReasons.length > 1) {
      params['detail_reason_id[]'] = selectedReasons;
    }
    if (withoutReason) {
      params['detail_without_reason'] = ['1'];
    }

    final trimmedSearch = search?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      params['search'] = [trimmedSearch];
    }
    if (page != null) params['page'] = ['$page'];
    if (perPage != null) params['per_page'] = ['$perPage'];
    params['sort_by'] = [sortBy];
    params['sort_dir'] = [sortDir];
    return params;
  }

  static String path({
    required String endpoint,
    required String type,
    Map<String, dynamic>? analyticsFilters,
    DateTime? now,
    String? search,
    int? page,
    int? perPage,
    bool includeSort = false,
    bool details = false,
    DateTime? refusalFrom,
    DateTime? refusalTo,
    DateTime? createdFrom,
    DateTime? createdTo,
    List<String> detailSourceIds = const [],
    List<String> detailManagerIds = const [],
    String? detailStageId,
    String? detailReasonId,
    List<String> detailReasonIds = const [],
    bool detailWithoutReason = false,
    String sortBy = 'refusal_at',
    String sortDir = 'desc',
  }) {
    final query = encode(
      details
          ? detailsParameters(
              type: type,
              analyticsFilters: analyticsFilters,
              refusalFrom: refusalFrom,
              refusalTo: refusalTo,
              createdFrom: createdFrom,
              createdTo: createdTo,
              sourceIds: detailSourceIds,
              managerIds: detailManagerIds,
              stageId: detailStageId,
              reasonId: detailReasonId,
              reasonIds: detailReasonIds,
              withoutReason: detailWithoutReason,
              search: search,
              page: page,
              perPage: perPage,
              sortBy: sortBy,
              sortDir: sortDir,
            )
          : parameters(
              type: type,
              analyticsFilters: analyticsFilters,
              now: now,
              search: search,
              page: page,
              perPage: perPage,
              includeSort: includeSort,
            ),
    );
    if (query.isEmpty) return endpoint;
    return '$endpoint?$query';
  }
}
