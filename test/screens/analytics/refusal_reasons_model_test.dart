import 'package:crm_task_manager/screens/analytics/models/refusal_reasons_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 26);

  group('RefusalDashboardQuery', () {
    test('current year becomes 1 Jan through today', () {
      final range = RefusalDashboardQuery.rangeForPeriod(
        'current_year',
        now: now,
      );
      expect(RefusalDashboardQuery.dateOnly(range.from!), '2026-01-01');
      expect(RefusalDashboardQuery.dateOnly(range.to!), '2026-11-26');
    });

    test('all periods omit dates', () {
      final params = RefusalDashboardQuery.parameters(
        type: 'lead',
        analyticsFilters: const {'period': 'all', 'organization_id': '1'},
        now: now,
      );
      expect(params.containsKey('date_from'), isFalse);
      expect(params['organization_id'], ['1']);
      expect(params['type'], ['lead']);
    });

    test('several managers and sources use array keys', () {
      final params = RefusalDashboardQuery.parameters(
        type: 'deal',
        analyticsFilters: const {
          'period': 'month',
          'managers': ['3', '15'],
          'sources': ['7', '4'],
          'salesFunnels': ['1', '2'],
        },
        now: now,
      );
      expect(params['manager_id[]'], ['3', '15']);
      expect(params['source_id[]'], ['7', '4']);
      expect(params['sales_funnel_id'], ['1']);
      expect(params['date_from'], ['2026-10-28']);
      expect(params['date_to'], ['2026-11-26']);

      final uri = Uri.parse(
        RefusalDashboardQuery.path(
          endpoint: '/dashboard/refusals',
          type: 'deal',
          analyticsFilters: const {
            'period': 'month',
            'managers': ['3', '15'],
            'sources': ['7'],
          },
          now: now,
        ),
      );
      expect(uri.queryParametersAll['manager_id[]'], ['3', '15']);
      expect(uri.queryParameters['source_id'], '7');
      expect(uri.queryParameters['type'], 'deal');
    });

    test('chart months fill the selected range, including empty months', () {
      final data = RefusalReasonsResponse.fromJson(const {
        'result': {
          'enabled': true,
          'total': 1,
          'reasons': [
            {
              'reason_id': null,
              'text': 'Без причины',
              'count': 1,
              'percent': 100
            },
          ],
          'trend': [
            {'month': '2026-11', 'reason_id': null, 'count': 1, 'percent': 100},
          ],
        },
      });
      final months = RefusalDashboardQuery.chartMonths(
        data: data,
        range: RefusalDashboardQuery.rangeForPeriod('current_year', now: now),
      );
      expect(months.first, '2026-01');
      expect(months.last, '2026-12');
      expect(months, hasLength(12));
      expect(data.countFor('2026-01', 'none'), 0);
      expect(data.countFor('2026-11', 'none'), 1);
    });

    test('details query keeps refusal dates separate from created dates', () {
      final params = RefusalDashboardQuery.detailsParameters(
        type: 'lead',
        analyticsFilters: const {
          'organization_id': '1',
          'salesFunnels': ['1'],
          'managers': ['99'],
          'sources': ['8'],
        },
        refusalFrom: DateTime(2026, 11, 28),
        refusalTo: DateTime(2026, 11, 29),
        createdFrom: DateTime(2026, 11, 17),
        createdTo: DateTime(2026, 11, 25),
        sourceIds: const ['2'],
        managerIds: const ['1', '3'],
        stageId: '51',
        reasonId: '26',
        page: 1,
        perPage: 20,
      );

      expect(params['date_from'], ['2026-11-28']);
      expect(params['date_to'], ['2026-11-29']);
      expect(params['from'], ['2026-11-17']);
      expect(params['to'], ['2026-11-25']);
      expect(params['detail_source_id'], ['2']);
      expect(params['detail_manager_id'], ['1', '3']);
      expect(params['detail_manager_ids'], ['1', '3']);
      expect(params['detail_stage_id'], ['51']);
      expect(params['detail_reason_id'], ['26']);
      expect(params.containsKey('manager_id'), isFalse);
      expect(params.containsKey('manager_id[]'), isFalse);
      expect(params.containsKey('source_id'), isFalse);
      expect(params['organization_id'], ['1']);
      expect(params['sales_funnel_id'], ['1']);
      expect(params['sort_by'], ['refusal_at']);
      expect(params['sort_dir'], ['desc']);

      final withoutReason = RefusalDashboardQuery.detailsParameters(
        type: 'lead',
        withoutReason: true,
        reasonId: '26',
      );
      expect(withoutReason['detail_without_reason'], ['1']);
      expect(withoutReason.containsKey('detail_reason_id'), isFalse);
    });
  });

  group('RefusalReasonsResponse', () {
    test('parses null reason id and the main reason', () {
      final data = RefusalReasonsResponse.fromJson({
        'result': {
          'enabled': true,
          'total': 4357,
          'reasons': [
            {
              'reason_id': null,
              'text': 'Без причины',
              'count': 2567,
              'percent': 58.9,
            },
            {
              'reason_id': 58,
              'text': 'Дорого',
              'count': 205,
              'percent': 4.7,
            },
          ],
          'trend': [
            {
              'month': '2026-10',
              'reason_id': null,
              'count': 2241,
              'percent': 96.2,
            },
          ],
        },
      });

      expect(data.enabled, isTrue);
      expect(data.total, 4357);
      expect(data.mainReason?.seriesKey, 'none');
      expect(data.mainReason?.percent, 58.9);
      expect(data.reasons[1].reasonId, 58);
      expect(data.countFor('2026-10', 'none'), 2241);
    });
  });

  group('RefusalDetailsResponse', () {
    test('parses a page of records', () {
      final page = RefusalDetailsResponse.fromJson({
        'result': {
          'enabled': true,
          'data': [
            {
              'id': 61422,
              'type': 'lead',
              'name': '',
              'client_name': 'Бахром ака',
              'reason_id': 64,
              'reason': 'не отвечает на сообщение',
              'comment': '333',
              'stage': 'Успешно',
              'manager': 'Асаль Назарова',
              'source': 'ЦУМ',
              'refusal_at': '2026-11-26 10:31:43',
              'created_at': '2026-11-24 17:37:45',
              'days_for_refusal': 2,
              'sum': null,
            },
          ],
          'pagination': {
            'total': 4357,
            'count': 1,
            'per_page': 20,
            'current_page': 1,
            'total_pages': 218,
          },
        },
      });

      expect(page.items.single.displayName, 'Бахром ака');
      expect(page.items.single.sum, isNull);
      expect(page.items.single.daysForRefusal, 2);
      expect(page.pagination.hasMore, isTrue);
      expect(page.pagination.totalPages, 218);
    });
  });
}
