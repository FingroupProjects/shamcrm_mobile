import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../custom_widget/animation.dart';
import '../../../../core/theme/helpers/theme_context_extension.dart';
import '../../../../models/page_2/openings/client_openings_model.dart';
import '../../../../bloc/page_2_BLOC/openings/client/client_openings_bloc.dart';
import '../../../../bloc/page_2_BLOC/openings/client/client_openings_event.dart';
import '../../../../bloc/page_2_BLOC/openings/client/client_openings_state.dart';
import '../../../../screens/profile/languages/app_localizations.dart';
import 'client_card.dart';
import 'client_details.dart';
import '../opening_delete_dialog.dart';

class ClientContent extends StatefulWidget {
  const ClientContent({super.key});

  @override
  State<ClientContent> createState() => _ClientContentState();
}

class _ClientContentState extends State<ClientContent> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels <
        _scrollController.position.maxScrollExtent - 200) {
      return;
    }
    context.read<ClientOpeningsBloc>().add(LoadMoreClientOpenings());
  }

  Future<void> _onRefresh() async {
    context.read<ClientOpeningsBloc>().add(LoadClientOpenings());
    await context.read<ClientOpeningsBloc>().stream.firstWhere(
          (state) =>
              state is! ClientOpeningsLoading ||
              state is ClientOpeningsLoaded ||
              state is ClientOpeningsError,
        );
  }

  Widget _buildClientList(
    List<ClientOpening> clients, {
    required bool hasReachedMax,
  }) {
    final colors = context.appColors;
    return FestiveRefreshIndicator(
      onRefresh: _onRefresh,
      color: colors.buttonPrimaryBg,
      child: ListView.separated(
        controller: _scrollController,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: clients.length + (hasReachedMax ? 0 : 1),
        itemBuilder: (context, index) {
          if (index >= clients.length) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(
                child: PlayStoreImageLoading(size: 48),
              ),
            );
          }
          return ClientCard(
            client: clients[index],
            onClick: (client) {
              final bloc = context.read<ClientOpeningsBloc>();

              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => BlocProvider.value(
                    value: bloc,
                    child: ClientOpeningDetailsScreen(
                      opening: client,
                    ),
                  ),
                ),
              );
            },
            onLongPress: (client) {
              // Handle client long press
            },
            onDelete: (client) {
              final bloc = context.read<ClientOpeningsBloc>();
              showDialog(
                context: context,
                builder: (dialogContext) => OpeningDeleteDialog(
                  openingId: client.id ?? 0,
                  openingType: OpeningType.client,
                  onConfirmDelete: () {
                    bloc.add(
                      DeleteClientOpening(id: client.id ?? 0),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final localizations = AppLocalizations.of(context)!;
    final colors = context.appColors;

    return FestiveRefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height - 200,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.person_outline,
                    size: 64,
                    color: Color(0xff8D97AD),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    localizations.translate('no_clients'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localizations.translate('no_clients_description'),
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: PlayStoreImageLoading(
        size: 80,
      ),
    );
  }

  Widget _buildErrorState(String message) {
    final localizations = AppLocalizations.of(context)!;
    final colors = context.appColors;

    return FestiveRefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height - 200,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.error.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Color(0xffEF4444),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        localizations.translate('error_loading_dialog'),
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff1E2E52),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 14,
                          color: Color(0xff64748B),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          context
                              .read<ClientOpeningsBloc>()
                              .add(LoadClientOpenings());
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.buttonPrimaryBg,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          localizations.translate('retry'),
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ClientOpeningsBloc, ClientOpeningsState>(
      listener: (context, state) {
        // Обработка успешного удаления
        if (state is ClientOpeningDeleteSuccess) {
          showCustomSnackBar(
            context: context,
            message: AppLocalizations.of(context)
                    ?.translate('deleted_successfully') ??
                'Успешно удалено',
            isSuccess: true,
          );
        }

        // Обработка операционных ошибок через snackbar
        if (state is ClientOpeningsOperationError) {
          showCustomSnackBar(
            context: context,
            message: state.message,
            isSuccess: false,
          );
          // Refresh data after delete error
          context.read<ClientOpeningsBloc>().add(LoadClientOpenings());
        }
      },
      builder: (context, state) {
        // Если это операционная ошибка, показываем предыдущее состояние
        if (state is ClientOpeningsOperationError) {
          state = state.previousState;
        }

        debugPrint("ClientOpeningsState: $state");

        if (state is ClientOpeningsLoading) {
          return _buildLoadingState();
        } else if (state is ClientOpeningsError) {
          return _buildErrorState(state.message);
        } else if (state is ClientOpeningsLoaded) {
          if (state.clients.isEmpty) {
            return _buildEmptyState();
          }
          return _buildClientList(
            state.clients,
            hasReachedMax: state.hasReachedMax,
          );
        }

        return _buildEmptyState();
      },
    );
  }
}

// Helper function for snackbar
void showCustomSnackBar({
  required BuildContext context,
  required String message,
  required bool isSuccess,
}) {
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
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      backgroundColor: isSuccess ? Colors.green : Colors.red,
      elevation: 3,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      duration: Duration(seconds: isSuccess ? 2 : 3),
    ),
  );
}
