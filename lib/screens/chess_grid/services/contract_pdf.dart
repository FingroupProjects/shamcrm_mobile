import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const contractScheduleToken = '\u0000SCHEDULE\u0000';

String fillContractTemplate(String body, Map<String, String> values) {
  var text = body
      .replaceAll(RegExp(r'</p>\s*<p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>|<p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&nbsp;': ' ',
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
  };
  entities.forEach((from, to) => text = text.replaceAll(from, to));
  final hasSchedule = text.contains('{График_платежей}') || text.contains('{payment_schedule}');
  values.forEach((key, value) {
    text = text.replaceAll('{$key}', value);
  });
  if (!hasSchedule) text = '${text.trim()}\n\n$contractScheduleToken';
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

Future<Uint8List> buildContractPdf({
  required String body,
  required List<List<String>> scheduleRows,
}) async {
  final regular = await rootBundle.load('assets/fonts/Gilroy-Regular.ttf');
  final bold = await rootBundle.load('assets/fonts/Gilroy-Bold.ttf');
  final font = pw.Font.ttf(regular);
  final fontBold = pw.Font.ttf(bold);
  final doc = pw.Document();
  final chunks = body.split(contractScheduleToken);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 36),
      theme: pw.ThemeData.withFont(base: font, bold: fontBold),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (var i = 0; i < chunks.length; i++) {
          final text = chunks[i].trim();
          if (text.isNotEmpty) {
            widgets.add(pw.Text(text, style: const pw.TextStyle(fontSize: 12, lineSpacing: 3)));
            widgets.add(pw.SizedBox(height: 14));
          }
          if (i < chunks.length - 1) widgets.add(_schedule(fontBold, scheduleRows));
        }
        return widgets;
      },
    ),
  );
  return doc.save();
}

pw.Widget _schedule(pw.Font bold, List<List<String>> rows) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text('График платежей', style: pw.TextStyle(font: bold, fontSize: 13)),
      pw.SizedBox(height: 8),
      if (rows.isEmpty)
        pw.Text('Строк графика пока нет', style: const pw.TextStyle(fontSize: 11))
      else
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.grey800),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
          },
          headers: const ['№', 'Дата платежа', 'Сумма платежа', 'Статус'],
          data: rows,
        ),
    ],
  );
}
