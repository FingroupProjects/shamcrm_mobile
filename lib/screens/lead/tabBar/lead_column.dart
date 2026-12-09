import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'package:crm_task_manager/screens/lead/lead_cache.dart';
import 'package:crm_task_manager/models/lead/lead_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/lead/lead_bloc.dart';
import 'package:crm_task_manager/bloc/lead/lead_event.dart';
import 'package:crm_task_manager/bloc/lead/lead_state.dart';
import 'package:crm_task_manager/custom_widget/animation.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_add_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_card.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/nav_list_padding.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';

class LeadColumn extends StatefulWidget {
  final int statusId;
  final String title;
  final Function(int) onStatusId;
  final bool isLeadScreenTutorialCompleted;

  const LeadColumn({
    required this.statusId,
    required this.title,
    required this.onStatusId,
    required this.isLeadScreenTutorialCompleted,
    Key? key,
  }) : super(key: key);

  @override
  _LeadColumnState createState() => _LeadColumnState();
}

class _LeadColumnState extends State<LeadColumn> {
  bool _hasPermissionToAddLead = false;
  bool _isSwitch = false;
  final ApiService _apiService = ApiService();
  final ScrollController _scrollController = ScrollController();
  late LeadBloc _leadBloc;

  final GlobalKey keyLeadCard = GlobalKey();
  final GlobalKey keyStatusDropdown = GlobalKey();
  final GlobalKey keyFloatingActionButton = GlobalKey();

  bool _isTutorialShown = false;
  bool _isTutorialInProgress = false;
  int _tutorialStep = 0;
  bool _isInitialized = false;
  String? _lastShownErrorMessage;

  @override
  void initState() {
    super.initState();
    _checkPermission();
    _loadFeatureState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _leadBloc = context.read<LeadBloc>();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted) return;
    final bloc = _leadBloc;
    if (!_scrollController.hasClients ||
        bloc.allLeadsFetched ||
        bloc.isFetching) {
      return;
    }

    final state = bloc.state;
    if (state is! LeadDataLoaded || state.isLoadingMore) return;

    final threshold = _scrollController.position.maxScrollExtent - 200;
    if (_scrollController.position.pixels < threshold) return;

    bloc.add(FetchMoreLeads(widget.statusId, state.currentPage));
  }

  Future<void> _loadFeatureState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isSwitch = prefs.getBool('switchContact') ?? false;
    });
  }

  Future<void> _checkPermission() async {
    try {
      final hasPermission = await _apiService.hasPermission('lead.create');
      setState(() {
        _hasPermissionToAddLead = hasPermission;
      });
    } catch (e) {
      setState(() {
        _hasPermissionToAddLead = false;
      });
    }
  }

  Future<void> _completeTutorialAsync() async {
    try {
      await _apiService.markPageCompleted("leads", "index");
    } catch (e) {
      debugPrint('LeadColumn: Error marking page completed: $e');
    }
  }

  Future<void> _onRefresh() async {
    if (!mounted) return;
    _leadBloc.add(FetchLeadStatuses(forceRefresh: true));
    _leadBloc.add(FetchLeads(widget.statusId, ignoreCache: true));
  }

  Widget _buildLeadsList(List<Lead> leads) {
    if (leads.isNotEmpty) {
      if (!_isInitialized &&
          !_isTutorialShown &&
          !widget.isLeadScreenTutorialCompleted) {
        _isInitialized = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // _startTutorialLogic();
        });
      }

      return ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: paddingAboveNav(
          context,
          base: const EdgeInsets.only(top: 8, bottom: 96),
        ),
        itemCount: leads.length +
            ((_leadBloc.state is LeadDataLoaded &&
                    (_leadBloc.state as LeadDataLoaded).isLoadingMore)
                ? 1
                : 0),
        itemBuilder: (context, index) {
          final state = _leadBloc.state;
          if (state is LeadDataLoaded &&
              state.isLoadingMore &&
              index >= leads.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: PlayStoreImageLoading(
                  size: 56.0,
                  duration: Duration(milliseconds: 1000),
                ),
              ),
            );
          }
          final lead = leads[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: LeadCard(
              key: index == 0 ? keyLeadCard : null,
              dropdownStatusKey: index == 0 ? keyStatusDropdown : null,
              lead: lead,
              title: widget.title,
              statusId: widget.statusId,
              onStatusUpdated: () async {
                final newStatusId = lead.statusId;
                if (newStatusId != widget.statusId) {
                  await LeadCache.moveLeadToStatus(
                      lead, widget.statusId, newStatusId);
                  await LeadCache.updateLeadCountTemporary(
                      widget.statusId, newStatusId);
                  if (mounted) {
                    _leadBloc.add(RestoreCountsFromCache());
                  }
                }
              },
              onStatusId: widget.onStatusId,
            ),
          );
        },
      );
    }

    if (!_isInitialized &&
        !_isTutorialShown &&
        !widget.isLeadScreenTutorialCompleted) {
      _isInitialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // _startTutorialLogic();
      });
    }

    final l10n = AppLocalizations.of(context)!;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 32),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.16),
        HelpfulEmptyState(
          icon: Icons.people_outline_rounded,
          title: l10n.translate('empty_leads_title'),
          subtitle: l10n.translate('empty_leads_subtitle'),
          actionLabel: _hasPermissionToAddLead
              ? l10n.translate('empty_leads_action')
              : null,
          onAction: _hasPermissionToAddLead
              ? () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => LeadAddScreen(
                        statusId: widget.statusId,
                      ),
                    ),
                  );
                }
              : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!context.mounted) {
      return HelpfulEmptyState.loading();
    }
    final colors = context.appColors;
    final textStyles = context.appTextStyles;
    debugPrint('LeadColumn: Building for statusId: ${widget.statusId}');
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FestiveRefreshIndicator(
        onRefresh: _onRefresh,
        color: colors.buttonPrimaryBg,
        backgroundColor: colors.surfacePrimary,
        child: BlocBuilder<LeadBloc, LeadState>(
          bloc: _leadBloc,
          builder: (context, state) {
            debugPrint('LeadColumn: BlocBuilder state: ${state.runtimeType}');

            if (state is LeadLoading) {
              return HelpfulEmptyState.loading();
            }

            if (state is LeadDataLoaded) {
              _lastShownErrorMessage = null;
              final leads = state.leads
                  .where((l) => l.statusId == widget.statusId)
                  .toList();
              debugPrint(
                  'LeadColumn: Filtered ${leads.length} leads for status ${widget.statusId}');

              if (leads.isNotEmpty) {
                return _buildLeadsList(leads);
              }

              final readyForThisStatus = HelpfulEmptyState.isReadyForStatus(
                isFetching: _leadBloc.isFetching,
                completedStatusId: _leadBloc.lastCompletedFetchStatusId,
                statusId: widget.statusId,
              );
              if (!readyForThisStatus) {
                return HelpfulEmptyState.loading();
              }

              return _buildLeadsList(const <Lead>[]);
            }

            if (state is LeadError) {
              final bool isCurrentRoute = context.mounted &&
                  (ModalRoute.of(context)?.isCurrent ?? true);

              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;

                if (isCurrentRoute && _lastShownErrorMessage != state.message) {
                  _lastShownErrorMessage = state.message;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(context)!.translate(state.message),
                        style: textStyles.bodyMd.copyWith(
                          fontFamily: 'Gilroy',
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: colors.textInverse,
                        ),
                      ),
                      backgroundColor: colors.error,
                      behavior: SnackBarBehavior.floating,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              });

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.35),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        state.message,
                        textAlign: TextAlign.center,
                        style: textStyles.bodyMd.copyWith(
                          fontFamily: 'Gilroy',
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        _leadBloc.add(
                          FetchLeads(widget.statusId, ignoreCache: true),
                        );
                      },
                      child: Text(
                        'Повторить',
                        style: textStyles.labelMd.copyWith(
                          fontFamily: 'Gilroy',
                          color: colors.buttonPrimaryBg,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return const Center(
              child: PlayStoreImageLoading(
                size: 80.0,
                duration: Duration(milliseconds: 1000),
              ),
            );
          },
        ),
      ),
    );
  }
}
