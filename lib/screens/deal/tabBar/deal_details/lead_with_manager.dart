import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/app/app_keys.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_bloc.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_event.dart';
import 'package:crm_task_manager/bloc/lead_list/lead_list_state.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/app_field_style.dart';
import 'package:crm_task_manager/models/lead/lead_list_model.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LeadWithManager extends StatefulWidget {
  final String? selectedLead;
  final Function(LeadData) onSelectLead;
  final bool alwaysRefreshFromServer;
  final bool hasError;

  final bool showLabel;

  const LeadWithManager({
    super.key,
    required this.onSelectLead,
    this.selectedLead,
    this.alwaysRefreshFromServer = true,
    this.hasError = false,
    this.showLabel = true,
  });

  @override
  State<LeadWithManager> createState() => _LeadWithManagerState();
}

class _LeadWithManagerState extends State<LeadWithManager> with RouteAware {
  final ApiService _apiService = ApiService();
  static const int _pageSize = 20;
  List<LeadData> leadsList = [];
  LeadData? selectedLeadData;
  int _listVersion = 0;
  bool _ignoreStaleSuccess = false;

  bool _hasPhone(LeadData lead) => (lead.phone ?? '').trim().isNotEmpty;

  bool _sameLeadId(LeadData lead, String? leadId) =>
      leadId != null && leadId.isNotEmpty && lead.id.toString() == leadId;

  /// Уже выбранный клиент. Его нельзя терять, когда список лидов
  /// перезагружается после закрытия окна товаров.
  LeadData? _pinnedLead() {
    final selectedId = widget.selectedLead;
    if (selectedId == null || selectedId.isEmpty) return null;

    if (selectedLeadData != null && _sameLeadId(selectedLeadData!, selectedId)) {
      return selectedLeadData;
    }

    for (final lead in leadsList) {
      if (_sameLeadId(lead, selectedId)) return lead;
    }

    return null;
  }

  List<LeadData> _dropdownItems() {
    final pinned = _pinnedLead();
    if (pinned == null) return leadsList;
    if (leadsList.any((lead) => lead.id == pinned.id)) return leadsList;
    return [pinned, ...leadsList];
  }

  Widget _buildLeadInfo(
    LeadData lead, {
    double nameFontSize = 14,
    double phoneFontSize = 12,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          lead.name,
          style: TextStyle(
            color: context.appColors.textPrimary,
            fontSize: nameFontSize,
            fontWeight: FontWeight.w500,
            fontFamily: 'Gilroy',
            height: 1.2,
          ),
        ),
        if (_hasPhone(lead))
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              lead.phone!.trim(),
              style: TextStyle(
                color: context.appColors.textSecondary,
                fontSize: phoneFontSize,
                fontWeight: FontWeight.w400,
                fontFamily: 'Gilroy',
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    //print('LeadWithManager: initState started');
    if (widget.alwaysRefreshFromServer) {
      _ignoreStaleSuccess = true;
      final pinned = _pinnedLead();
      if (pinned != null) {
        selectedLeadData = pinned;
      }
      leadsList = pinned == null ? <LeadData>[] : <LeadData>[pinned];
      _listVersion++;
      ApiService.clearAnalyticsCacheForPrefix('/lead');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<GetAllLeadBloc>().add(
                RefreshAllLeadEv(clearOfflineCache: true),
              );
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadLeads(forceRefresh: false);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didUpdateWidget(covariant LeadWithManager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedLead != oldWidget.selectedLead) {
      _updateSelectedLeadData();
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    if (widget.alwaysRefreshFromServer) {
      _loadLeads(forceRefresh: true);
    }
  }

  void _loadLeads({required bool forceRefresh}) {
    if (forceRefresh) {
      ApiService.clearAnalyticsCacheForPrefix('/lead');
      setState(() {
        // Оставляем выбранного клиента в списке, пока грузится новая страница.
        // Пустой список пересоздавал дропдаун без значения, и поле «Клиент» очищалось.
        final pinned = _pinnedLead();
        if (pinned != null) {
          selectedLeadData = pinned;
        }
        leadsList = pinned == null ? <LeadData>[] : <LeadData>[pinned];
        _ignoreStaleSuccess = true;
        _listVersion++;
      });
      context.read<GetAllLeadBloc>().add(
            RefreshAllLeadEv(clearOfflineCache: true),
          );
      return;
    }
    final state = context.read<GetAllLeadBloc>().state;
    if (state is GetAllLeadSuccess) {
      leadsList = state.dataLead.result ?? [];
      _updateSelectedLeadData();
    }
    if (state is! GetAllLeadSuccess) {
      context.read<GetAllLeadBloc>().add(GetAllLeadEv());
    }
  }

  void _updateSelectedLeadData() {
    final selectedId = widget.selectedLead;
    if (selectedId == null || selectedId.isEmpty) {
      selectedLeadData = null;
      return;
    }

    for (final lead in leadsList) {
      if (!_sameLeadId(lead, selectedId)) continue;

      // Тот же клиент уже стоит в поле. Повторно не сообщаем родителю,
      // иначе форма заказа может заново перезаписать связанные поля.
      if (selectedLeadData?.id != lead.id) {
        selectedLeadData = lead;
        widget.onSelectLead(lead);
      } else {
        selectedLeadData = lead;
      }
      return;
    }

    // Клиента нет на первой странице. Не обнуляем уже выбранное значение.
  }

  Future<CustomDropdownPaginatedResponse<LeadData>> _searchLeads(
    String query,
    int page,
  ) async {
    final response = await _apiService.getLeadPage(
      page,
      search: query,
      bypassCache: widget.alwaysRefreshFromServer,
    );
    final items = response.result ?? <LeadData>[];
    final pagination = response.pagination;

    return CustomDropdownPaginatedResponse<LeadData>(
      items: items,
      hasMore: (pagination?.currentPage ?? page) <
          (pagination?.totalPages ??
              (items.length >= _pageSize ? page + 1 : page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    //print('LeadWithManager: Building with selectedLeadData: ${selectedLeadData?.id}');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showLabel) ...[
          Text(
            AppLocalizations.of(context)!.translate('lead'),
            style: context.appTextStyles.bodyMd.copyWith(
              fontWeight: FontWeight.w500,
              color: context.appColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
        ],
        BlocBuilder<GetAllLeadBloc, GetAllLeadState>(
          builder: (context, state) {
            //print('LeadWithManager: BlocBuilder state: $state');
            if (state is GetAllLeadLoading) {
              _ignoreStaleSuccess = false;
            } else if (state is GetAllLeadSuccess && !_ignoreStaleSuccess) {
              // Копия, чтобы не менять кэш блока, когда добавляем выбранного клиента.
              leadsList = List<LeadData>.from(state.dataLead.result ?? []);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                final beforeId = selectedLeadData?.id;
                _updateSelectedLeadData();
                if (selectedLeadData?.id != beforeId) {
                  setState(() {});
                }
              });
            }

            final dropdownItems = _dropdownItems();
            final pinnedLead = _pinnedLead();

            return CustomDropdown<LeadData>.searchRequestPaginated(
              key: ValueKey(
                'lead_manager_${_listVersion}_${pinnedLead?.id ?? 'none'}',
              ),
              paginatedRequest: _searchLeads,
              futureRequestDelay: const Duration(milliseconds: 350),
              closeDropDownOnClearFilterSearch: true,
              items: dropdownItems,
              searchHintText: AppLocalizations.of(context)!.translate('search'),
              overlayHeight: 400,
              enabled: true,
              decoration: CustomDropdownDecoration(
                closedFillColor: context.appColors.fieldBackground,
                expandedFillColor: context.appColors.surfacePrimary,
                closedBorder: AppFieldStyle.dropdownBorder(
                  context,
                  hasError: widget.hasError,
                ),
                closedErrorBorder: AppFieldStyle.dropdownBorder(
                  context,
                  hasError: true,
                ),
                closedBorderRadius: AppFieldStyle.radius,
                closedErrorBorderRadius: AppFieldStyle.radius,
                expandedBorder: AppFieldStyle.dropdownBorder(context),
                expandedBorderRadius: AppFieldStyle.radius,
                errorStyle: AppFieldStyle.errorTextStyle(context),
                searchFieldDecoration: SearchFieldDecoration(
                  fillColor: context.appColors.fieldBackground,
                  hintStyle: context.appTextStyles.bodyMd.copyWith(
                    fontWeight: FontWeight.w500,
                    color: context.appColors.textSecondary,
                  ),
                  textStyle: context.appTextStyles.bodyMd.copyWith(
                    fontWeight: FontWeight.w500,
                    color: context.appColors.textPrimary,
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: context.appColors.textSecondary,
                  ),
                  suffixIcon: (onClear) => IconButton(
                    onPressed: onClear,
                    icon: Icon(
                      Icons.close_rounded,
                      color: context.appColors.textSecondary,
                    ),
                  ),
                  border: AppFieldStyle.outline(context),
                  focusedBorder: AppFieldStyle.outline(context, focused: true),
                ),
              ),
              listItemBuilder: (context, item, isSelected, onItemSelect) {
                return _buildLeadInfo(item);
              },
              headerBuilder: (context, selectedItem, enabled) {
                // Во время обновления списка оставляем имя клиента.
                // Раньше здесь показывалась подсказка «Выберите клиента»,
                // и заполненное поле выглядело пустым.
                return _buildLeadInfo(
                  selectedItem,
                  phoneFontSize: 11,
                );
              },
              hintBuilder: (context, hint, enabled) => Text(
                AppLocalizations.of(context)!.translate('select_client'),
                style: context.appTextStyles.bodyMd.copyWith(
                  fontWeight: FontWeight.w500,
                  color: context.appColors.textSecondary,
                ),
              ),
              excludeSelected: false,
              initialItem: pinnedLead,
              validator: (value) {
                if (value == null) {
                  return AppLocalizations.of(context)!.translate('field_required');
                }
                return null;
              },
              onChanged: (value) {
                if (value != null) {
                  //print('LeadWithManager: User selected lead: ${value.id}, managerId: ${value.managerId}');
                  widget.onSelectLead(value);
                  setState(() {
                    selectedLeadData = value;
                    //print('LeadWithManager: Updated selectedLeadData to: ${value.id}');
                  });
                  FocusScope.of(context).unfocus();
                }
              },
            );
          },
        ),
      ],
    );
  }
}
