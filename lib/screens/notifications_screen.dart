import 'package:crm_task_manager/core/festive/festive_refresh_indicator.dart';
import 'dart:async';
import 'dart:convert';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:html/parser.dart' show parse;
import 'package:crm_task_manager/bloc/messaging/messaging_cubit.dart';
import 'package:crm_task_manager/bloc/notifications/notifications_bloc.dart';
import 'package:crm_task_manager/bloc/notifications/notifications_event.dart';
import 'package:crm_task_manager/bloc/notifications/notifications_state.dart';
import 'package:crm_task_manager/custom_widget/animation.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/main.dart';
import 'package:crm_task_manager/models/chat/chats_model.dart';
import 'package:crm_task_manager/models/notification/notifications_model.dart';
import 'package:crm_task_manager/models/deal/deal_model.dart';
import 'package:crm_task_manager/screens/chats/chat_sms_screen.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_title_resolver.dart';
import 'package:crm_task_manager/screens/absence/absence_detail_view.dart';
import 'package:crm_task_manager/screens/deal/tabBar/deal_details_screen.dart';
import 'package:crm_task_manager/screens/event/event_details/event_details_screen.dart';
import 'package:crm_task_manager/screens/home_screen.dart';
import 'package:crm_task_manager/screens/my-task/my_task_details/my_task_details_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/helpful_empty_state.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/screens/task/task_details/task_details_screen.dart';
import 'package:crm_task_manager/api/service/http/socket_inspector.dart';
import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Функция для удаления HTML тегов и получения чистого текста
String _stripHtmlTags(String html) {
  if (!html.contains('<') || !html.contains('>')) {
    return html; // Если нет HTML тегов, возвращаем как есть
  }

  try {
    final document = parse(html);
    return document.body?.text ?? html.replaceAll(RegExp(r'<[^>]*>'), '');
  } catch (e) {
    // Если парсинг не удался, используем регулярное выражение
    return html.replaceAll(RegExp(r'<[^>]*>'), '').trim();
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  _NotificationsScreenState createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late NotificationBloc notificationBloc;
  final ScrollController _scrollController = ScrollController();
  bool _isLoadingMore = false;

  // ✅ КРИТИЧНО: Один экземпляр ApiService для всего экрана
  late final ApiService _apiService;
  bool _isApiServiceInitialized = false;

  @override
  void initState() {
    super.initState();
    notificationBloc = BlocProvider.of<NotificationBloc>(context);
    notificationBloc.add(FetchNotifications());

    // ✅ КРИТИЧНО: Инициализируем ApiService один раз
    _initializeApiService();

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoadingMore &&
          !notificationBloc.allNotificationsFetched) {
        _isLoadingMore = true;
        debugPrint('📄 [PAGINATION] Загрузка следующей страницы');

        notificationBloc.add(FetchMoreNotifications(
            notificationBloc.state is NotificationDataLoaded
                ? (notificationBloc.state as NotificationDataLoaded).currentPage
                : 1));
      }
    });
  }

// ✅ НОВЫЙ МЕТОД: Получаем имя из socket presence
  Future<String?> _getChatNameFromSocket(int chatId,
      {String? chatUniqueId}) async {
    try {
      // Используем uniqueId если доступен, иначе chatId
      final chatIdentifier = chatUniqueId ?? chatId.toString();
      debugPrint(
          '🔌 Getting chat name from socket for chatIdentifier: $chatIdentifier (uniqueId: $chatUniqueId, chatId: $chatId)');

      final prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');
      String userId = prefs.getString('userID').toString();

      if (token == null) {
        debugPrint('❌ No token available');
        return null;
      }

      final enteredDomainMap = await ApiService().getEnteredDomain();
      String? enteredMainDomain = enteredDomainMap['enteredMainDomain'];
      String? enteredDomain = enteredDomainMap['enteredDomain'];
      String? verifiedDomain = await ApiService().getVerifiedDomain();

      if (enteredMainDomain == null || enteredDomain == null) {
        if (verifiedDomain != null && verifiedDomain.isNotEmpty) {
          enteredMainDomain = verifiedDomain.split('-back.').last;
          enteredDomain = verifiedDomain.split('-back.').first;
        } else {
          debugPrint('❌ No domain configuration');
          return null;
        }
      }

      final customOptions = PusherChannelsOptions.custom(
        uriResolver: (metadata) =>
            Uri.parse('wss://soketi.$enteredMainDomain/app/app-key'),
        metadata: PusherChannelsOptionsMetadata.byDefault(),
      );

      final tempSocketClient = createLoggedPusherClient(
          options: customOptions,
          connectionErrorHandler:
              (exception, StackTrace trace, void Function() refresh) {});

      final channelName = 'presence-chat.$chatIdentifier';
      final presenceChannel = tempSocketClient.presenceChannel(
        channelName,
        authorizationDelegate:
            EndpointAuthorizableChannelTokenAuthorizationDelegate
                .forPresenceChannel(
          authorizationEndpoint: Uri.parse(
              'https://$enteredDomain-back.$enteredMainDomain/broadcasting/auth'),
          headers: {
            'Authorization': 'Bearer $token',
            'X-Tenant': '$enteredDomain-back',
          },
        ),
      );

      String? otherUserName;
      final completer = Completer<String?>();

      // Слушаем событие успешной подписки
      final subscription =
          presenceChannel.bind('pusher:subscription_succeeded').listen((event) {
        try {
          debugPrint('✅ Socket subscription succeeded: ${event.data}');
          final data = json.decode(event.data);

          // Пример данных: {"presence":{"ids":["11","8"],"hash":{"8":{"id":8,"name":"Дилшодчон"},"11":{"id":11,"name":"Баховаддинхон"}},"count":2}}
          final presence = data['presence'];

          if (presence != null && presence['hash'] != null) {
            final hash = presence['hash'] as Map<String, dynamic>;
            debugPrint('📊 Socket presence hash: $hash');
            debugPrint('📊 Current userId: $userId');

            // Находим ДРУГОГО участника (не текущего пользователя)
            for (var entry in hash.entries) {
              final participantId = entry.key;
              final participantData = entry.value;

              debugPrint(
                  '   Checking participant ID: $participantId, name: ${participantData['name']}');

              if (participantId != userId) {
                otherUserName = participantData['name'];
                debugPrint(
                    '✅ Found OTHER user: $otherUserName (ID: $participantId)');
                completer.complete(otherUserName);
                return;
              }
            }

            // Если не нашли другого пользователя, берем первого
            if (otherUserName == null && hash.isNotEmpty) {
              final firstUser = hash.values.first;
              otherUserName = firstUser['name'];
              debugPrint('⚠️ Taking first user as fallback: $otherUserName');
              completer.complete(otherUserName);
            } else {
              completer.complete(null);
            }
          } else {
            debugPrint('❌ No presence hash in socket data');
            completer.complete(null);
          }
        } catch (e, stackTrace) {
          debugPrint('❌ Error parsing socket presence: $e');
          debugPrint('StackTrace: $stackTrace');
          completer.complete(null);
        }
      });

      // Обработка ошибок подключения
      tempSocketClient.onConnectionEstablished.listen((_) {
        debugPrint('🔌 Socket connected for presence check');
        presenceChannel.subscribeIfNotUnsubscribed();
      });

      await tempSocketClient.connect();

      // Ждем максимум 3 секунды
      final result = await completer.future.timeout(
        Duration(seconds: 3),
        onTimeout: () {
          debugPrint('⏱️ Socket presence timeout');
          return null;
        },
      );

      // Очистка
      subscription.cancel();
      tempSocketClient.dispose();

      return result;
    } catch (e, stackTrace) {
      debugPrint('❌ Socket error: $e');
      debugPrint('StackTrace: $stackTrace');
      return null;
    }
  }

  // ✅ НОВЫЙ МЕТОД: Инициализация ApiService
  Future<void> _initializeApiService() async {
    try {
      debugPrint('🔧 Initializing ApiService for NotificationsScreen...');
      _apiService = ApiService();
      await _apiService.initialize();
      _isApiServiceInitialized = true;
      debugPrint('✅ ApiService initialized: baseUrl = ${_apiService.baseUrl}');
    } catch (e) {
      debugPrint('❌ Failed to initialize ApiService: $e');
      _isApiServiceInitialized = false;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    debugPrint('🔄 [REFRESH] Обновление списка уведомлений');
    notificationBloc.add(FetchNotifications());
    return Future.delayed(Duration(milliseconds: 1500));
  }

  void _navigateToHomeScreen() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => HomeScreen()),
      (route) => false,
    );
  }

  void _clearAllNotifications() async {
    debugPrint('🗑️ [DELETE ALL] Запрос на удаление всех уведомлений');

    // Проверяем, есть ли уведомления
    if (notificationBloc.state is NotificationDataLoaded) {
      final currentState = notificationBloc.state as NotificationDataLoaded;
      if (currentState.notifications.isEmpty) {
        debugPrint('⚠️ Нет уведомлений для удаления');
        if (mounted) {
          showCustomSnackBar(
            context: context,
            message: AppLocalizations.of(context)!
                    .translate('no_notifications_to_delete') ??
                'Нет уведомлений для удаления',
            isSuccess: false,
          );
        }
        return;
      }
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: context.appColors.surfacePrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: context.appColors.warning,
                size: 28,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.translate('confirm_delete') ??
                      'Подтверждение',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: context.appColors.textPrimary,
                    fontFamily: 'Gilroy',
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            AppLocalizations.of(context)!
                    .translate('delete_all_notifications_message') ??
                'Вы уверены, что хотите удалить все уведомления? Это действие нельзя отменить.',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              color: context.appColors.textSecondary,
              fontFamily: 'Gilroy',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: Text(
                AppLocalizations.of(context)!.translate('cancel') ?? 'Отмена',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.appColors.textSecondary,
                  fontFamily: 'Gilroy',
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appColors.buttonDangerBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: Text(
                AppLocalizations.of(context)!.translate('delete') ?? 'Удалить',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontFamily: 'Gilroy',
                ),
              ),
            ),
          ],
        );
      },
    );

    // ✅ ЕСЛИ ПОЛЬЗОВАТЕЛЬ ПОДТВЕРДИЛ - УДАЛЯЕМ
    if (confirmed == true) {
      debugPrint('✅ Пользователь подтвердил удаление');

      notificationBloc.add(DeleteAllNotification());

      // Обновляем флаг в SharedPreferences
      SharedPreferences.getInstance().then((prefs) {
        prefs.setBool('hasNewNotification', false);
      });
    } else {
      debugPrint('❌ Пользователь отменил удаление');
    }
  }

  List<_NoticeRow> _groupNotifications(List<Notifications> source) {
    final sorted = [...source]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rows = <_NoticeRow>[];
    var hasToday = false;
    var hasEarlier = false;
    for (final item in sorted) {
      final local = item.createdAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final isToday = day == today;
      if (isToday && !hasToday) {
        rows.add(const _NoticeRow.header('notifications_today'));
        hasToday = true;
      }
      if (!isToday && !hasEarlier) {
        rows.add(const _NoticeRow.header('notifications_earlier'));
        hasEarlier = true;
      }
      rows.add(_NoticeRow.item(item));
    }
    return rows;
  }

  // Одна и та же круглая кнопка для назад, корзины и дома.
  // Раньше «назад» растягивалась на всю шапку, а значки были 18 и 22.
  Widget _headerIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: colors.backgroundSecondary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: colors.iconPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textStyles = context.appTextStyles;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 0,
        toolbarHeight: 78,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            color: colors.surfacePrimary.withValues(alpha: 0.94),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(28),
            ),
            border: Border.all(
              color: colors.borderSubtle.withValues(alpha: 0.55),
            ),
            boxShadow: context.appShadows.card,
          ),
        ),
        title: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _headerIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.translate('notifications'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyles.titleLg.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _headerIconButton(
                icon: Icons.delete_outline_rounded,
                onTap: _clearAllNotifications,
              ),
              const SizedBox(width: 8),
              _headerIconButton(
                icon: Icons.home_rounded,
                onTap: _navigateToHomeScreen,
              ),
            ],
          ),
        ),
      ),
      body: BlocListener<NotificationBloc, NotificationState>(
        listener: (context, state) {
          if (state is NotificationDataLoaded) {
            _isLoadingMore = false;
            debugPrint(
                '✅ [STATE] Данные загружены, всего: ${state.notifications.length}');
            debugPrint(
                '📊 [STATE] Все загружено: ${notificationBloc.allNotificationsFetched}');
          } else if (state is NotificationError) {
            _isLoadingMore = false;
            debugPrint('❌ [STATE] Ошибка: ${state.message}');
          }

          final successCodes = [200, 201, 204, 429];

          if (state is NotificationSuccess) {
            final ok = state.statusCode != null &&
                successCodes.contains(state.statusCode);
            showCustomSnackBar(
              context: context,
              message: state.message,
              isSuccess: ok,
            );
          } else if (state is NotificationDeleted) {
            final ok = state.statusCode != null &&
                successCodes.contains(state.statusCode);
            showCustomSnackBar(
              context: context,
              message: ok
                  ? AppLocalizations.of(context)!
                      .translate('all_notifications_deleted_successfully')
                  : state.message,
              isSuccess: ok,
            );
          } else if (state is NotificationError) {
            showCustomSnackBar(
              context: context,
              message: state.message,
              isSuccess: false,
            );
          }
        },
        child: BlocBuilder<NotificationBloc, NotificationState>(
          builder: (context, state) {
            debugPrint("🔄 [BUILD] Состояние BLoC: ${state.runtimeType}");

            if (state is NotificationLoading) {
              debugPrint("🔄 [BUILD] Показываем начальную загрузку");
              return Center(
                child: PlayStoreImageLoading(
                  size: 72,
                  duration: const Duration(milliseconds: 950),
                ),
              );
            } else if (state is NotificationError) {
              debugPrint("❌ [BUILD] Ошибка: ${state.message}");
              return FestiveRefreshIndicator(
                color: colors.buttonPrimaryBg,
                backgroundColor: colors.surfacePrimary,
                onRefresh: _onRefresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.28),
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 56,
                      color: colors.textMuted,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: textStyles.bodyMd.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: ElevatedButton(
                        onPressed: _onRefresh,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.buttonPrimaryBg,
                          foregroundColor: colors.buttonPrimaryFg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        child: const Text('Повторить'),
                      ),
                    ),
                  ],
                ),
              );
            } else if (state is NotificationDeleted) {
              return FestiveRefreshIndicator(
                color: colors.buttonPrimaryBg,
                backgroundColor: colors.surfacePrimary,
                onRefresh: _onRefresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.4),
                    HelpfulEmptyState.section(
                      l10n: AppLocalizations.of(context)!,
                      icon: Icons.notifications_none_rounded,
                      titleKey: 'empty_notifications_title',
                    ),
                  ],
                ),
              );
            } else if (state is NotificationDataLoaded) {
              final notifications = state.notifications;
              final isAllLoaded = notificationBloc.allNotificationsFetched;

              debugPrint(
                  "✅ [BUILD] Уведомлений: ${notifications.length}, все загружено: $isAllLoaded");

              final entries = _groupNotifications(notifications);
              return FestiveRefreshIndicator(
                color: colors.buttonPrimaryBg,
                backgroundColor: colors.surfacePrimary,
                onRefresh: _onRefresh,
                child: notifications.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        children: [
                          SizedBox(
                            height: MediaQuery.sizeOf(context).height * 0.16,
                          ),
                          HelpfulEmptyState.section(
                            l10n: AppLocalizations.of(context)!,
                            icon: Icons.notifications_none_rounded,
                            titleKey: 'empty_notifications_title',
                          ),
                        ],
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        // Первая строка — «Прочитать все», чтобы не сжимать шапку.
                        itemCount: entries.length + 1 + (isAllLoaded ? 0 : 1),
                        padding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 16),
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.buttonPrimaryBg,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _clearAllNotifications,
                                child: Text(
                                  AppLocalizations.of(context)!
                                      .translate('notifications_read_all'),
                                  style: textStyles.bodyMd.copyWith(
                                    color: colors.buttonPrimaryBg,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            );
                          }
                          final entryIndex = index - 1;
                          if (entryIndex == entries.length) {
                            if (!isAllLoaded && _isLoadingMore) {
                              debugPrint(
                                  "🔄 [BUILD] Показываем индикатор пагинации");
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Center(child: PlayStoreImageLoading()),
                              );
                            } else if (!isAllLoaded) {
                              return const SizedBox(height: 50);
                            } else {
                              return const SizedBox.shrink();
                            }
                          }

                          final entry = entries[entryIndex];
                          if (entry.notification == null) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8, top: 4),
                              child: Text(
                                AppLocalizations.of(context)!
                                    .translate(entry.titleKey!),
                                style: textStyles.bodySm.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          }
                          final notification = entry.notification!;

                          return Dismissible(
                            key: Key(notification.id.toString()),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: colors.buttonDangerBg,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: context.appShadows.card,
                              ),
                              alignment: Alignment.centerRight,
                              child: const Icon(Icons.delete,
                                  color: Colors.white, size: 24),
                            ),
                            onDismissed: (direction) {
                              debugPrint(
                                  "🗑️ [DELETE] Удаление уведомления ID: ${notification.id}");
                              setState(() {
                                notifications.removeWhere(
                                  (item) => item.id == notification.id,
                                );
                              });
                              notificationBloc
                                  .add(DeleteNotification(notification.id));
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: colors.surfacePrimary
                                    .withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.borderSubtle
                                      .withValues(alpha: 0.7),
                                ),
                                boxShadow: context.appShadows.card,
                              ),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: colors.surfaceAccent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.notifications,
                                    color: colors.buttonPrimaryBg,
                                    size: 22,
                                  ),
                                ),
                                title: Text(
                                  _getNotificationTitle(
                                      context, notification.type),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 6),
                                    Text(
                                      _stripHtmlTags(notification.message),
                                      maxLines: 2,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w400,
                                        color: colors.textSecondary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      softWrap: true,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Text(
                                          DateFormat('dd.MM.yyyy HH:mm').format(
                                              notification.createdAt
                                                  .add(Duration(hours: 5))),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: 'Gilroy',
                                            color: colors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                onTap: () {
                                  debugPrint(
                                      "🔔 [TAP] Нажатие на уведомление ID: ${notification.id}, тип: ${notification.type}");
                                  navigateToScreen(notification.type,
                                      notification.id, notification.modelId);
                                },
                              ),
                            ),
                          );
                        },
                      ),
              );
            }

            debugPrint("⚠️ [BUILD] Неизвестное состояние");
            return Container();
          },
        ),
      ),
    );
  }

  String _getNotificationTitle(BuildContext context, String type) {
    final localizations = AppLocalizations.of(context)!;

    switch (type) {
      case 'message':
        return localizations.translate('new_message');
      case 'dealDeadLineNotification':
        return localizations.translate('deal_reminder');
      case 'notice':
        return localizations.translate('note_reminder');
      case 'task':
        return localizations.translate('task_new');
      case 'taskFinished':
        return localizations.translate('task_closed');
      case 'taskOutDated':
        return localizations.translate('task_deadline_reminder');
      case 'lead':
        return localizations.translate('task_deadline_reminder');
      case 'myTaskOutDated':
        return localizations.translate('my_task_overdue_reminder');
      case 'absence_request':
        return localizations.translate('absence_notification');
      case 'updateLeadStatus':
        return localizations.translate('lead_status_changed');
      default:
        return type;
    }
  }

  Future<void> navigateToScreen(
      String type, int notificationId, int chatId) async {
    debugPrint('════════════════════════════════════════════════════════');
    debugPrint('🔔 navigateToScreen STARTED');
    debugPrint('type: $type, notificationId: $notificationId, chatId: $chatId');
    debugPrint('════════════════════════════════════════════════════════');

    // ✅ КРИТИЧНО: Проверяем инициализацию ApiService
    if (!_isApiServiceInitialized) {
      debugPrint('⚠️ ApiService not initialized, initializing now...');
      await _initializeApiService();

      if (!_isApiServiceInitialized) {
        debugPrint('❌ Failed to initialize ApiService, aborting navigation');
        if (mounted) {
          showCustomSnackBar(
            context: context,
            message: 'Ошибка инициализации. Попробуйте снова.',
            isSuccess: false,
          );
        }
        return;
      }
    }

    try {
      if (type == 'message') {
        debugPrint('📱 Processing MESSAGE type notification');

        // ✅ ПОКАЗЫВАЕМ LOADER
        showDialog(
          context: context,
          barrierDismissible: false,
          barrierColor: Colors.black26,
          builder: (context) {
            return Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.appColors.surfacePrimary,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: context.appShadows.floating,
                ),
                child: PlayStoreImageLoading(
                  size: 54,
                  duration: const Duration(milliseconds: 950),
                ),
              ),
            );
          },
        );

        try {
          debugPrint('📡 Calling getChatById($chatId)...');
          debugPrint(
              '📡 Using ApiService with baseUrl: ${_apiService.baseUrl}');

          final getChatById = await _apiService.getChatById(chatId);
          debugPrint('✅ getChatById completed: type=${getChatById.type}');

          // ✅ НЕ ЗАКРЫВАЕМ LOADER ЗДЕСЬ, если это corporate без данных
          bool shouldCloseLoader = true;

          Widget? chatScreen;
          String chatName = '';
          String endPointInTab = '';

          if (getChatById.type == "lead" ||
              getChatById.type == "task" ||
              getChatById.type == "corporate") {
            endPointInTab = getChatById.type!;
            final prefs = await SharedPreferences.getInstance();
            chatName = await ChatTitleResolver.resolve(
              apiService: _apiService,
              chat: getChatById,
              currentUserId: prefs.getString('userID'),
            );

            if (ChatTitleResolver.isPlaceholder(chatName) &&
                getChatById.type == 'corporate') {
              shouldCloseLoader = false;
              try {
                final socketName = await _getChatNameFromSocket(
                  chatId,
                  chatUniqueId: getChatById.uniqueId,
                );
                chatName = ChatTitleResolver.clean(socketName) ?? chatName;
              } catch (e) {
                debugPrint('❌ Error getting socket name: $e');
              }
              shouldCloseLoader = true;
            }

            if (ChatTitleResolver.isPlaceholder(chatName)) {
              chatName = endPointInTab == 'lead'
                  ? 'Лид #$chatId'
                  : endPointInTab == 'task'
                      ? 'Задача #$chatId'
                      : 'Корпоративный чат';
            }

            debugPrint('🎯 FINAL chatName: "$chatName"');

            chatScreen = ChatSmsScreen(
              chatItem: Chats(
                id: chatId,
                uniqueId: getChatById.uniqueId,
                image: '',
                name: chatName,
                channel: getChatById.channelName,
                lastMessage: "",
                messageType: "",
                createDate: "",
                unreadCount: 0,
                canSendMessage: getChatById.canSendMessage,
                chatUsers: const [],
                type: getChatById.type,
                group: getChatById.group,
              ).toChatItem(),
              chatId: chatId,
              chatUniqueId: getChatById.uniqueId,
              endPointInTab: endPointInTab,
              canSendMessage: getChatById.canSendMessage,
            );
          }

          // ✅ ЗАКРЫВАЕМ LOADER только если нужно
          if (shouldCloseLoader && mounted) {
            Navigator.of(context).pop();
            debugPrint('✅ Loader closed');
          }

          if (chatScreen != null) {
            debugPrint('🚀 Pushing chat screen to navigator...');
            debugPrint(
                '📋 Chat details: name="$chatName", endPoint="$endPointInTab"');

            await navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => BlocProvider(
                  create: (context) => MessagingCubit(ApiService()),
                  child: chatScreen!,
                ),
              ),
            );

            debugPrint('✅ Navigation completed successfully');

            if (mounted) {
              debugPrint('🗑️ Removing notification from list');
              setState(() {
                (notificationBloc.state as NotificationDataLoaded)
                    .notifications
                    .removeWhere(
                        (notification) => notification.id == notificationId);
              });
              notificationBloc.add(DeleteNotification(notificationId));
              debugPrint('✅ Notification removed');
            }
          } else {
            debugPrint(
                '❌ chatScreen is NULL - unknown chat type: ${getChatById.type}');
          }
        } catch (e, stackTrace) {
          debugPrint('❌ ERROR in message navigation: $e');
          debugPrint('StackTrace: $stackTrace');

          if (mounted) {
            try {
              Navigator.of(context).pop(); // Закрываем loader при ошибке
            } catch (_) {}
          }

          if (e.toString().contains('404')) {
            if (mounted) {
              showCustomSnackBar(
                context: context,
                message: 'Ресурс не найден.',
                isSuccess: false,
              );
            }
          }
        }
      } else if (type == 'task' ||
          type == 'taskFinished' ||
          type == 'taskOutDated') {
        debugPrint('📋 Processing TASK type notification');

        showDialog(
          context: context,
          barrierDismissible: false,
          barrierColor: Colors.black26,
          builder: (context) {
            return Center(
              child: Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CircularProgressIndicator(
                  color: Color(0xff1E2E52),
                ),
              ),
            );
          },
        );

        try {
          debugPrint('📡 Calling getTaskById($chatId)...');
          final taskDetails = await _apiService.getTaskById(chatId);
          debugPrint('✅ getTaskById completed: name=${taskDetails.name}');

          if (mounted) {
            Navigator.of(context).pop();
          }

          debugPrint('🚀 Pushing task screen to navigator...');
          await navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => TaskDetailsScreen(
                taskId: chatId.toString(),
                taskName: taskDetails.name,
                taskStatus: '',
                statusId: 1,
                taskNumber: 0,
                customFields: [],
              ),
            ),
          );

          debugPrint('✅ Task navigation completed');

          if (mounted) {
            debugPrint('🗑️ Removing notification from list');
            setState(() {
              (notificationBloc.state as NotificationDataLoaded)
                  .notifications
                  .removeWhere(
                      (notification) => notification.id == notificationId);
            });
            notificationBloc.add(DeleteNotification(notificationId));
            debugPrint('✅ Notification removed');
          }
        } catch (e, stackTrace) {
          debugPrint('❌ ERROR in task navigation: $e');
          debugPrint('StackTrace: $stackTrace');

          if (mounted) {
            try {
              Navigator.of(context).pop();
            } catch (_) {}
          }
        }
      } else if (type == 'notice' || type == 'event' || type == 'eventId') {
        // Напоминание о событии: modelId — это id события, не лида.
        debugPrint('📅 Processing EVENT notification, noticeId=$chatId');

        if (chatId == 0) {
          debugPrint('❌ Invalid notice id, skip navigation');
        } else {
          debugPrint('🚀 Pushing event screen to navigator...');
          await navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => EventDetailsScreen(
                noticeId: chatId,
              ),
            ),
          );
        }

        debugPrint('✅ Event navigation completed');

        if (mounted) {
          debugPrint('🗑️ Removing notification from list');
          setState(() {
            (notificationBloc.state as NotificationDataLoaded)
                .notifications
                .removeWhere(
                    (notification) => notification.id == notificationId);
          });
          notificationBloc.add(DeleteNotification(notificationId));
          debugPrint('✅ Notification removed');
        }
      } else if (type == 'dealDeadLineNotification') {
        debugPrint('💼 Processing DEAL type notification');

        List<DealCustomField> defaultCustomFields = [
          DealCustomField(id: 1, key: '', value: ''),
          DealCustomField(id: 2, key: '', value: ''),
        ];

        debugPrint('🚀 Pushing deal screen to navigator...');
        await navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => DealDetailsScreen(
              dealId: chatId.toString(),
              dealName: '',
              sum: '',
              dealStatus: '',
              statusId: 1,
            ),
          ),
        );

        debugPrint('✅ Deal navigation completed');

        if (mounted) {
          debugPrint('🗑️ Removing notification from list');
          setState(() {
            (notificationBloc.state as NotificationDataLoaded)
                .notifications
                .removeWhere(
                    (notification) => notification.id == notificationId);
          });
          notificationBloc.add(DeleteNotification(notificationId));
          debugPrint('✅ Notification removed');
        }
      } else if (type == 'lead' || type == 'updateLeadStatus') {
        debugPrint('👤 Processing LEAD type notification');

        debugPrint('🚀 Pushing lead screen to navigator...');
        await navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => LeadDetailsScreen(
              leadId: chatId.toString(),
              leadName: '',
              leadStatus: '',
              statusId: 1,
            ),
          ),
        );

        debugPrint('✅ Lead navigation completed');

        if (mounted) {
          debugPrint('🗑️ Removing notification from list');
          setState(() {
            (notificationBloc.state as NotificationDataLoaded)
                .notifications
                .removeWhere(
                    (notification) => notification.id == notificationId);
          });
          notificationBloc.add(DeleteNotification(notificationId));
          debugPrint('✅ Notification removed');
        }
      } else if (type == 'myTaskOutDated') {
        debugPrint('📋 Processing MY TASK type notification');

        debugPrint('🚀 Pushing my task screen to navigator...');
        await navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => MyTaskDetailsScreen(
              taskId: chatId.toString(),
              taskName: '',
              taskStatus: '',
              statusId: 1,
              taskNumber: 0,
            ),
          ),
        );

        debugPrint('✅ MyTask navigation completed');

        if (mounted) {
          debugPrint('🗑️ Removing notification from list');
          setState(() {
            (notificationBloc.state as NotificationDataLoaded)
                .notifications
                .removeWhere(
                    (notification) => notification.id == notificationId);
          });
          notificationBloc.add(DeleteNotification(notificationId));
          debugPrint('✅ Notification removed');
        }
      } else if (type.toLowerCase().replaceAll('-', '_') == 'absence_request') {
        // modelId заявки приходит третьим аргументом navigateToScreen.
        if (chatId <= 0) {
          if (mounted) {
            showCustomSnackBar(
              context: context,
              message: AppLocalizations.of(context)!
                  .translate('absence_unavailable'),
              isSuccess: false,
            );
          }
        } else {
          await navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => AbsenceDetailScreen(requestId: chatId),
            ),
          );
          if (mounted) {
            setState(() {
              (notificationBloc.state as NotificationDataLoaded)
                  .notifications
                  .removeWhere(
                      (notification) => notification.id == notificationId);
            });
            notificationBloc.add(DeleteNotification(notificationId));
          }
        }
      } else {
        debugPrint('❓ Unknown notification type: $type');
      }

      debugPrint('════════════════════════════════════════════════════════');
      debugPrint('✅ navigateToScreen COMPLETED');
      debugPrint('════════════════════════════════════════════════════════');
    } catch (e, stackTrace) {
      debugPrint('════════════════════════════════════════════════════════');
      debugPrint('❌ CRITICAL ERROR in navigateToScreen');
      debugPrint('════════════════════════════════════════════════════════');
      debugPrint('Error: $e');
      debugPrint('StackTrace: $stackTrace');
      debugPrint('════════════════════════════════════════════════════════');
    }
  }
}

class _NoticeRow {
  final String? titleKey;
  final Notifications? notification;

  const _NoticeRow.header(this.titleKey) : notification = null;

  const _NoticeRow.item(this.notification) : titleKey = null;
}
