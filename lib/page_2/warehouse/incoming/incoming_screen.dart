import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/document/incoming/incoming_bloc.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/document/incoming/incoming_event.dart';
import 'package:crm_task_manager/bloc/page_2_BLOC/document/incoming/incoming_state.dart';
import 'package:crm_task_manager/custom_widget/custom_app_bar_page_2.dart';
import 'package:crm_task_manager/custom_widget/filter/page_2/warehouse_document_filter_type.dart';
import 'package:crm_task_manager/custom_widget/animation.dart';
import 'package:crm_task_manager/page_2/warehouse/incoming/incoming_card.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../custom_widget/app_bar_selection_mode.dart';
import '../../../models/page_2/incoming_document_model.dart';
import '../../../widgets/snackbar_widget.dart';
import '../../money/widgets/error_dialog.dart';
import 'incoming_document_create_screen.dart';
import 'incoming_document_details_screen.dart';

import 'package:crm_task_manager/page_2/widgets/document_confirm_dialog.dart';

class IncomingScreen extends StatefulWidget {
  final int? organizationId;

  const IncomingScreen({this.organizationId, super.key});

  @override
  State<IncomingScreen> createState() => _IncomingScreenState();
}

class _IncomingScreenState extends State<IncomingScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isSearching = false;
  Map<String, dynamic> _currentFilters = {};
  String? _search;
  late IncomingBloc _incomingBloc;
  bool _isInitialLoad = true; // НОВОЕ: Как в client_sales
  bool _isLoadingMore = false;
  bool _hasReachedMax = false;
  bool _selectionMode = false;
  bool _isRefreshing = false; // НОВОЕ: Для consistency

  // НОВОЕ: Флаги прав доступа
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _incomingBloc = context.read<IncomingBloc>()
      ..add(const FetchIncoming(forceRefresh: true));
    _scrollController.addListener(_onScroll);
  }

  // НОВОЕ: Проверка прав доступа
  Future<void> _checkPermissions() async {
    try {
      final create = await _apiService.hasPermission('income_document.create');
      final update = await _apiService.hasPermission('income_document.update');
      final delete = await _apiService.hasPermission('income_document.delete');

      if (mounted) {
        setState(() {
          _hasCreatePermission = create;
          _hasUpdatePermission = update;
          _hasDeletePermission = delete;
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
    super.dispose();
  }

  void _onFilterSelected(Map<String, dynamic> filters) {
    setState(() {
      _currentFilters = Map.from(filters);
      _hasReachedMax = false;
      _isLoadingMore = false;
      _isSearching = false;
      _searchController.clear();
      _search = null;
    });

    _incomingBloc.add(FetchIncoming(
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
      _isSearching = false;
      _searchController.clear();
      _search = null;
    });

    _incomingBloc.add(const FetchIncoming(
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
      _incomingBloc.add(FetchIncoming(
        forceRefresh: false,
        filters: _currentFilters,
        search: _search,
      ));
    }
  }

  void _onSearch(String query) {
    setState(() {
      _isSearching = query.trim().isNotEmpty;
    });
    _search = query;
    _incomingBloc.add(FetchIncoming(
      forceRefresh: true,
      search: _search,
      filters: _currentFilters,
    ));
  }

  Future<void> _onRefresh() async {
    setState(() {
      _hasReachedMax = false;
      _isSearching = false;
      _searchController.clear();
      _search = null;
    });

    _incomingBloc.add(FetchIncoming(
      forceRefresh: true,
      filters: _currentFilters,
      search: null,
    ));
    await Future.delayed(const Duration(milliseconds: 500));
  }

  void _showSnackBar(String message, bool isSuccess) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        backgroundColor: isSuccess ? Colors.green : Colors.red,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final colors = context.appColors;
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          // Очищаем выбранные элементы при выходе с экрана
          _incomingBloc.add(UnselectAllDocuments());
        }
      },
      child: BlocProvider.value(
        value: _incomingBloc,
        child: Scaffold(
          backgroundColor: colors.surfacePrimary,
          appBar: AppBar(
            automaticallyImplyLeading: !_selectionMode,
            forceMaterialTransparency: true,
            title: _selectionMode
                ? BlocBuilder<IncomingBloc, IncomingState>(
                    builder: (context, state) {
                      if (state is IncomingLoaded) {
                        bool showApprove = state.selectedData!.any((doc) =>
                            doc.approved == 0 && doc.deletedAt == null);
                        bool showDisapprove = state.selectedData!.any((doc) =>
                            doc.approved == 1 && doc.deletedAt == null);
                        // ИЗМЕНЕНО: Показываем кнопку удаления только если есть право
                        bool showDelete = _hasDeletePermission &&
                            state.selectedData!
                                .any((doc) => doc.deletedAt == null);
                        bool showRestore = state.selectedData!
                            .any((doc) => doc.deletedAt != null);

                        return AppBarSelectionMode(
                          title: localizations?.translate('appbar_incoming') ??
                              'Приходы',
                          onDismiss: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _incomingBloc.add(UnselectAllDocuments());
                          },
                          onApprove: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _incomingBloc.add(MassApproveIncomingDocuments());
                          },
                          onDisapprove: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _incomingBloc
                                .add(MassDisapproveIncomingDocuments());
                          },
                          onDelete: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _incomingBloc.add(MassDeleteIncomingDocuments());
                          },
                          onRestore: () {
                            setState(() {
                              _selectionMode = false;
                            });
                            _incomingBloc.add(MassRestoreIncomingDocuments());
                          },
                          showApprove: showApprove,
                          showDelete: showDelete,
                          showDisapprove: showDisapprove,
                          showRestore: showRestore,
                        );
                      }

                      return AppBarSelectionMode(
                        title: localizations?.translate('appbar_incoming') ??
                            'Приходы',
                        onDismiss: () {
                          setState(() {
                            _selectionMode = false;
                          });
                          _incomingBloc.add(UnselectAllDocuments());
                        },
                      );
                    },
                  )
                : CustomAppBarPage2(
                    title: localizations!.translate('appbar_incoming') ??
                        'Приходы',
                    showSearchIcon: true,
                    showFilterIcon: false,
                    showFilterOrderIcon: false,
                    showFilterIncomeIcon: false,
                    showFilterIncomingIcon: true,
                    warehouseFilterType: WarehouseDocumentFilterType.incoming,
                    onFilterIncomingSelected: _onFilterSelected,
                    onIncomingResetFilters: _onResetFilters,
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
                        _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: null,
                        ));
                      }
                    },
                    onClickProfileAvatar: () {},
                    clearButtonClickFiltr: (bool p1) {},
                    currentFilters: _currentFilters,
                  ),
          ),
          body: BlocListener<IncomingBloc, IncomingState>(
            listener: (context, state) {
              debugPrint("IncomingScreen.Bloc.State: ${_incomingBloc.state}");

              if (!mounted) return;

              if (state is IncomingLoaded) {
                if (mounted) {
                  setState(() {
                    _hasReachedMax = state.hasReachedMax;
                    _isInitialLoad = false;
                    _isLoadingMore = false;
                    _isRefreshing = false;
                  });
                }
              } else if (state is IncomingError) {
                if (mounted) {
                  setState(() {
                    _isInitialLoad = false;
                    _isLoadingMore = false;
                    _isRefreshing = false;
                  });

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      _showSnackBar(state.message, false);
                    }
                  });
                }
              } else if (state is IncomingCreateSuccess) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc
                          .add(const FetchIncoming(forceRefresh: true));
                    }
                  });
                }
              } else if (state is IncomingCreateError) {
                if (mounted) {
                  // ✅ ИСПРАВЛЕНО: Обновляем данные после ошибки, чтобы избежать белого экрана
                  _incomingBloc.add(FetchIncoming(
                      forceRefresh: true,
                      filters: _currentFilters,
                      search: _search));
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingDelete);
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingUpdateSuccess) {
                // ИЗМЕНЕНО: С addPostFrameCallback
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingUpdateError) {
                if (mounted) {
                  // ✅ ИСПРАВЛЕНО: Обновляем данные после ошибки, чтобы избежать белого экрана
                  _incomingBloc.add(FetchIncoming(
                      forceRefresh: true,
                      filters: _currentFilters,
                      search: _search));
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingDelete);
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingApproveMassSuccess) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingApproveMassError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingApprove);
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingDisapproveMassSuccess) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingDisapproveMassError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      debugPrint(
                          "[ERROR] IncomingDisapproveMassError: ${state.message}, enumType: ${ErrorDialogEnum.goodsIncomingUnapprove}");
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingUnapprove);
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingDeleteSuccess) {
                debugPrint(
                    "IncomingScreen.Bloc.State.IncomingDeleteSuccess: ${_incomingBloc.state}");
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      setState(() {
                        _isRefreshing = true; // ИЗМЕНЕНО: Как в client_sales
                      });
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingDeleteError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingDelete);
                        _incomingBloc.add(FetchIncoming(
                            forceRefresh: true,
                            filters: _currentFilters,
                            search: _search));
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingRestoreSuccess) {
                debugPrint(
                    "IncomingScreen.Bloc.State.IncomingRestoreSuccess: ${_incomingBloc.state}");
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      setState(() {
                        _isRefreshing = true; // ИЗМЕНЕНО: Как в client_sales
                      });
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingRestoreError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingRestore);
                        _incomingBloc.add(FetchIncoming(
                            forceRefresh: true,
                            filters: _currentFilters,
                            search: _search));
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingDeleteMassSuccess) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingDeleteMassError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        debugPrint(
                            "[ERROR] IncomingMassDeleteError: ${state.message} enumType: ${ErrorDialogEnum.goodsIncomingDelete}");
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingDelete);
                        _incomingBloc.add(FetchIncoming(
                            forceRefresh: true,
                            filters: _currentFilters,
                            search: _search));
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              } else if (state is IncomingRestoreMassSuccess) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: true);
                      _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search));
                    }
                  });
                }
              } else if (state is IncomingRestoreMassError) {
                if (mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      if (state.statusCode == 409) {
                        showSimpleErrorDialog(
                            context,
                            localizations?.translate('error') ?? 'Ошибка',
                            state.message,
                            errorDialogEnum:
                                ErrorDialogEnum.goodsIncomingRestore);
                        return;
                      }
                      showCustomSnackBar(
                          context: context,
                          message: state.message,
                          isSuccess: false);
                    }
                  });
                }
              }
            },
            child: BlocBuilder<IncomingBloc, IncomingState>(
              builder: (context, state) {
                debugPrint(
                    "IncomingScreen.Bloc.State.Build: ${_incomingBloc.state}");

                // ИЗМЕНЕНО: Loading с _isInitialLoad
                if (_isInitialLoad ||
                    state is IncomingLoading ||
                    state is IncomingDeleteLoading ||
                    state is IncomingRestoreLoading ||
                    state is IncomingCreateLoading ||
                    state is IncomingApproveMassLoading ||
                    state is IncomingDisapproveMassLoading ||
                    state is IncomingDeleteMassLoading ||
                    state is IncomingRestoreMassLoading ||
                    _isRefreshing) {
                  return Center(
                    child: PlayStoreImageLoading(
                      size: 80.0,
                      duration: const Duration(milliseconds: 1000),
                    ),
                  );
                }

                final List<IncomingDocument> currentData =
                    state is IncomingLoaded ? state.data : [];

                if (currentData.isEmpty && state is IncomingLoaded) {
                  return _isSearching
                      ? HelpfulEmptyState.search(localizations!)
                      : HelpfulEmptyState.section(
                          l10n: localizations!,
                          icon: Icons.move_to_inbox_rounded,
                          titleKey: 'empty_incoming_title',
                          actionKey: _hasCreatePermission
                              ? 'empty_incoming_action'
                              : null,
                          onAction: _hasCreatePermission
                              ? () async {
                                  final result = await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          IncomingDocumentCreateScreen(
                                        organizationId: widget.organizationId,
                                      ),
                                    ),
                                  );
                                  if (result == true && mounted) {
                                    _incomingBloc.add(FetchIncoming(
                                      forceRefresh: true,
                                      filters: _currentFilters,
                                      search: _search,
                                    ));
                                  }
                                }
                              : null,
                        );
                }

                return FestiveRefreshIndicator(
                  color: const Color(0xff1E2E52),
                  backgroundColor: Colors.white,
                  onRefresh: _onRefresh,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 16),
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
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
                                    duration:
                                        const Duration(milliseconds: 1000),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink();
                      }
                      // НОВОЕ: Dismissible только влево - delete или restore в зависимости от состояния
                      return _hasDeletePermission
                          ? Dismissible(
                              key: Key(currentData[index].id.toString()),
                              // Свайп только справа налево для обоих действий
                              direction: DismissDirection.endToStart,

                              background: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: currentData[index].deletedAt == null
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
                                  currentData[index].deletedAt == null
                                      ? Icons.delete
                                      : Icons.restore_from_trash,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),

                              confirmDismiss: (direction) async {
                                final isDeleted =
                                    currentData[index].deletedAt != null;
                                final docNumber =
                                    currentData[index].docNumber ?? 'N/A';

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
                                final isDeleted =
                                    currentData[index].deletedAt != null;

                                if (isDeleted) {
                                  // RESTORE - для удалённых документов
                                  debugPrint(
                                      "♻️ [UI] Восстановление документа ID: ${currentData[index].id}");
                                  _incomingBloc.add(RestoreIncoming(
                                    currentData[index].id!,
                                    localizations!,
                                  ));
                                } else {
                                  // DELETE - для активных документов
                                  debugPrint(
                                      "🗑️ [UI] Удаление документа ID: ${currentData[index].id}");
                                  _incomingBloc.add(DeleteIncoming(
                                    currentData[index].id!,
                                    localizations!,
                                    shouldReload: true,
                                  ));
                                }
                              },

                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: _buildIncomingCard(
                                    currentData, index, state),
                              ),
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child:
                                  _buildIncomingCard(currentData, index, state),
                            );
                    },
                  ),
                );
              },
            ),
          ),
          // ИЗМЕНЕНО: Показываем кнопку создания только если есть право
          floatingActionButton: _hasCreatePermission
              ? FloatingActionButton(
                  key: const Key('create_incoming_button'),
                  onPressed: () async {
                    if (mounted) {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => IncomingDocumentCreateScreen(
                            organizationId: widget.organizationId,
                          ),
                        ),
                      );

                      if (result == true && mounted) {
                        _incomingBloc.add(FetchIncoming(
                          forceRefresh: true,
                          filters: _currentFilters,
                          search: _search,
                        ));
                      }
                    }
                  },
                  backgroundColor: const Color(0xff1E2E52),
                  child: const Icon(Icons.add, color: Colors.white),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildIncomingCard(
      List<IncomingDocument> currentData, int index, IncomingState state) {
    return IncomingCard(
      onTap: () {
        if (_selectionMode) {
          _incomingBloc.add(SelectDocument(currentData[index]));

          final currentState = context.read<IncomingBloc>().state;

          if (currentState is IncomingLoaded) {
            final selectedCount = currentState.selectedData?.length ?? 0;
            if (selectedCount <= 1 &&
                currentState.selectedData?.contains(currentData[index]) ==
                    true) {
              setState(() {
                _selectionMode = false;
              });
            }
          }
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => IncomingDocumentDetailsScreen(
              documentId: currentData[index].id!,
              docNumber: currentData[index].docNumber ?? 'N/A',
              hasUpdatePermission: _hasUpdatePermission,
              hasDeletePermission: _hasDeletePermission,
              onDocumentUpdated: () {
                _incomingBloc.add(FetchIncoming(
                  forceRefresh: true,
                  filters: _currentFilters,
                  search: _search,
                ));
              },
            ),
          ),
        );
      },
      isSelectionMode: _selectionMode,
      isSelected: (state as IncomingLoaded)
              .selectedData
              ?.contains(currentData[index]) ??
          false,
      // ИЗМЕНЕНО: Разрешаем долгое нажатие только если есть право на удаление
      onLongPress: _hasDeletePermission
          ? () {
              if (_selectionMode) return;
              setState(() {
                _selectionMode = true;
              });
              _incomingBloc.add(SelectDocument(currentData[index]));
            }
          : () {},
      document: currentData[index],
    );
  }
}
