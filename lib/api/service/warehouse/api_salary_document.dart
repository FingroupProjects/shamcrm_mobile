part of '../api_service.dart';

extension ApiSalaryDocumentX on ApiService {
Future<SalaryAccrualPage> getSalaryDocuments({
  int page = 1,
  int perPage = 20,
  String? month,
  String? status,
  String? createdAtFrom,
  String? createdAtTo,
  List<int>? authorIds,
  List<int>? employeeIds,
}) async {
  var path = '/salary-document?page=$page&per_page=$perPage';
  if (month != null && month.isNotEmpty) {
    path += '&month=$month';
  }
  if (status != null && status.isNotEmpty) {
    path += '&status=$status';
  }
  if (createdAtFrom != null && createdAtFrom.isNotEmpty) {
    path += '&created_at_from=$createdAtFrom';
  }
  if (createdAtTo != null && createdAtTo.isNotEmpty) {
    path += '&created_at_to=$createdAtTo';
  }
  for (final id in authorIds ?? const <int>[]) {
    path += '&author_ids=$id';
  }
  for (final id in employeeIds ?? const <int>[]) {
    path += '&employee_ids=$id';
  }
  path = await _appendQueryParams(path);
  final response = await _getRequest(path);
  if (response.statusCode != 200) {
    final message = _extractErrorMessageFromResponse(response);
    throw ApiException(
      message ?? 'Ошибка загрузки начислений зарплаты',
      response.statusCode,
    );
  }

  final decoded = json.decode(response.body);
  final result = decoded is Map ? decoded['result'] : null;
  final rawList = result is Map ? result['data'] : null;
  final pagination = result is Map ? result['pagination'] : null;
  final documents = rawList is List
      ? rawList
          .whereType<Map>()
          .map((item) => SalaryAccrualDocument.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList()
      : <SalaryAccrualDocument>[];
  return SalaryAccrualPage(
    data: documents,
    currentPage: pagination is Map
        ? SafeConverters.toInt(pagination['current_page'], defaultValue: page)
        : page,
    totalPages: pagination is Map
        ? SafeConverters.toInt(pagination['total_pages'], defaultValue: 1)
        : 1,
  );
}

Future<SalaryAccrualDocument> getSalaryDocument(int id) async {
  final path = await _appendQueryParams('/salary-document/$id');
  final response = await _getRequest(path);
  if (response.statusCode != 200) {
    final message = _extractErrorMessageFromResponse(response);
    throw ApiException(
      message ?? 'Ошибка загрузки документа',
      response.statusCode,
    );
  }
  final decoded = json.decode(response.body);
  final result = decoded is Map ? decoded['result'] : null;
  if (result is! Map) {
    throw ApiException('Документ не найден', response.statusCode);
  }
  return SalaryAccrualDocument.fromJson(Map<String, dynamic>.from(result));
}

Future<void> saveSalaryDocument({
  int? id,
  required String month,
  required String documentDate,
  required String? comment,
  required bool approve,
  required List<SalaryAccrualItem> items,
}) async {
  final path = await _appendQueryParams(
    id == null ? '/salary-document' : '/salary-document/$id',
  );
  final body = {
    'approve': approve,
    'comment': comment ?? '',
    'document_date': documentDate,
    'month': month,
    'items': items.map((item) => item.toRequest()).toList(),
  };
  final response = id == null
      ? await _postRequest(path, body)
      : await _putRequest(path, body);
  if (response.statusCode == 200 || response.statusCode == 201) return;
  final message = _extractErrorMessageFromResponse(response);
  throw ApiException(
    message ?? 'Ошибка сохранения документа',
    response.statusCode,
  );
}

Future<void> approveSalaryDocuments(List<int> ids) async {
  final path = await _appendQueryParams('/salary-document/approve');
  final response = await _postRequest(path, {'ids': ids});
  if (response.statusCode == 200 || response.statusCode == 201) return;
  final message = _extractErrorMessageFromResponse(response);
  throw ApiException(
    message ?? 'Ошибка проведения документа',
    response.statusCode,
  );
}

Future<void> unapproveSalaryDocuments(List<int> ids) async {
  final path = await _appendQueryParams('/salary-document/unApprove');
  final response = await _postRequest(path, {'ids': ids});
  if (response.statusCode == 200 || response.statusCode == 201) return;
  final message = _extractErrorMessageFromResponse(response);
  throw ApiException(
    message ?? 'Ошибка отмены проведения',
    response.statusCode,
  );
}

Future<void> deleteSalaryDocument(int id) async {
  final path = await _appendQueryParams('/salary-document/$id');
  final response = await _deleteRequest(path);
  if (response.statusCode == 200 ||
      response.statusCode == 201 ||
      response.statusCode == 204) {
    return;
  }
  final message = _extractErrorMessageFromResponse(response);
  throw ApiException(
    message ?? 'Ошибка удаления документа',
    response.statusCode,
  );
}
}
