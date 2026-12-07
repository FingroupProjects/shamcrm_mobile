import 'dart:io';

import 'package:crm_task_manager/widgets/document_viewer_screen.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/chess_grid/utils/chess_grid_localizations.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

class DealContractsSection extends StatefulWidget {
  final int orderId;

  const DealContractsSection({
    super.key,
    required this.orderId,
  });

  @override
  State<DealContractsSection> createState() => _DealContractsSectionState();
}

class _ContractFile {
  final int id;
  final String title;
  final String subtitle;
  final String url;
  final bool scan;

  const _ContractFile({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.url,
    required this.scan,
  });
}

class _DealContractsSectionState extends State<DealContractsSection> {
  final ApiService _api = ApiService();
  bool _loading = true;
  bool _canRead = false;
  String? _error;
  List<_ContractFile> _files = const [];
  String? _openingKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final canRead = await _api.hasPermission('contract.read');
      if (!mounted) return;
      if (!canRead) {
        setState(() {
          _canRead = false;
          _files = const [];
          _loading = false;
        });
        return;
      }
      final contracts = await _api.getOrderContracts(widget.orderId);
      if (!mounted) return;
      setState(() {
        _canRead = true;
        _files = _filesOf(contracts);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<_ContractFile> _filesOf(List<Map<String, dynamic>> contracts) {
    final files = <_ContractFile>[];
    for (final item in contracts) {
      final id = int.tryParse(item['id']?.toString() ?? '');
      if (id == null || id <= 0) continue;
      final title = _text(item['title']).isNotEmpty
          ? _text(item['title'])
          : (_text(item['document_type_label']).isNotEmpty ? _text(item['document_type_label']) : context.tr('chess_grid_res_contract', fallback: 'Договор'));
      final number = _text(item['number']);
      final date = _date(item['contract_date'] ?? item['created_at']);
      final base = [
        if (number.isNotEmpty) '№ $number',
        if (date.isNotEmpty) date,
      ].join(' · ');
      final fileUrl = _text(item['file_url']);
      final scanUrl = _text(item['scan_url']);
      final hasFile = item['has_file'] == true || item['has_file'] == 1 || item['has_file'] == '1' || fileUrl.isNotEmpty;
      final hasScan = item['has_scan'] == true || item['has_scan'] == 1 || item['has_scan'] == '1' || scanUrl.isNotEmpty;
      if (hasFile || !hasScan) {
        files.add(_ContractFile(
          id: id,
          title: title,
          subtitle: base,
          url: fileUrl,
          scan: false,
        ));
      }
      if (hasScan) {
        files.add(_ContractFile(
          id: id,
          title: context.trArgs('chess_grid_res_contract_scan',
              fallback: '{title} · скан', args: {'title': title}),
          subtitle: base,
          url: scanUrl,
          scan: true,
        ));
      }
    }
    return files;
  }

  String _text(dynamic value) => value?.toString().trim() ?? '';

  String _date(dynamic value) {
    final raw = _text(value);
    if (raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('dd.MM.yyyy').format(parsed);
  }

  String _ext(String url, {required bool scan}) {
    final match = RegExp(r'\.([a-zA-Z0-9]{2,5})(?:\?|$)').firstMatch(url);
    return match?.group(1)?.toLowerCase() ?? (scan ? 'jpg' : 'pdf');
  }

  IconData _icon(String ext) {
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'webp':
        return Icons.image_outlined;
      case 'doc':
      case 'docx':
        return Icons.description_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  Future<void> _open(_ContractFile file) async {
    final key = '${file.id}-${file.scan}';
    if (_openingKey != null) return;
    setState(() => _openingKey = key);
    try {
      final bytes = await _api.downloadOrderContractBytes(
        orderId: widget.orderId,
        contractId: file.id,
        scan: file.scan,
      );
      final directory = await getTemporaryDirectory();
      final ext = _ext(file.url, scan: file.scan);
      final path = '${directory.path}/contract-${file.id}${file.scan ? '-scan' : ''}.$ext';
      await File(path).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      await DocumentViewer.openFile(context, path: path);
    } catch (e) {
      if (!mounted) return;
      showCustomSnackBar(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _openingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loading && !_canRead) return const SizedBox.shrink();
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.borderSubtle.withValues(alpha: 0.5)),
        boxShadow: context.appShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('chess_grid_res_contract', fallback: 'Договор'),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
            )
          else if (_error != null)
            Text(_error!, style: TextStyle(fontFamily: 'Golos', fontSize: 13, color: colors.textSecondary))
          else if (_files.isEmpty)
            Text(
              context.tr('chess_grid_res_contract_no_file',
                  fallback: 'Файл договора не прикреплён'),
              style: TextStyle(fontFamily: 'Golos', fontSize: 13, color: colors.textSecondary),
            )
          else
            ..._files.map((file) => _fileTile(colors, file)),
        ],
      ),
    );
  }

  Widget _fileTile(dynamic colors, _ContractFile file) {
    final ext = _ext(file.url, scan: file.scan).toUpperCase();
    final opening = _openingKey == '${file.id}-${file.scan}';
    final caption = [if (file.subtitle.isNotEmpty) file.subtitle, ext].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.fieldBg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: opening ? null : () => _open(file),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.buttonPrimaryBg.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_icon(ext.toLowerCase()), color: colors.buttonPrimaryBg, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Golos', fontSize: 12, color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                opening
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: colors.buttonPrimaryBg),
                      )
                    : Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
