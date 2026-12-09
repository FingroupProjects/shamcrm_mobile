import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/custom_app_bar_page_2.dart';
import 'package:crm_task_manager/custom_widget/animation.dart';
import 'package:crm_task_manager/models/money/money_outcome_document_model.dart';
import 'package:crm_task_manager/page_2/money/money_outcome/widgets/money_outcome_card.dart';
import 'package:crm_task_manager/page_2/money/widgets/error_dialog.dart';
import 'package:crm_task_manager/page_2/warehouse/client_sale/widgets/pinned_client_sale_total.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/document_date_period.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../bloc/page_2_BLOC/money_outcome/money_outcome_bloc.dart';
import '../../../custom_widget/app_bar_selection_mode.dart';
import '../../../widgets/snackbar_widget.dart';
import '../../widgets/document_confirm_dialog.dart';
import 'add/add_money_outcome_from_another_cash_register.dart';
import 'add/add_money_outcome_from_client.dart';
import 'add/add_money_outcome_other_outcome.dart';
import 'add/add_money_outcome_salary_payment.dart';
import 'add/add_money_outcome_supplier_return.dart';
import 'edit/edit_money_outcome_from_another_cash_register.dart';
import 'edit/edit_money_outcome_from_client.dart';
import 'edit/edit_money_outcome_other_outcome.dart';
import 'edit/edit_money_outcome_salary_payment.dart';
import 'edit/edit_money_outcome_supplier_return.dart';
import 'money_outcome_operation_type.dart';

class MoneyOutcomeScreen extends StatefulWidget {
  final int? organizationId;

  const MoneyOutcomeScreen({this.organizationId, super.key});

  @override
  State<MoneyOutcomeScreen> createState() => _MoneyOutcomeScreenState();
}

class _MoneyOutcomeScreenState extends State<MoneyOutcomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isSearching = false;
  Map<String, dynamic> _currentFilters = {};
  String? _search;
  late MoneyOutcomeBloc _moneyOutcomeBloc;

  bool _selectionMode = false;
  bool _isLoadingMore = false;
  bool _hasReachedMax = false;

  // НОВОЕ: Флаги прав доступа
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasApprovePermission = false;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _moneyOutcomeBloc = MoneyOutcomeBloc()
      ..add(const FetchMoneyOutcome(forceRefresh: true));
    _scrollController.addListener(_onScroll);
  }

  // НОВОЕ: Проверка прав доступа
  Future<void> _checkPermissions() async {
    try {
      final create =
          await _apiService.hasPermission('checking_account_rko.create');
      final update =
          await _apiService.hasPermission('checking_account_rko.update');
      final delete =
          await _apiService.hasPermission('checking_account_rko.delete');
      final approve =
          await _apiService.hasPermission('checking_account_rko.approve');

      if (mounted) {
        setState(() {
          _hasCreatePermission = create;
          _hasUpdatePermission = update;
          _hasDeletePermission = delete;
          _hasApprovePermission = approve;
        });
      }
    } catch (e) {
      debugPrint('Ошибка при проверке прав доступа: $e');
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _focusNode.dispose();
    _moneyOutcomeBloc.close();
    super.dispose();
  }

  void _onFilterSelected(Map<String, dynamic> filters) {
    setState(() {
      _currentFilters = Map.from(filters);
      _hasReachedMax = false;
      _isLoadingMore = false;
    });

    _searchController.clear();
    _search = null;

    _moneyOutcomeBloc.add(FetchMoneyOutcome(
      filters: filters,
      forceRefresh: true,
      search: null,
    ));
  }

  void _onResetFilters() {
    setState(() {
      _currentFilters.clear();
      _hasReachedMax = false;
      _isLoadingMore = false;
      _searchController.clear();
      _search = null;
    });

    _moneyOutcomeBloc.add(const FetchMoneyOutcome(
      filters: {},
      forceRefresh: true,
      search: null,
    ));
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        !_hasReachedMax) {
      setState(() {
        _isLoadingMore = true;
      });
      _moneyOutcomeBloc.add(FetchMoneyOutcome(
        forceRefresh: false,
        filters: _currentFilters,
      ));
    }
  }

  void _onSearch(String query) {
    setState(() {
      _isSearching = query.trim().isNotEmpty;
    });
    _search = query;
    _moneyOutcomeBloc.add(FetchMoneyOutcome(
      forceRefresh: true,
      search: _search,
    ));
  }

  Future<void> _onRefresh() async {
    setState(() {
      _hasReachedMax = false;
    });
    _moneyOutcomeBloc.add(const FetchMoneyOutcome(forceRefresh: true));
    await Future.delayed(const Duration(milliseconds: 500));
  }

  Future<void> _navigateToEditScreen(
      BuildContext context, Document document) async {
    if (!mounted) return;

    final operationType = getOperationTypeFromString(document.operationType);

    if (operationType == null) {
      return;
    }

    Widget? targetScreen;

    switch (operationType) {
      case MoneyOutcomeOperationType.client_return:
        targetScreen = EditMoneyOutcomeFromClient(document: document);
        break;
      case MoneyOutcomeOperationType.other_expenses:
        targetScreen = EditMoneyOutcomeOtherOutcome(document: document);
        break;
      case MoneyOutcomeOperationType.supplier_payment:
        targetScreen = EditMoneyOutcomeSupplierReturn(document: document);
        break;
      case MoneyOutcomeOperationType.salary_payment:
        targetScreen = EditMoneyOutcomeSalaryPayment(document: document);
        break;
      case MoneyOutcomeOperationType.send_another_cash_register:
        targetScreen = EditMoneyOutcomeAnotherCashRegister(document: document);
        break;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BlocProvider.value(
          value: _moneyOutcomeBloc,
          child: targetScreen,
        ),
      ),
    );

    if (result == true && mounted) {
      _moneyOutcomeBloc.add(const FetchMoneyOutcome(forceRefresh: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final colors = context.appColors;

    return BlocProvider.value(
      value: _moneyOutcomeBloc,
      child: Scaffold(
          backgroundColor: colors.surfacePrimary,
          appBar: AppBar(
            forceMaterialTransparency: true,
            automaticallyImplyLeading: !_selectionMode,
            title: _selectionMode
                ? BlocBuilder<MoneyOutcomeBloc, MoneyOutcomeState>(
                    builder: (context, state) {
                      if (state is MoneyOutcomeLoaded) {
                        bool showApprove = _hasApprovePermission &&
                            state.selectedData!.any((doc) =>
                            doc.approved == false && doc.deletedAt == null);
                        bool showDisapprove = _hasApprovePermission &&
                            state.selectedData!.any((doc) =>
                            doc.approved == true && doc.deletedAt == null);
                        // ИЗМЕНЕНО: Показываем кнопку удаления только если есть право
                        bool showDelete = _hasDeletePermission &&
                            state.selectedData!
                                .any((doc) => doc.deletedAt == null);
                        bool showRestore = state.selectedData!
                            .any((doc) => doc.deletedAt != null);

                        return AppBarSelectionMode(
                          title:
                              localizations.translate('appbar_money_outcome'),
                          onDismiss: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _moneyOutcomeBloc.add(UnselectAllDocuments());
                          },
                          onApprove: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _moneyOutcomeBloc
                                .add(MassApproveMoneyOutcomeDocuments());
                          },
                          onDisapprove: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _moneyOutcomeBloc
                                .add(MassDisapproveMoneyOutcomeDocuments());
                          },
                          onDelete: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _moneyOutcomeBloc
                                .add(MassDeleteMoneyOutcomeDocuments());
                          },
                          onRestore: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _moneyOutcomeBloc
                                .add(MassRestoreMoneyOutcomeDocuments());
                          },
                          showApprove: showApprove,
                          showDelete: showDelete,
                          showDisapprove: showDisapprove,
                          showRestore: showRestore,
                        );
                      }

                      return AppBarSelectionMode(
                        title: localizations.translate('appbar_money_outcome'),
                        onDismiss: () {
                          setState(() {
                            _selectionMode = false;
                          });
                          _moneyOutcomeBloc.add(UnselectAllDocuments());
                        },
                      );
                    },
                  )
                : CustomAppBarPage2(
                    title: localizations.translate('appbar_money_outcome'),
                    showSearchIcon: true,
                    showFilterIcon: false,
                    showFilterOrderIcon: false,
                    showFilterIncomeIcon: true,
                    onFilterIncomeSelected: _onFilterSelected,
                    onIncomeResetFilters: _onResetFilters,
                    onChangedSearchInput: _onSearch,
                    textEditingController: _searchController,
                    focusNode: _focusNode,
                    clearButtonClick: (value) {
                      if (!value) {
                        setState(() {
                          _isSearching = false;
                          _searchController.clear();
                          _search = null;
                        });
                        _moneyOutcomeBloc.add(FetchMoneyOutcome(
                          forceRefresh: true,
                          filters: _currentFilters,
                        ));
                      }
                    },
                    onClickProfileAvatar: () {},
                    clearButtonClickFiltr: (bool p1) {},
                    currentFilters: _currentFilters,
                  ),
          ),
          body: BlocListener<MoneyOutcomeBloc, MoneyOutcomeState>(
            listener: (context, state) {
              if (!mounted) return;

              if (state is MoneyOutcomeLoaded) {
                setState(() {
                  _hasReachedMax = state.hasReachedMax;
                  _isLoadingMore = false;
                });
              } else if (state is MoneyOutcomeError) {
                setState(() {
                  _isLoadingMore = false;
                });
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeCreateSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
              } else if (state is MoneyOutcomeCreateError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeUpdateSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
              } else if (state is MoneyOutcomeUpdateError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeToggleOneApproveSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeToggleOneApproveError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeDeleteSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeDeleteError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeApproveMassSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeApproveMassError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeDisapproveMassSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeDisapproveMassError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeDeleteMassSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeDeleteMassError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state is MoneyOutcomeRestoreMassSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              } else if (state is MoneyOutcomeRestoreMassError) {
                if (state.statusCode == 409) {
                  showSimpleErrorDialog(
                      context,
                      localizations.translate('error') ?? 'Ошибка',
                      state.message);
                  return;
                }
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: false);
              } else if (state
                  is MoneyOutcomeUpdateThenToggleOneApproveSuccess) {
                showCustomSnackBar(
                    context: context, message: state.message, isSuccess: true);
                _moneyOutcomeBloc
                    .add(const FetchMoneyOutcome(forceRefresh: true));
              }
            },
            child: BlocBuilder<MoneyOutcomeBloc, MoneyOutcomeState>(
              builder: (context, state) {
                if (kDebugMode) {
                  debugPrint("📝 [UI] Текущий статус MoneyOutcomeBloc: $state");
                }

                if (state is MoneyOutcomeLoading) {
                  return Center(
                    child: PlayStoreImageLoading(
                      size: 80.0,
                      duration: const Duration(milliseconds: 1000),
                    ),
                  );
                }

                final List<Document> currentData =
                    state is MoneyOutcomeLoaded ? state.data : [];
                final MoneyOutcomeLoaded? loadedState =
                    state is MoneyOutcomeLoaded ? state : null;
                final showTotal = loadedState?.showTotal ?? false;

                Widget pinnedTotal() => PinnedClientSaleTotal(
                      period:
                          loadedState?.datePeriod ?? DocumentDatePeriod.today,
                      total: loadedState?.totalSum,
                    );

                if (currentData.isEmpty) {
                  return Column(
                    children: [
                      if (showTotal) pinnedTotal(),
                      Expanded(
                        child: _isSearching
                            ? HelpfulEmptyState.search(localizations)
                            : HelpfulEmptyState.section(
                                l10n: localizations,
                                icon: Icons.north_east_rounded,
                                titleKey: 'empty_money_outcome_title',
                                subtitleKey: 'empty_money_outcome_subtitle',
                              ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    if (showTotal) pinnedTotal(),
                    Expanded(
                      child: FestiveRefreshIndicator(
                  color: colors.buttonPrimaryBg,
                  backgroundColor: colors.surfacePrimary,
                  onRefresh: _onRefresh,
                  child: ListView.separated(
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: currentData.length + (_hasReachedMax ? 0 : 1),
                    itemBuilder: (context, index) {
                      if (index >= currentData.length) {
                        return _isLoadingMore
                            ? Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Center(
                                  child: PlayStoreImageLoading(
                                    size: 80.0,
                                    duration: const Duration(milliseconds: 500),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink();
                      }

                      final document = currentData[index];

                      // ИЗМЕНЕНО: Показываем Dismissible только если есть право на удаление
                      return _hasDeletePermission
                          ? Dismissible(
                              key: Key(document.id.toString()),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: document.deletedAt == null
                                      ? Colors.red
                                      : const Color(0xFF2196F3),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.centerRight,
                                child: Icon(
                                  document.deletedAt == null
                                      ? Icons.delete
                                      : Icons.restore_from_trash,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                              confirmDismiss: (direction) async {
                                final isDeleted = document.deletedAt != null;
                                final docNumber = document.docNumber ?? 'N/A';

                                if (isDeleted) {
                                  return await DocumentConfirmDialog
                                      .showRestoreConfirmation(
                                    context,
                                    docNumber,
                                  );
                                } else {
                                  return await DocumentConfirmDialog
                                      .showDeleteConfirmation(
                                    context,
                                    docNumber,
                                  );
                                }
                              },
                              onDismissed: (direction) {
                                final isDeleted = document.deletedAt != null;

                                if (isDeleted) {
                                  // RESTORE - для удалённых документов
                                  debugPrint(
                                      "♻️ [UI] Восстановление документа ID: ${document.id}");
                                  _moneyOutcomeBloc
                                      .add(RestoreMoneyOutcome(document.id!));
                                } else {
                                  // DELETE - для активных документов
                                  debugPrint(
                                      "🗑️ [UI] Удаление документа ID: ${document.id}");
                                  setState(() {
                                    currentData.removeAt(index);
                                  });
                                  _moneyOutcomeBloc
                                      .add(DeleteMoneyOutcome(document));
                                }
                              },
                              child: _buildMoneyOutcomeCard(document, state),
                            )
                          : _buildMoneyOutcomeCard(document, state);
                    },
                  ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // ИЗМЕНЕНО: Показываем FAB только если есть право на создание
          floatingActionButton: _hasCreatePermission
              ? PopupMenuButton<String>(
                  key: const Key('create_money_outcome_button'),
                  onSelected: (String value) async {
                    if (!mounted) return;

                    Widget targetScreen;

                    if (value == MoneyOutcomeOperationType.client_return.name) {
                      targetScreen = const AddMoneyOutcomeFromClient();
                    } else if (value ==
                        MoneyOutcomeOperationType.other_expenses.name) {
                      targetScreen = const AddMoneyOutcomeOtherOutcome();
                    } else if (value ==
                        MoneyOutcomeOperationType.supplier_payment.name) {
                      targetScreen = const AddMoneyOutcomeSupplierReturn();
                    } else if (value ==
                        MoneyOutcomeOperationType.salary_payment.name) {
                      targetScreen = const AddMoneyOutcomeSalaryPayment();
                    } else if (value ==
                        MoneyOutcomeOperationType
                            .send_another_cash_register.name) {
                      targetScreen = const AddMoneyOutcomeAnotherCashRegister();
                    } else {
                      return;
                    }

                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BlocProvider.value(
                          value: _moneyOutcomeBloc,
                          child: targetScreen,
                        ),
                      ),
                    );
                    if (result == true && mounted) {
                      _moneyOutcomeBloc
                          .add(const FetchMoneyOutcome(forceRefresh: true));
                    }
                  },
                  itemBuilder: (BuildContext context) {
                    return [
                      PopupMenuItem<String>(
                        value: MoneyOutcomeOperationType.supplier_payment.name,
                        child: Row(
                          children: [
                            Icon(
                              Icons.keyboard_return,
                              color: colors.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                localizations.translate('supplier_payment'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: MoneyOutcomeOperationType.other_expenses.name,
                        child: Row(
                          children: [
                            Icon(
                              Icons.add_circle_outline,
                              color: colors.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                localizations.translate(
                                    MoneyOutcomeOperationType
                                        .other_expenses.name),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: MoneyOutcomeOperationType.client_return.name,
                        child: Row(
                          children: [
                            Icon(
                              Icons.person,
                              color: colors.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                localizations.translate('clientreturn'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: MoneyOutcomeOperationType
                            .send_another_cash_register.name,
                        child: Row(
                          children: [
                            Icon(
                              Icons.swap_horiz,
                              color: colors.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                localizations
                                    .translate('send_another_cash_register'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: MoneyOutcomeOperationType.salary_payment.name,
                        child: Row(
                          children: [
                            Icon(
                              Icons.badge_outlined,
                              color: colors.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                localizations.translate('salary_payment'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                  offset: const Offset(0, -170),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: colors.surfacePrimary,
                  elevation: 8,
                  shadowColor: colors.shadow.withOpacity(0.1),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                        color: colors.buttonPrimaryBg,
                        borderRadius:
                            const BorderRadius.all(Radius.circular(18))),
                    child: Icon(
                      Icons.add,
                      color: colors.surfacePrimary,
                      size: 24,
                    ),
                  ),
                )
              : null),
    );
  }

  Widget _buildMoneyOutcomeCard(Document document, MoneyOutcomeState state) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: MoneyOutcomeCard(
        isSelectionMode: _selectionMode,
        isSelected:
            (state as MoneyOutcomeLoaded).selectedData?.contains(document) ??
                false,
        document: document,
        // ИЗМЕНЕНО: Разрешаем долгое нажатие только если есть право на удаление
        onLongPress: _hasDeletePermission
            ? (document) {
                if (_selectionMode) return;
                setState(() {
                  _selectionMode = true;
                });
                _moneyOutcomeBloc.add(SelectDocument(document));
              }
            : (document) {},
        onClick: (document) {
          if (_selectionMode) {
            final currentState = _moneyOutcomeBloc.state;
            if (currentState is MoneyOutcomeLoaded) {
              final selectedCount = currentState.selectedData?.length ?? 0;
              if (selectedCount <= 1 &&
                  currentState.selectedData?.contains(document) == true) {
                setState(() {
                  _selectionMode = false;
                });
              }
            }

            _moneyOutcomeBloc.add(SelectDocument(document));
          } else {
            if (document.deletedAt == null) {
              _navigateToEditScreen(context, document);
            }
          }
        },
      ),
    );
  }
}
