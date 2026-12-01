import 'package:crm_task_manager/utils/safe_converters.dart';

class SalaryAccrualItem {
  final int? id;
  final int employeeId;
  final String employeeName;
  final double workedDays;
  final double salary;
  final double bonus;
  final double premium;
  final double other;
  final double fine;

  const SalaryAccrualItem({
    this.id,
    required this.employeeId,
    required this.employeeName,
    required this.workedDays,
    required this.salary,
    required this.bonus,
    required this.premium,
    required this.other,
    required this.fine,
  });

  double get totalAccrued => salary + bonus + premium + other;

  double get payable => totalAccrued - fine;

  factory SalaryAccrualItem.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'];
    final name = employee is Map
        ? SafeConverters.toSafeString(employee['full_name'])
        : '';
    return SalaryAccrualItem(
      id: SafeConverters.toIntOrNull(json['id']),
      employeeId: SafeConverters.toInt(json['employee_id']),
      employeeName: name,
      workedDays: SafeConverters.toDouble(json['worked_days']),
      salary: SafeConverters.toDouble(json['salary']),
      bonus: SafeConverters.toDouble(json['bonus']),
      premium: SafeConverters.toDouble(json['premium']),
      other: SafeConverters.toDouble(json['other']),
      fine: SafeConverters.toDouble(json['fine']),
    );
  }

  Map<String, dynamic> toRequest() {
    return {
      'employee_id': employeeId,
      'worked_days': workedDays,
      'salary': salary.toStringAsFixed(2),
      'bonus': bonus,
      'premium': premium,
      'other': other,
      'fine': fine,
      'total_accrued': totalAccrued.toStringAsFixed(2),
      'payable': payable.toStringAsFixed(2),
    };
  }
}

class SalaryAccrualDocument {
  final int id;
  final String docNumber;
  final String month;
  final DateTime? documentDate;
  final DateTime? createdAt;
  final String? comment;
  final String authorName;
  final int approved;
  final List<SalaryAccrualItem> items;

  const SalaryAccrualDocument({
    required this.id,
    required this.docNumber,
    required this.month,
    required this.documentDate,
    required this.createdAt,
    required this.comment,
    required this.authorName,
    required this.approved,
    required this.items,
  });

  double get payableSum =>
      items.fold<double>(0, (sum, item) => sum + item.payable);

  factory SalaryAccrualDocument.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return SalaryAccrualDocument(
      id: SafeConverters.toInt(json['id']),
      docNumber: SafeConverters.toSafeString(json['doc_number']),
      month: SafeConverters.toSafeString(json['month']),
      documentDate: DateTime.tryParse(
        SafeConverters.toSafeString(json['document_date']),
      ),
      createdAt: DateTime.tryParse(
        SafeConverters.toSafeString(json['created_at']),
      ),
      comment: SafeConverters.toStringOrNull(json['comment']),
      authorName: _authorName(json['author']),
      approved: SafeConverters.toInt(json['approved']),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((item) => SalaryAccrualItem.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
    );
  }

  SalaryAccrualDocument copyWith({int? approved}) {
    return SalaryAccrualDocument(
      id: id,
      docNumber: docNumber,
      month: month,
      documentDate: documentDate,
      createdAt: createdAt,
      comment: comment,
      authorName: authorName,
      approved: approved ?? this.approved,
      items: items,
    );
  }
}

String _authorName(dynamic author) {
  if (author is! Map) return '';
  final name = SafeConverters.toSafeString(author['name']).trim();
  final lastname = SafeConverters.toSafeString(author['lastname']).trim();
  return [name, lastname].where((part) => part.isNotEmpty).join(' ');
}

class SalaryAccrualPage {
  final List<SalaryAccrualDocument> data;
  final int currentPage;
  final int totalPages;

  const SalaryAccrualPage({
    required this.data,
    required this.currentPage,
    required this.totalPages,
  });
}

String formatSalaryMoney(double value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(whole[i]);
  }
  final text = '${buffer.toString()},${parts[1]}';
  return negative ? '-$text' : text;
}

String formatSalaryMonth(String month, String Function(String key) translate) {
  final parts = month.split('-');
  if (parts.length < 2) return month;
  final year = int.tryParse(parts[0]);
  final monthNumber = int.tryParse(parts[1]);
  if (year == null || monthNumber == null || monthNumber < 1 || monthNumber > 12) {
    return month;
  }
  const keys = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];
  return '${translate(keys[monthNumber - 1])} $year';
}
