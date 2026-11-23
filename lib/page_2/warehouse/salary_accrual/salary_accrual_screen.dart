import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_bar_selection_mode.dart';
import 'package:crm_task_manager/custom_widget/custom_app_bar_page_2.dart';
import 'package:crm_task_manager/models/page_2/salary_accrual_document_model.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_accrual_card.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_accrual_filter_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_accrual_details.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_accrual_form_screen.dart';
import 'package:crm_task_manager/page_2/warehouse/salary_accrual/salary_month_picker.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';
import 'package:flutter/material.dart';

class SalaryAccrualScreen extends StatefulWidget {
  const SalaryAccrualScreen({super.key, this.organizationId});

  final int? organizationId;

  @override
  State<SalaryAccrualScreen> createState() => _SalaryAccrualScreenState();
}

class _SalaryAccrualScreenState extends State<SalaryAccrualScreen> {
  final ApiService _api = ApiService();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  final List<SalaryAccrualDocument> _documents = [];
  final Set<int> _selectedIds = {};
  String _query = '';
  String? _month;
  Map<String, dynamic> _filters = {};
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _selectionMode = false;
  bool _canCreate = false;
  bool _canUpdate = false;
  bool _canDelete = false;
  bool _canApprove = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    _scrollController.addListener(_onScroll);
    _loadPermissions();
    _reload();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadPermissions() async {
    final create = await _api.hasPermission('salary_accrual_document.create');
    final update = await _api.hasPermission('salary_accrual_document.update');
    final delete = await _api.hasPermission('salary_accrual_document.delete');
    final approve = await _api.hasPermission('salary_accrual_document.approve');
    if (!mounted) return;
    setState(() {
      _canCreate = create;
      _canUpdate = update;
      _canDelete = delete;
      _canApprove = approve;
    });
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _page = 1;
      _documents.clear();
    });
    await _fetch(page: 1, replace: true);
  }

  Future<void> _fetch({required int page, required bool replace}) async {
    try {
      final authors = (_filters['author_ids'] as List?)
          ?.map((id) => int.tryParse(id.toString()))
          .whereType<int>()
          .toList();
      final employees = (_filters['employee_ids'] as List?)
          ?.map((id) => int.tryParse(id.toString()))
          .whereType<int>()
          .toList();
      final result = await _api.getSalaryDocuments(
        page: page,
        month: _month,
        status: _filters['status']?.toString(),
        createdAtFrom: _filters['created_at_from']?.toString(),
        createdAtTo: _filters['created_at_to']?.toString(),
        authorIds: authors,
        employeeIds: employees,
      );
      if (!mounted) return;
      setState(() {
        if (replace) _documents.clear();
        _documents.addAll(result.data);
        _page = result.currentPage;
        _totalPages = result.totalPages;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
      _snack(error.toString().replaceFirst('Exception: ', ''), false);
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels <
            _scrollController.position.maxScrollExtent - 200 ||
        _loadingMore ||
        _page >= _totalPages) {
      return;
    }
    setState(() => _loadingMore = true);
    _fetch(page: _page + 1, replace: false);
  }

  List<SalaryAccrualDocument> get _visible {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _documents;
    return _documents.where((document) {
      final names = document.items.map((item) => item.employeeName).join(' ');
      return document.docNumber.toLowerCase().contains(query) ||
          (document.comment ?? '').toLowerCase().contains(query) ||
          names.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openFilter() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SalaryAccrualFilterScreen(
          initialFilters: _filters,
          onApply: (filters) {
            setState(() => _filters = filters);
            _reload();
          },
          onReset: () {
            setState(() => _filters = {});
            _reload();
          },
        ),
      ),
    );
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final initial =
        _month == null ? now : DateTime.tryParse('$_month-01') ?? now;
    final picked = await showSalaryMonthPicker(context, initial: initial);
    if (picked == null || !mounted) return;
    setState(() {
      _month =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}';
    });
    await _reload();
  }

  Future<void> _runOnSelected(
    Future<void> Function(List<int> ids) action,
  ) async {
    final ids = _selectedIds.toList();
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
    try {
      await action(ids);
      if (mounted) await _reload();
    } catch (error) {
      _snack(error.toString().replaceFirst('Exception: ', ''), false);
    }
  }

  void _snack(String message, bool success) {
    if (!mounted) return;
    final colors = context.appColors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.buttonPrimaryFg,
          ),
        ),
        backgroundColor: success ? colors.buttonPrimaryBg : colors.error,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context)!;
    final documents = _visible;
    final selected = _documents
        .where((document) => _selectedIds.contains(document.id))
        .toList();

    return Scaffold(
      backgroundColor: colors.surfacePrimary,
      floatingActionButton: _canCreate && !_selectionMode
          ? FloatingActionButton(
              backgroundColor: colors.buttonPrimaryBg,
              onPressed: () async {
                final saved = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SalaryAccrualFormScreen(),
                  ),
                );
                if (saved == true) _reload();
              },
              child: Icon(Icons.add, color: colors.buttonPrimaryFg),
            )
          : null,
      appBar: AppBar(
        automaticallyImplyLeading: !_selectionMode,
        forceMaterialTransparency: true,
        title: _selectionMode
            ? AppBarSelectionMode(
                title: l10n.translate('salary_accrual'),
                showApprove: _canApprove &&
                    selected.any((document) => document.approved == 0),
                showDisapprove: _canApprove &&
                    selected.any((document) => document.approved == 1),
                showDelete: _canDelete,
                showRestore: false,
                onDismiss: () {
                  setState(() {
                    _selectionMode = false;
                    _selectedIds.clear();
                  });
                },
                onApprove: () => _runOnSelected(_api.approveSalaryDocuments),
                onDisapprove: () =>
                    _runOnSelected(_api.unapproveSalaryDocuments),
                onDelete: () async {
                  for (final id in _selectedIds.toList()) {
                    await _api.deleteSalaryDocument(id);
                  }
                  if (!mounted) return;
                  setState(() {
                    _selectionMode = false;
                    _selectedIds.clear();
                  });
                  await _reload();
                },
                onRestore: () {},
              )
            : CustomAppBarPage2(
                title: l10n.translate('salary_accrual'),
                showSearchIcon: true,
                showFilterIcon: false,
                showFilterOrderIcon: false,
                showFilterIncomeIcon: false,
                showFilterIncomingIcon: false,
                onCustomFilterPressed: _openFilter,
                onChangedSearchInput: (value) {
                  setState(() => _query = value);
                },
                textEditingController: _searchController,
                focusNode: _focusNode,
                clearButtonClick: (opened) {
                  if (!opened) setState(() => _query = '');
                },
                onClickProfileAvatar: () {},
                clearButtonClickFiltr: (_) {},
                currentFilters: _filters,
              ),
      ),
      body: Column(
        children: [
          if (!_selectionMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: InkWell(
                onTap: _pickMonth,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _month == null
                              ? l10n.translate('salary_all_months')
                              : formatSalaryMonth(_month!, l10n.translate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (_month != null)
                        GestureDetector(
                          onTap: () {
                            setState(() => _month = null);
                            _reload();
                          },
                          child: Icon(
                            Icons.close,
                            size: 18,
                            color: colors.iconSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? HelpfulEmptyState.loading()
                : RefreshIndicator(
                    onRefresh: _reload,
                    child: documents.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 120),
                              HelpfulEmptyState(
                                icon: Icons.payments_outlined,
                                title: l10n.translate('salary_empty'),
                                subtitle: l10n.translate('salary_empty_hint'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                            itemCount: documents.length + (_loadingMore ? 1 : 0),
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index >= documents.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }
                              final document = documents[index];
                              return SalaryAccrualCard(
                                document: document,
                                isSelectionMode: _selectionMode,
                                isSelected: _selectedIds.contains(document.id),
                                onLongPress: () {
                                  setState(() {
                                    _selectionMode = true;
                                    _selectedIds.add(document.id);
                                  });
                                },
                                onTap: () async {
                                  if (_selectionMode) {
                                    setState(() {
                                      if (!_selectedIds.add(document.id)) {
                                        _selectedIds.remove(document.id);
                                      }
                                      if (_selectedIds.isEmpty) {
                                        _selectionMode = false;
                                      }
                                    });
                                    return;
                                  }
                                  final changed = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => SalaryAccrualDetails(
                                        document: document,
                                        canUpdate: _canUpdate,
                                        canDelete: _canDelete,
                                        canApprove: _canApprove,
                                      ),
                                    ),
                                  );
                                  if (changed == true) _reload();
                                },
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
