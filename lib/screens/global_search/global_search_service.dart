import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/screens/global_search/search_text.dart';
import 'package:flutter/foundation.dart';

enum SearchEntityType { lead, deal, task }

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
  });

  final SearchEntityType type;
  final int id;
  final String title;
  final String? subtitle;
  final int statusId;
  final String status;
  final int? number;
  final String? sum;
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
      }
    } catch (e) {
      debugPrint('GlobalSearchService: ${type.name} search failed: $e');
      return const [];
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
