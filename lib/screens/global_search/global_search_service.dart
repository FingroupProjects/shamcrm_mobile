import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/page_2/order_card.dart';
import 'package:crm_task_manager/screens/global_search/search_text.dart';
import 'package:flutter/foundation.dart';

enum SearchEntityType { lead, deal, task, order, product }

class SearchHit {
  const SearchHit({
    required this.type,
    required this.id,
    required this.title,
    this.subtitle,
    this.statusId = 0,
    this.status = '',
    this.number,
    this.sum,
    this.order,
    this.phone,
  });

  final SearchEntityType type;
  final int id;
  final String title;
  final String? subtitle;
  final int statusId;
  final String status;
  final int? number;
  final String? sum;

  /// Карточка заказа открывается по готовому объекту, а не по id.
  final Order? order;

  final String? phone;
}

class GlobalSearchService {
  GlobalSearchService(this._api);

  final ApiService _api;

  static const int _perType = 5;

  Future<List<SearchHit>> search(
    SearchEntityType type,
    String rawQuery,
  ) async {
    final query = rawQuery.trim();
    final phone = SearchText.phoneDigits(query);
    final queries = <String>{phone ?? query};
    // Имя могли набрать в другом алфавите: «Abdu» ↔ «Абду».
    if (phone == null && type == SearchEntityType.lead) {
      final translit = SearchText.transliterate(SearchText.normalize(query));
      if (translit != null) queries.add(translit);
    }

    final batches = await Future.wait(
      queries.map((q) => _searchOne(type, q)),
    );
    final seen = <int>{};
    return [
      for (final batch in batches)
        for (final hit in batch)
          if (seen.add(hit.id)) hit,
    ].take(_perType).toList(growable: false);
  }

  Future<List<SearchHit>> _searchOne(SearchEntityType type, String q) async {
    try {
      switch (type) {
        case SearchEntityType.lead:
          final leads = await _api.getLeads(null, search: q, perPage: _perType);
          return [
            for (final lead in leads)
              SearchHit(
                type: type,
                id: lead.id,
                title: lead.name,
                subtitle: _join([lead.phone, lead.leadStatus?.title]),
                statusId: lead.statusId,
                status: lead.leadStatus?.title ?? '',
                phone: lead.phone,
              ),
          ];
        case SearchEntityType.deal:
          final deals = await _api.getDeals(null, search: q, perPage: _perType);
          return [
            for (final deal in deals)
              SearchHit(
                type: type,
                id: deal.id,
                title: deal.name,
                subtitle: _join([deal.lead?.name, deal.dealStatus?.title]),
                statusId: deal.statusId,
                status: deal.dealStatus?.title ?? '',
                sum: deal.sum,
              ),
          ];
        case SearchEntityType.task:
          final tasks = await _api.getTasks(null, search: q, perPage: _perType);
          return [
            for (final task in tasks)
              SearchHit(
                type: type,
                id: task.id,
                title: task.name,
                subtitle: _join([
                  if (task.taskNumber != null) '№${task.taskNumber}',
                  task.taskStatus?.taskStatus?.name,
                ]),
                statusId: task.statusId,
                status: task.taskStatus?.taskStatus?.name ?? '',
                number: task.taskNumber,
              ),
          ];
        case SearchEntityType.order:
          final response = await _api.getOrders(query: q, perPage: _perType);
          return [
            for (final order in response.data)
              SearchHit(
                type: type,
                id: order.id,
                title: '№${order.orderNumber}',
                subtitle: _join([
                  order.lead.name,
                  order.orderStatus.name,
                  order.phone,
                ]),
                statusId: order.orderStatus.id,
                status: order.orderStatus.name,
                order: order,
              ),
          ];
        case SearchEntityType.product:
          final goods = await _api.getGoods(search: q, perPage: _perType);
          return [
            for (final good in goods)
              SearchHit(
                type: type,
                id: good.id,
                title: good.name,
                subtitle: _join([good.article, good.barcode, good.price]),
              ),
          ];
      }
    } catch (e) {
      debugPrint('GlobalSearchService: ${type.name} search failed: $e');
      return const [];
    }
  }

  /// Поиск по цифрам находит и частичные совпадения — берём лида,
  /// у которого номер совпадает целиком (без учёта кода страны).
  Future<SearchHit?> findLeadByPhone(String phone) async {
    final hits = await search(SearchEntityType.lead, phone);
    for (final hit in hits) {
      if (samePhone(hit.phone, phone)) return hit;
    }
    return null;
  }

  static bool samePhone(String? a, String? b) {
    final left = (a ?? '').replaceAll(RegExp(r'\D'), '');
    final right = (b ?? '').replaceAll(RegExp(r'\D'), '');
    if (left.length < 7 || right.length < 7) return false;
    final tail = [left.length, right.length, 9].reduce((x, y) => x < y ? x : y);
    return left.substring(left.length - tail) ==
        right.substring(right.length - tail);
  }

  /// Статус нового лида: первый по порядку, кроме «успешно» и «отказ».
  Future<int?> newLeadStatusId() async {
    try {
      final statuses = await _api.getLeadStatuses();
      if (statuses.isEmpty) return null;
      statuses.sort((a, b) => a.position.compareTo(b.position));
      for (final status in statuses) {
        if (!status.isSuccess && !status.isFailure) return status.id;
      }
      return statuses.first.id;
    } catch (e) {
      debugPrint('GlobalSearchService: lead statuses failed: $e');
      return null;
    }
  }

  static String? _join(List<String?> parts) {
    final filled = parts
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    return filled.isEmpty ? null : filled.join(' · ');
  }
}
