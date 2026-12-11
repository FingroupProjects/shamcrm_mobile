import 'dart:async';
import 'package:crm_task_manager/utils/user_friendly_error.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:crm_task_manager/bloc/chats/chats_bloc.dart';
import 'package:crm_task_manager/bloc/chats/delete_message/delete_message_bloc.dart';
import 'package:crm_task_manager/bloc/chats/delete_message/delete_message_event.dart';
import 'package:crm_task_manager/bloc/chats/delete_message/delete_message_state.dart';
import 'package:crm_task_manager/bloc/cubit/listen_sender_file_cubit.dart';
import 'package:crm_task_manager/bloc/cubit/listen_sender_text_cubit.dart';
import 'package:crm_task_manager/bloc/cubit/listen_sender_voice_cubit.dart';
import 'package:crm_task_manager/bloc/chat_dialog/chat_dialog_cubit.dart';
import 'package:crm_task_manager/bloc/messaging/messaging_cubit.dart';
import 'package:crm_task_manager/models/chat/chat_dialog.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_dialog_event_chip.dart';
import 'package:crm_task_manager/models/chat/chatGetId_model.dart';
import 'package:crm_task_manager/models/common/integration_model.dart';
import 'package:crm_task_manager/utils/active_chat_tracker.dart';
import 'package:crm_task_manager/services/message_cache_service.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chatById_screen.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chatById_task_screen.dart';
import 'package:crm_task_manager/screens/chats/chat_appearance.dart';
import 'package:crm_task_manager/screens/chats/chat_appearance_sheet.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/image_message_bubble.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_html_formatter.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/input_field.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/location_message_bubble.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/media_group_message_bubble.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/ai_message_rating_bar.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_ai_settings_sheet.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/pin_lead_screen.dart';
import 'package:crm_task_manager/utils/ai_integration_store.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/profile_corporate_screen.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/profile_user_corporate.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_title_resolver.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/telegram_chat_app_bar.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/voice_message_bubble.dart';
import 'package:crm_task_manager/widgets/snackbar_widget.dart';
import 'package:crm_task_manager/services/chat_draft_store.dart';
import 'package:crm_task_manager/services/chat_read_marker.dart';
import 'package:crm_task_manager/services/user_realtime_socket.dart';
import 'package:crm_task_manager/services/chat_voice_catalog.dart';
import 'package:crm_task_manager/services/chat_voice_player_service.dart';
import 'package:crm_task_manager/screens/chats/pin_message_widget.dart';
import 'package:crm_task_manager/screens/chats/location_picker_screen.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/global_fun.dart';
import 'package:crm_task_manager/api/service/http/socket_inspector.dart';
import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:html/parser.dart' show parse;
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:crm_task_manager/app/analytics/clarity_host.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/api/service/chats/api_service_chats.dart';
import 'package:crm_task_manager/api/service/chats/message_reaction_api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/custom_widget/custom_chat_styles.dart';
import 'package:crm_task_manager/models/chat/message_reaction_model.dart';
import 'package:crm_task_manager/services/chat_heartbeat_service.dart';
import 'package:crm_task_manager/services/chat_unread_counter_service.dart';
import 'package:crm_task_manager/services/chat_file_send_service.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chats_items.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_media_preview_sheet.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/chat_file_utils.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/file_message_bubble.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/message_bubble.dart';
import 'package:crm_task_manager/models/chat/chats_model.dart';
import 'package:crm_task_manager/models/chat/edited_message_socket_payload.dart';
import 'package:crm_task_manager/services/chat_media_download_manager.dart';
import 'package:crm_task_manager/widgets/full_video_screen_viewer.dart';
import 'package:crm_task_manager/utils/global_value.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/premium_haptic_wrapper.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/premium_context_menu.dart';
import 'package:crm_task_manager/screens/chats/delete_message.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:table_calendar/table_calendar.dart';

class ChatSmsScreen extends StatefulWidget {
  final ChatItem chatItem;
  final int chatId;
  final String? chatUniqueId;
  final String endPointInTab;
  final bool canSendMessage;
  final String? initialChannelName;
  /// Имя интеграции из списка чатов, если сервер его уже прислал.
  final String? initialIntegrationName;
  /// Лид для первого WhatsApp через Green API, когда чата ещё нет.
  final int? leadId;
  final bool isPendingGreenApiChat;
  final ApiService apiService = ApiService();
  final ApiServiceDownload apiServiceDownload = ApiServiceDownload();

  ChatSmsScreen({
    super.key,
    required this.chatItem,
    required this.chatId,
    this.chatUniqueId,
    required this.endPointInTab,
    required this.canSendMessage,
    this.initialChannelName,
    this.initialIntegrationName,
    this.leadId,
    this.isPendingGreenApiChat = false,
  });

  @override
  State<ChatSmsScreen> createState() => _ChatSmsScreenState();
}

class _ChatSmsScreenState extends State<ChatSmsScreen>
    with WidgetsBindingObserver {
  // Имя интеграции, которое уже видели. Повторный вход не ждёт сеть.
  static final Map<int, String> _rememberedIntegrationNames = {};
  final ItemScrollController _scrollControllerMessage = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();
  final ChatComposerController _messageController = ChatComposerController();
  final TextEditingController _searchController = TextEditingController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FocusNode _focusNode = FocusNode();
  final FocusNode _searchFocusNode = FocusNode();
  WebSocket? _webSocket;
  late StreamSubscription<ChannelReadEvent>? chatSubscribtion;
  PusherChannelsClient? socketClient;
  final ApiService apiService = ApiService();
  // Empty until async init finishes; cached messages may render first.
  String baseUrl = '';
  String? _voiceCatalogKey;
  bool _canCreateChat = false;
  bool _isRequestInProgress = false;
  int? _highlightedMessageId;
  bool _isMenuOpen = false;
  bool _isSearching = false;
  String? _searchQuery;
  Timer? _searchDebounce;
  String? integrationUsername;
  // null — карточка чата ещё не пришла. false — integration именно null.
  bool? _leadIntegrationAttached;
  String? channelName;
  ChatAdvertising? _chatAdvertising;
  // Состояние ИИ по чату: paused=true значит выключено (в UI показываем инверсию).
  bool _isAiPaused = false;
  bool _isAiFollowupPaused = false;
  // «Закрыть диалог»: только для лидов, видимость решает ChatDialogCubit.
  late final ChatDialogCubit _dialogCubit = ChatDialogCubit(
    apiService: widget.apiService,
    chatId: widget.chatId,
  );
  // Новое сообщение в закрытом диалоге — повод перечитать dialog_status.
  int? _lastNewestMessageIdForDialog;
  // Перерисовка ленты, когда пришли «Диалог #N создан / закрыт».
  StreamSubscription<List<ChatDialogTimelineEvent>>? _dialogTimelineSub;
  // Один POST readMessages на один up_to_message_id, даже если UI зовёт пачкой.
  final List<StreamSubscription<dynamic>> _sharedUserSubscriptions = [];
  late final ChatReadMarker _readMarker = ChatReadMarker(
    send: (messageId) =>
        widget.apiService.readMessages(widget.chatId, messageId),
  );
  bool _isRecordingInProgress = false;
  String? referralBody;
  ChatsBloc? _chatsBloc;
  MessagingCubit?
      _messagingCubit; // Сохраняем ссылку на MessagingCubit для использования в dispose
  final ActiveChatTracker _chatTracker =
      ActiveChatTracker(); // ✅ ДОБАВЛЕНО: Трекер активного чата
  final MessageCacheService _cacheService =
      MessageCacheService(); // ✅ ДОБАВЛЕНО: Сервис кэширования сообщений
  bool _isDisposing =
      false; // ✅ Флаг для предотвращения двойного вызова dispose
  bool _isAttachmentPickerOpen = false;
  bool _isLoadingFromCache = false; // ✅ Флаг загрузки из кэша
  bool _isLoadingFromApi = false; // ✅ Флаг загрузки с API
  String? _cachedCompanionName; // Кэшированное имя собеседника
  bool? _isGroupChat; // Флаг, является ли чат группой
  String _myDisplayName = '';
  String? _instagramResponseType; // direct | comment
  final Set<int> _expandedPostIds = {};
  final MessageReactionApiService _reactionApi = MessageReactionApiService();
  final ChatFileSendService _chatFileSendService = ChatFileSendService();
  bool _isNearBottom = true;
  String? _stickyDateLabel;
  bool _isLoadingOlderFromScroll = false;
  final Set<int> _pendingScrollButtonMessageIds = <int>{};
  final Set<int> _pendingMessageReconciliationIds = <int>{};
  final List<Message> _queuedSocketMessagesDuringSend = <Message>[];
  ChatAppearanceData _chatAppearance = ChatAppearanceData.defaults();

  int get _pendingNewMessagesCount => _pendingScrollButtonMessageIds.length;

  bool get _shouldShowScrollToBottomButton => !_isNearBottom;

  String get _headerChatName {
    return ChatTitleResolver.clean(_cachedCompanionName) ??
        ChatTitleResolver.clean(widget.chatItem.name) ??
        '';
  }

  bool get _canUseReactionsInCurrentChat {
    final isLeadWith24hRestriction =
        widget.endPointInTab == 'lead' && !widget.canSendMessage;
    return !isLeadWith24hRestriction && !_isInstagramCommentChannel;
  }

  bool get _isInstagramCommentChannel {
    final name = channelName ?? '';
    return name.contains('instagram_comment');
  }

  /// Пустой WhatsApp: чата нет, первое сообщение создаст его на сервере.
  bool get _isPendingGreenApiChat {
    return widget.isPendingGreenApiChat &&
        (widget.leadId ?? 0) > 0 &&
        widget.chatId <= 0;
  }

  Future<void> _showInstagramResponseTypePicker(Message? message) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.appColors.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        final localizations = AppLocalizations.of(context)!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading:
                      Icon(Icons.reply, color: context.appColors.textPrimary),
                  title: Text(localizations.translate('reply_as_comment')),
                  onTap: () => Navigator.pop(context, 'comment'),
                ),
                ListTile(
                  leading:
                      Icon(Icons.send, color: context.appColors.textPrimary),
                  title: Text(localizations.translate('reply_in_direct')),
                  onTap: () => Navigator.pop(context, 'direct'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null) return;
    setState(() {
      _instagramResponseType = selected;
    });

    if (message != null) {
      _focusNode.requestFocus();
      context.read<MessagingCubit>().setReplyMessage(message);
    }
  }

  // Локальные реакции для мгновенного UI-обновления после тапа.
  final Map<int, List<MessageReaction>> _localReactions = {};
  final Map<String, DateTime> _recentReactionEventFingerprints = {};
  final Map<String, DateTime> _recentReactionSemanticFingerprints = {};

  // Локальные оценки ИИ-сообщений ('good'/'bad') для мгновенного UI.
  final Map<int, String> _localRatings = {};

  Message _messageWithLocalReactions(Message message) {
    final localReactions = _localReactions[message.id];
    final localRating = _localRatings[message.id];
    // Накладываем и локальные реакции, и локальную оценку ИИ.
    if (localReactions == null && localRating == null) {
      return message;
    }
    return message.copyWith(
      reactions: localReactions ?? message.reactions,
      rating: localRating ?? message.rating,
    );
  }

  List<MessageReaction> _applyReactionOptimistically({
    required List<MessageReaction> current,
    required String emoji,
    required bool shouldAdd,
    String? currentMyEmoji,
  }) {
    final updated = List<MessageReaction>.from(current);

    if (shouldAdd) {
      // Гарантируем правило: у текущего пользователя только 1 реакция на сообщение.
      for (int i = updated.length - 1; i >= 0; i--) {
        final reaction = updated[i];
        final isCurrentMyReaction =
            currentMyEmoji != null && reaction.emoji == currentMyEmoji;
        if (!isCurrentMyReaction || reaction.emoji == emoji) continue;

        final nextCount = reaction.count - 1;
        if (nextCount <= 0) {
          updated.removeAt(i);
        } else {
          updated[i] = reaction.copyWith(
            count: nextCount,
            isMyReaction: false,
          );
        }
      }
    }

    final index = updated.indexWhere((reaction) => reaction.emoji == emoji);

    if (shouldAdd) {
      if (index == -1) {
        updated.add(
          MessageReaction(
            emoji: emoji,
            count: 1,
            users: const [],
            isMyReaction: true,
          ),
        );
      } else {
        final reaction = updated[index];
        updated[index] = reaction.copyWith(
          count: reaction.count + (reaction.isMyReaction ? 0 : 1),
          isMyReaction: true,
        );
      }
      return updated;
    }

    if (index == -1) {
      return updated;
    }

    final reaction = updated[index];
    final isCurrentMyReaction =
        currentMyEmoji != null && reaction.emoji == currentMyEmoji;
    final nextCount = reaction.count - (isCurrentMyReaction ? 1 : 0);

    if (nextCount <= 0) {
      updated.removeAt(index);
    } else {
      updated[index] = reaction.copyWith(
        count: nextCount,
        isMyReaction: false,
      );
    }

    return updated;
  }

  List<MessageReaction> _normalizeSingleMyReaction(
    List<MessageReaction> reactions, {
    String? preferredMyEmoji,
  }) {
    final normalized = List<MessageReaction>.from(reactions);

    String? selectedMyEmoji = preferredMyEmoji;
    if (selectedMyEmoji == null ||
        !normalized.any((reaction) => reaction.emoji == selectedMyEmoji)) {
      for (final reaction in normalized) {
        if (reaction.isMyReaction) {
          selectedMyEmoji = reaction.emoji;
          break;
        }
      }
    }

    if (selectedMyEmoji == null) {
      return normalized;
    }

    for (int i = normalized.length - 1; i >= 0; i--) {
      final reaction = normalized[i];
      if (!reaction.isMyReaction || reaction.emoji == selectedMyEmoji) continue;

      final nextCount = reaction.count - 1;
      if (nextCount <= 0) {
        normalized.removeAt(i);
      } else {
        normalized[i] = reaction.copyWith(
          count: nextCount,
          isMyReaction: false,
        );
      }
    }

    return normalized;
  }

  bool _isMyReactionCandidate(
    MessageReaction reaction, {
    required String myName,
  }) {
    if (reaction.isMyReaction) return true;

    final myId = userID.value.trim();
    final normalizedMyName = myName.trim().toLowerCase();
    final normalizedNotifierName = (userName.value ?? '').trim().toLowerCase();

    for (final user in reaction.users) {
      if (myId.isNotEmpty && user.id > 0 && user.id.toString() == myId) {
        return true;
      }

      final reactionUserName = user.name.trim().toLowerCase();
      if (reactionUserName.isEmpty) continue;

      if (normalizedMyName.isNotEmpty &&
          (reactionUserName == normalizedMyName ||
              reactionUserName.contains(normalizedMyName) ||
              normalizedMyName.contains(reactionUserName))) {
        return true;
      }

      if (normalizedNotifierName.isNotEmpty &&
          (reactionUserName == normalizedNotifierName ||
              reactionUserName.contains(normalizedNotifierName) ||
              normalizedNotifierName.contains(reactionUserName))) {
        return true;
      }
    }

    return false;
  }

  Future<void> _toggleMessageReaction(Message message, String emoji) async {
    if (!_canUseReactionsInCurrentChat) return;
    if (message.id <= 0) return;

    final effectiveMessage = _messageWithLocalReactions(message);
    final previousReactions = effectiveMessage.reactions;
    final myName = await _getMyDisplayName();
    MessageReaction? currentMyReaction;
    for (final reaction in previousReactions) {
      if (_isMyReactionCandidate(reaction, myName: myName)) {
        currentMyReaction = reaction;
        break;
      }
    }
    final isMyReaction = previousReactions.any(
      (reaction) =>
          reaction.emoji == emoji &&
          _isMyReactionCandidate(reaction, myName: myName),
    );
    final optimisticReactions = _normalizeSingleMyReaction(
      _applyReactionOptimistically(
        current: previousReactions,
        emoji: emoji,
        shouldAdd: !isMyReaction,
        currentMyEmoji: currentMyReaction?.emoji,
      ),
      preferredMyEmoji: isMyReaction ? null : emoji,
    );

    setState(() {
      _localReactions[message.id] = optimisticReactions;
    });

    try {
      if (isMyReaction) {
        await _reactionApi.sendReaction(
          chatId: widget.chatId,
          messageId: message.id,
          reaction: emoji,
          remove: true,
        );
      } else {
        if (currentMyReaction != null && currentMyReaction.emoji != emoji) {
          await _reactionApi.sendReaction(
            chatId: widget.chatId,
            messageId: message.id,
            reaction: currentMyReaction.emoji,
            remove: true,
          );
        }

        await _reactionApi.sendReaction(
          chatId: widget.chatId,
          messageId: message.id,
          reaction: emoji,
          remove: false,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _localReactions[message.id] = previousReactions;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!
                .translate('failed_to_update_reaction'),
          ),
          backgroundColor: context.appColors.error,
        ),
      );
    }
  }

  /// Оценка ответа ИИ пальцем вверх/вниз.
  /// Для плохой оценки сначала спрашиваем причину (необязательно).
  /// Оптимистично обновляем UI, при ошибке откатываем оценку назад.
  Future<void> _rateAiMessage(Message message, String rating) async {
    if (message.id <= 0) return;

    String? reason;
    if (rating == 'bad') {
      final result = await showAiRatingReasonSheet(context);
      if (!mounted) return;
      // null => пользователь закрыл шторку, оценку не ставим.
      if (result == null) return;
      reason = result.isEmpty ? null : result;
    }

    final previousRating = message.rating;

    setState(() {
      _localRatings[message.id] = rating;
    });

    try {
      await widget.apiService.rateMessage(message.id, rating, reason: reason);
    } catch (e) {
      if (!mounted) return;
      // Откат оценки на прежнее значение.
      setState(() {
        if (previousRating == null) {
          _localRatings.remove(message.id);
        } else {
          _localRatings[message.id] = previousRating;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.translate('ai_rating_error'),
          ),
          backgroundColor: context.appColors.error,
        ),
      );
    }
  }

  bool _shouldSkipDuplicateReactionEvent({
    required String eventName,
    required String payload,
  }) {
    final now = DateTime.now();
    _recentReactionEventFingerprints.removeWhere(
      (_, ts) => now.difference(ts).inSeconds > 8,
    );

    final fingerprint = '$eventName|${payload.trim()}';
    if (_recentReactionEventFingerprints.containsKey(fingerprint)) {
      return true;
    }
    _recentReactionEventFingerprints[fingerprint] = now;
    return false;
  }

  bool _shouldSkipDuplicateReactionSemantically(Map<String, dynamic> payload) {
    final now = DateTime.now();
    _recentReactionSemanticFingerprints.removeWhere(
      (_, ts) => now.difference(ts).inSeconds > 4,
    );

    final messageId = _parseMessageIdFromReactionEvent(payload);
    final emoji = _parseReactionEmojiFromPayload(payload);
    final removed = _parseReactionRemovedFromPayload(payload);
    if (messageId == null || emoji == null || emoji.isEmpty) {
      return false;
    }

    final semanticKey = '$messageId|$emoji|$removed';
    if (_recentReactionSemanticFingerprints.containsKey(semanticKey)) {
      return true;
    }

    _recentReactionSemanticFingerprints[semanticKey] = now;
    return false;
  }

  Future<void> _processReactionSocketEvent({
    required String eventName,
    required String channel,
    required String payload,
    required String logPrefix,
  }) async {
    if (_shouldSkipDuplicateReactionEvent(
        eventName: eventName, payload: payload)) {
      debugPrint('⏭️ [SOCKET] $logPrefix duplicate reaction event skipped');
      return;
    }

    debugPrint('🔔 [SOCKET] $logPrefix $eventName RECEIVED');

    try {
      if (payload.trim().isEmpty) {
        context
            .read<MessagingCubit>()
            .refreshLatestPage(widget.chatId, chatType: widget.endPointInTab);
        return;
      }
      final decoded = json.decode(payload);
      if (decoded is! Map) {
        context
            .read<MessagingCubit>()
            .refreshLatestPage(widget.chatId, chatType: widget.endPointInTab);
        return;
      }
      final normalizedPayload =
          _coerceReactionPayload(Map<String, dynamic>.from(decoded));
      if (_shouldSkipDuplicateReactionSemantically(normalizedPayload)) {
        debugPrint(
            '⏭️ [SOCKET] $logPrefix duplicate semantic reaction skipped');
        return;
      }
      _handleMessageReactedEvent(normalizedPayload);
    } catch (e) {
      debugPrint('❌ [SOCKET] $logPrefix $eventName parse error: $e');
      context
          .read<MessagingCubit>()
          .refreshLatestPage(widget.chatId, chatType: widget.endPointInTab);
    }
  }

  List<StreamSubscription<dynamic>> _bindReactionAliasesToChannel({
    required dynamic channel,
    required String channelName,
    required List<String> reactionEventAliases,
    required String logPrefix,
  }) {
    final subscriptions = <StreamSubscription<dynamic>>[];
    for (final reactionEvent in reactionEventAliases) {
      subscriptions.add(channel.bind(reactionEvent).listen((event) async {
        await _processReactionSocketEvent(
          eventName: reactionEvent,
          channel: channelName,
          payload: event.data,
          logPrefix: logPrefix,
        );
      }));
    }
    return subscriptions;
  }

  List<MessageReaction> _parseReactionsFromDynamic(dynamic source) {
    if (source is List) {
      return source
          .whereType<Map>()
          .map((item) =>
              MessageReaction.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }

    if (source is Map) {
      final List<MessageReaction> parsed = [];
      source.forEach((emojiKey, value) {
        if (value is! Map) return;
        final data = Map<String, dynamic>.from(value);

        final countRaw = data['count'];
        final count = countRaw is int
            ? countRaw
            : int.tryParse(countRaw?.toString() ?? '') ?? 0;

        final usersRaw = data['users'];
        final List<ReactionUser> users = [];
        if (usersRaw is List) {
          for (final user in usersRaw) {
            if (user is Map) {
              users.add(ReactionUser.fromJson(Map<String, dynamic>.from(user)));
            } else if (user is String) {
              users.add(ReactionUser(id: 0, name: user));
            }
          }
        }

        parsed.add(
          MessageReaction(
            emoji: emojiKey.toString(),
            count: count,
            users: users,
            isMyReaction: data['is_my_reaction'] == true,
          ),
        );
      });
      return parsed;
    }
    return const [];
  }

  int? _parseMessageIdFromReactionEvent(Map<String, dynamic> payload) {
    final dto = payload['dto'];
    final dtoProperties = (dto is Map) ? dto['properties'] : null;
    final candidates = [
      payload['message_id'],
      payload['id'],
      (payload['message'] is Map) ? payload['message']['id'] : null,
      (payload['data'] is Map) ? payload['data']['message_id'] : null,
      (payload['data'] is Map && payload['data']['message'] is Map)
          ? payload['data']['message']['id']
          : null,
      (dtoProperties is Map) ? dtoProperties['message_id'] : null,
    ];

    for (final value in candidates) {
      if (value is int) return value;
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  List<MessageReaction> _parseReactionsFromReactionEvent(
      Map<String, dynamic> payload) {
    final topSummary = _parseReactionsFromDynamic(payload['reactions_summary']);
    if (topSummary.isNotEmpty || payload['reactions_summary'] is Map) {
      return topSummary;
    }

    final direct = _parseReactionsFromDynamic(payload['reactions']);
    if (direct.isNotEmpty) return direct;

    final message = payload['message'];
    if (message is Map) {
      final nested = _parseReactionsFromDynamic(message['reactions']);
      if (nested.isNotEmpty) return nested;
    }

    final data = payload['data'];
    if (data is Map) {
      final summary = _parseReactionsFromDynamic(data['reactions_summary']);
      if (summary.isNotEmpty || data['reactions_summary'] is Map) {
        return summary;
      }

      final dataDirect = _parseReactionsFromDynamic(data['reactions']);
      if (dataDirect.isNotEmpty) return dataDirect;
      if (data['message'] is Map) {
        final dataNested =
            _parseReactionsFromDynamic(data['message']['reactions']);
        if (dataNested.isNotEmpty) return dataNested;
      }
    }

    return const [];
  }

  Map<String, dynamic> _coerceReactionPayload(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is String && data.trim().isNotEmpty) {
      try {
        final decoded = json.decode(data);
        if (decoded is Map) {
          final merged = Map<String, dynamic>.from(payload);
          merged['data'] = Map<String, dynamic>.from(decoded);
          return merged;
        }
      } catch (_) {}
    }
    return payload;
  }

  String? _parseReactionEmojiFromPayload(Map<String, dynamic> payload) {
    final dto = payload['dto'];
    final dtoProperties = (dto is Map) ? dto['properties'] : null;
    final candidates = [
      payload['reaction'],
      payload['emoji'],
      (payload['data'] is Map) ? payload['data']['reaction'] : null,
      (payload['data'] is Map) ? payload['data']['emoji'] : null,
      (dtoProperties is Map) ? dtoProperties['reaction'] : null,
      (dtoProperties is Map) ? dtoProperties['emoji'] : null,
    ];

    for (final value in candidates) {
      final emoji = value?.toString().trim() ?? '';
      if (emoji.isNotEmpty) return emoji;
    }
    return null;
  }

  bool _parseReactionRemovedFromPayload(Map<String, dynamic> payload) {
    final dto = payload['dto'];
    final dtoProperties = (dto is Map) ? dto['properties'] : null;
    final candidates = [
      payload['removed'],
      payload['remove'],
      (payload['data'] is Map) ? payload['data']['removed'] : null,
      (payload['data'] is Map) ? payload['data']['remove'] : null,
      (dtoProperties is Map) ? dtoProperties['removed'] : null,
      (dtoProperties is Map) ? dtoProperties['remove'] : null,
    ];

    for (final value in candidates) {
      if (value is bool) return value;
      if (value is int) return value == 1;
      if (value is String) {
        final lower = value.toLowerCase();
        if (lower == 'true' || lower == '1') return true;
        if (lower == 'false' || lower == '0') return false;
      }
    }
    return false;
  }

  Message? _findMessageByIdInState(int messageId) {
    final state = context.read<MessagingCubit>().state;
    if (state is! MessagesCollectionState) return null;
    final source = state.messages;
    for (final message in source) {
      if (message.id == messageId) return message;
    }
    return null;
  }

  List<MessageReaction> _applySocketReactionDelta({
    required List<MessageReaction> current,
    required String emoji,
    required bool removed,
  }) {
    final updated = List<MessageReaction>.from(current);
    final index = updated.indexWhere((reaction) => reaction.emoji == emoji);

    if (removed) {
      if (index == -1) return updated;
      final reaction = updated[index];
      final nextCount = reaction.count - 1;
      if (nextCount <= 0) {
        updated.removeAt(index);
      } else {
        updated[index] = reaction.copyWith(count: nextCount);
      }
      return updated;
    }

    if (index == -1) {
      updated.add(
        MessageReaction(
          emoji: emoji,
          count: 1,
          users: const [],
          isMyReaction: false,
        ),
      );
      return updated;
    }

    final reaction = updated[index];
    updated[index] = reaction.copyWith(count: reaction.count + 1);
    return updated;
  }

  static const List<String> _messageEditedEventAliases = [
    'chat.messageEdited',
    '.chat.messageEdited',
    'chat.message_edited',
    '.chat.message_edited',
    'MessageEdited',
    '.MessageEdited',
  ];

  List<StreamSubscription<dynamic>> _bindMessageEditedAliasesToChannel({
    required dynamic channel,
    required String channelName,
    required String logPrefix,
  }) {
    final subscriptions = <StreamSubscription<dynamic>>[];
    for (final eventName in _messageEditedEventAliases) {
      subscriptions.add(channel.bind(eventName).listen((event) async {
        await _processMessageEditedSocketEvent(
          eventName: eventName,
          channel: channelName,
          payload: event.data,
          logPrefix: logPrefix,
        );
      }));
    }
    return subscriptions;
  }

  Future<void> _processMessageEditedSocketEvent({
    required String eventName,
    required String channel,
    required String payload,
    required String logPrefix,
  }) async {
    debugPrint('✏️ [SOCKET] $logPrefix $eventName RECEIVED');

    try {
      if (payload.trim().isEmpty) {
        debugPrint('⚠️ [SOCKET] $logPrefix $eventName: empty payload');
        return;
      }

      final decoded = json.decode(payload);
      if (decoded is! Map) {
        debugPrint('⚠️ [SOCKET] $logPrefix $eventName: payload is not a map');
        return;
      }

      _handleMessageEditedEvent(Map<String, dynamic>.from(decoded));
    } catch (e) {
      debugPrint('❌ [SOCKET] $logPrefix $eventName parse error: $e');
    }
  }

  void _handleMessageEditedEvent(Map<String, dynamic> payload) {
    final parsed = EditedMessageSocketPayload.tryParse(payload);
    if (parsed == null) {
      debugPrint('⚠️ [SOCKET] chat.messageEdited: payload not recognized');
      return;
    }

    if (parsed.chatId != null && parsed.chatId != widget.chatId) {
      debugPrint(
          '⚠️ [SOCKET] chat.messageEdited: different chat ${parsed.chatId}, ignoring');
      return;
    }

    if (!mounted) return;
    final cubit = context.read<MessagingCubit>();
    if (!_canMutateMessagingCubit(cubit)) return;

    debugPrint(
        '✅ [SOCKET] chat.messageEdited APPLY: messageId=${parsed.messageId}');
    cubit.applyEditedMessageFromSocket(
      messageId: parsed.messageId,
      text: parsed.text,
      isChanged: parsed.isChanged,
    );
    unawaited(_persistCurrentChatMessages());
  }

  void _handleMessageReactedEvent(Map<String, dynamic> payload) {
    payload = _coerceReactionPayload(payload);
    final messageId = _parseMessageIdFromReactionEvent(payload);
    if (messageId == null) {
      debugPrint('⚠️ [SOCKET] chat.messageReacted: messageId not found');
      return;
    }

    List<MessageReaction> reactions =
        _normalizeSingleMyReaction(_parseReactionsFromReactionEvent(payload));

    if (reactions.isEmpty) {
      final emoji = _parseReactionEmojiFromPayload(payload);
      if (emoji != null) {
        final removed = _parseReactionRemovedFromPayload(payload);
        final currentMessage = _findMessageByIdInState(messageId);
        final currentReactions = currentMessage == null
            ? const <MessageReaction>[]
            : _messageWithLocalReactions(currentMessage).reactions;
        reactions = _applySocketReactionDelta(
          current: currentReactions,
          emoji: emoji,
          removed: removed,
        );
      }
    }

    debugPrint(
        '✅ [SOCKET] chat.messageReacted APPLY: messageId=$messageId, reactions=${reactions.length}');
    context.read<MessagingCubit>().updateMessageReactionsFromSocket(
          messageId: messageId,
          reactions: reactions,
        );

    if (_localReactions.containsKey(messageId)) {
      setState(() {
        _localReactions.remove(messageId);
      });
    }
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });

    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      context.read<MessagingCubit>().resetAndSearch(
            widget.chatId,
            search: query,
            chatType: widget.endPointInTab,
          );
    });
  }

  void _handleVisiblePositionsChanged() {
    if (!mounted || _isDisposing || _isPendingGreenApiChat || widget.chatId <= 0) {
      return;
    }

    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return;

    final isNearBottomNow = positions.any(
      (position) => position.index <= 1 && position.itemTrailingEdge > 0,
    );
    final bottomStateChanged = _isNearBottom != isNearBottomNow;
    _isNearBottom = isNearBottomNow;

    if (_isNearBottom && _pendingScrollButtonMessageIds.isNotEmpty) {
      setState(() {
        _pendingScrollButtonMessageIds.clear();
      });
    } else if (bottomStateChanged) {
      setState(() {});
    }

    final currentState = context.read<MessagingCubit>().state;
    if (currentState is! MessagesCollectionState) {
      return;
    }

    final maxVisibleIndex = positions
        .map((position) => position.index)
        .reduce((value, element) => value > element ? value : element);

    if (maxVisibleIndex >= currentState.messages.length - 3) {
      _loadOlderMessagesFromScroll();
    }

    if (_isNearBottom) {
      _markMessagesAsRead();
    }

    _updateStickyDate(currentState.messages, positions);
  }

  /// Дата дня, который сейчас виден сверху ленты.
  void _updateStickyDate(
    List<Message> messages,
    Iterable<ItemPosition> positions,
  ) {
    ItemPosition? topmost;
    for (final position in positions) {
      if (position.index < 0 || position.index >= messages.length) continue;
      final visible = position.itemLeadingEdge < 1 && position.itemTrailingEdge > 0;
      if (!visible) continue;
      if (topmost == null || position.index > topmost.index) {
        topmost = position;
      }
    }
    if (topmost == null) return;
    final parsed = DateTime.tryParse(messages[topmost.index].createMessateTime);
    if (parsed == null) return;
    final label = formatDate(parsed.toLocal());
    if (label == _stickyDateLabel) return;
    setState(() => _stickyDateLabel = label);
  }

  Future<void> _loadOlderMessagesFromScroll() async {
    if (!mounted || _isDisposing || _isPendingGreenApiChat || widget.chatId <= 0) {
      return;
    }
    final cubit = context.read<MessagingCubit>();
    if (cubit.isClosed) return;
    final currentState = cubit.state;
    if (currentState is! MessagesCollectionState ||
        _isLoadingOlderFromScroll ||
        currentState.isLoadingInitial ||
        currentState.isLoadingMore ||
        currentState.isFromCache ||
        currentState.hasReachedMax) {
      return;
    }

    _isLoadingOlderFromScroll = true;
    try {
      await cubit.loadOlderPage(
        widget.chatId,
        chatType: widget.endPointInTab,
      );
    } finally {
      _isLoadingOlderFromScroll = false;
    }
  }

  Future<void> _scrollToBottom({
    bool force = false,
  }) async {
    if (!_scrollControllerMessage.isAttached) return;
    if (!force && !_isNearBottom) return;

    await _scrollControllerMessage.scrollTo(
      index: 0,
      alignment: 0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _registerIncomingMessageForScrollButton(Message message) {
    if (message.isMyMessage || _isNearBottom || !mounted) {
      return;
    }

    final wasAdded = _pendingScrollButtonMessageIds.add(message.id);
    if (wasAdded) {
      setState(() {});
    }
  }

  Future<void> _handleScrollToBottomTap() async {
    if (!mounted) return;

    setState(() {
      _pendingScrollButtonMessageIds.clear();
    });

    await _scrollToBottom(force: true);
    _markMessagesAsRead();
  }

  bool get _shouldShowLeadChannelBanner {
    if (_isPendingGreenApiChat) return true;
    if (widget.endPointInTab != 'lead') return false;
    final channel = channelName ?? widget.initialChannelName;
    return channel != null && channel.trim().isNotEmpty;
  }

  bool get _isLeadWithoutIntegration {
    return widget.endPointInTab == 'lead' &&
        !_isPendingGreenApiChat &&
        _leadIntegrationAttached == false;
  }

  bool get _canComposeMessage {
    return widget.canSendMessage &&
        _canCreateChat &&
        !_isLeadWithoutIntegration;
  }

  String get _leadChannelTitle {
    final name = integrationUsername?.trim();
    if (name == null || name.isEmpty) return '';
    return name.startsWith('@') ? name : '@$name';
  }

  Widget _buildLeadChannelBanner() {
    return Material(
      color: context.appColors.overlay.withValues(alpha: 0.0),
      child: PinnedLeadMessageWidget(
        message: _leadChannelTitle,
        channelType: channelName ?? widget.initialChannelName,
        onTap: null,
        // Кнопка настроек ИИ появляется только при активной
        // интеграции (флаг из get-user-data).
        trailing: ValueListenableBuilder<bool>(
          valueListenable: AiIntegrationStore.enabled,
          builder: (context, hasAi, _) {
            if (!hasAi) return const SizedBox.shrink();
            return _buildAiSettingsButton();
          },
        ),
      ),
    );
  }

  // Кнопка «настройки ИИ» в конце баннера «Обращение на канал».
  Widget _buildAiSettingsButton() {
    final accent = context.appColors.buttonPrimaryBg;
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: _openAiSettingsSheet,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          // Без фона и обводки — только сама иконка, покрупнее.
          padding: const EdgeInsets.all(2),
          // AI-иконка настроек (та, что недавно добавили).
          child: Image.asset(
            'assets/icons/chats/ai_settings.png',
            width: 36,
            height: 36,
            color: accent,
          ),
        ),
      ),
    );
  }

  // Тянет актуальное состояние ИИ (is_ai_paused / is_ai_followup_paused)
  // из /chat/{id} и обновляет локальные флаги.
  Future<void> _refreshAiState() async {
    if (_isPendingGreenApiChat || widget.chatId <= 0) return;
    try {
      // Тот же /chat/{id} отдаёт dialog_status — второй запрос не нужен.
      final state = await widget.apiService.getChatRemoteState(widget.chatId);
      if (!mounted) return;
      setState(() {
        _isAiPaused = state.isAiPaused;
        _isAiFollowupPaused = state.isAiFollowupPaused;
      });
      if (_supportsDialogClosing) {
        _dialogCubit.applyStatus(state.dialogStatus);
      }
    } catch (e) {
      debugPrint('ChatSmsScreen: refresh ai state error: $e');
    }
  }

  bool get _supportsDialogClosing =>
      widget.endPointInTab == 'lead' &&
      widget.chatId > 0 &&
      !_isPendingGreenApiChat;

  Future<void> _closeDialog() async {
    final success = await _dialogCubit.closeDialog();
    if (!mounted) return;
    final loc = AppLocalizations.of(context);
    showCustomSnackBar(
      context: context,
      message: success
          ? (loc?.translate('chat_dialog_closed_success') ??
              'Успешно. Диалог закрыт')
          : (loc?.translate('chat_dialog_close_error') ??
              'Не удалось закрыть диалог'),
      isSuccess: success,
    );
  }

  /// Бэкенд открывает диалог заново при первом новом сообщении.
  /// Когда в закрытом диалоге появляется новое сообщение — перечитываем статус.
  void _handleMessagesForDialogStatus(MessagesCollectionState state) {
    if (!_supportsDialogClosing || state.messages.isEmpty) return;
    final newestId = state.messages.first.id;
    if (newestId <= 0) return;
    final previous = _lastNewestMessageIdForDialog;
    _lastNewestMessageIdForDialog = newestId;
    if (previous == null || newestId == previous) return;
    if (_dialogCubit.state.status == ChatDialogStatus.closed) {
      _dialogCubit.refreshStatus();
    }
  }

  /// «Диалог #11 закрыт: Admin Директор, 11.12 15:24» / «Диалог #12 создан».
  String _dialogEventLabel(ChatDialogTimelineEvent event) {
    final loc = AppLocalizations.of(context);
    final n = event.number.toString();
    if (!event.isClosed) {
      return (loc?.translate('chat_dialog_event_created_n') ??
              'Диалог #{n} создан')
          .replaceAll('{n}', n);
    }
    final at = event.at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final date =
        '${two(at.day)}.${two(at.month)}\u00A0${two(at.hour)}:${two(at.minute)}';
    final name = event.actorName;
    final template = name != null
        ? (loc?.translate('chat_dialog_event_closed_by') ??
            'Диалог #{n} закрыт: {name}, {date}')
        : (loc?.translate('chat_dialog_event_closed_at') ??
            'Диалог #{n} закрыт, {date}');
    return template
        .replaceAll('{n}', n)
        .replaceAll('{name}', name ?? '')
        .replaceAll('{date}', date);
  }

  Widget _buildDialogEventDivider(ChatDialogTimelineEvent event) {
    return ChatDialogEventChip(
      label: _dialogEventLabel(event),
      isClosed: event.isClosed,
    );
  }

  // Открывает шторку с переключателями «ИИ в чате» и «Дожим».
  // enabled = !paused: сервер хранит паузу, а пользователю показываем «включено».
  Future<void> _openAiSettingsSheet() async {
    if (_isPendingGreenApiChat || widget.chatId <= 0) {
      return;
    }
    // Состояние уже свежее (обновляется при входе в чат), открываем сразу.
    await showChatAiSettingsSheet(
      context: context,
      chatId: widget.chatId,
      apiService: widget.apiService,
      aiEnabled: !_isAiPaused,
      followupEnabled: !_isAiFollowupPaused,
    );

    // После закрытия перечитываем — вдруг что-то поменяли внутри.
    await _refreshAiState();
  }

  Widget _buildScrollToBottomButton() {
    return AnimatedSlide(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      offset:
          _shouldShowScrollToBottomButton ? Offset.zero : const Offset(0, 0.25),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: _shouldShowScrollToBottomButton ? 1 : 0,
        child: IgnorePointer(
          ignoring: !_shouldShowScrollToBottomButton,
          child: Material(
            color: context.appColors.overlay.withValues(alpha: 0.0),
            child: InkWell(
              onTap: _handleScrollToBottomTap,
              borderRadius: BorderRadius.circular(18),
              child: Ink(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      context.appColors.backgroundSecondary,
                      context.appColors.surfacePrimary,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: context.appColors.borderSubtle,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: context.appColors.shadow.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: context.appColors.buttonPrimaryBg,
                      size: 28,
                    ),
                    if (_pendingNewMessagesCount > 0)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 20,
                            minHeight: 20,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: context.appColors.buttonPrimaryBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: context.appColors.textInverse,
                              width: 2,
                            ),
                          ),
                          child: Text(
                            _pendingNewMessagesCount > 99
                                ? '99+'
                                : '$_pendingNewMessagesCount',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.appColors.surfacePrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _checkPermissions() async {
    if (widget.endPointInTab == 'lead') {
      final canCreate = await apiService.hasPermission('chat.create');
      setState(() {
        _canCreateChat = canCreate;
      });
    } else {
      setState(() {
        _canCreateChat = true;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreChatDraft();
    _loadChatAppearance();
    _checkPermissions();
    _getMyDisplayName();
    if (widget.initialChannelName != null &&
        widget.initialChannelName!.isNotEmpty) {
      channelName = widget.initialChannelName;
    } else if (_isPendingGreenApiChat) {
      // Поле ввода у лида скрыто без channelName.
      channelName = 'green_api';
    }
    if (widget.endPointInTab == 'lead') {
      // Иконка канала уже есть в списке. Имя интеграции берём оттуда же
      // или из прошлого визита, чтобы баннер не выскакивал после запроса.
      final knownName = _firstNonEmpty([
        widget.initialIntegrationName,
        _rememberedIntegrationNames[widget.chatId],
      ]);
      if (knownName != null) {
        integrationUsername = knownName;
      }
    }

    _chatsBloc = context.read<ChatsBloc>();
    _messagingCubit = context
        .read<MessagingCubit>(); // Сохраняем ссылку для использования в dispose

    context.read<ListenSenderFileCubit>().updateValue(false);
    context.read<ListenSenderVoiceCubit>().updateValue(false);
    context.read<ListenSenderTextCubit>().updateValue(false);

    // Пустой WhatsApp: не ходим в API с chatId=0 и не слушаем скролл.
    if (_isPendingGreenApiChat) {
      integrationUsername = 'WhatsApp';
      channelName = 'green_api';
      AiIntegrationStore.hydrateFromPrefs();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<MessagingCubit>().showEmptyChat();
      });
      return;
    }

    _itemPositionsListener.itemPositions
        .addListener(_handleVisiblePositionsChanged);

    if (_supportsDialogClosing) {
      // Статус из списка чатов: кнопка видна сразу, без ожидания /chat/{id}.
      _dialogCubit.seedStatus(widget.chatItem.dialogStatus);
      _dialogTimelineSub = _dialogCubit.stream
          .map((state) => state.timeline)
          .distinct()
          .listen((_) {
        if (mounted) setState(() {});
      });
      _dialogCubit.loadSettings();
    }

    ChatUnreadCounterService.instance.markChatOpened(
      unreadCount: widget.chatItem.unreadCount,
      type: widget.endPointInTab,
    );
    ChatHeartbeatService.instance.start(widget.chatId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ChatVoicePlayerService.instance.setForegroundChatId(widget.chatId);
    });

    // ✅ КРИТИЧНО: Устанавливаем этот чат как активный
    // Это нужно, чтобы при обновлении через сокет не инкрементировать счетчик
    // для сообщений, которые пользователь читает в реальном времени
    // ✅ ИСПРАВЛЕНО: Используем uniqueId для привязки чата
    _chatTracker.setActiveChat(widget.chatUniqueId, chatId: widget.chatId);
    _chatsBloc?.add(ResetUnreadCount(widget.chatId));
    unawaited(_cacheService.markChatMessagesRead(
      widget.chatId,
      chatType: widget.endPointInTab,
    ));

    // ✅ КРИТИЧНО: Используем addPostFrameCallback для оптимистичной параллельной загрузки
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // ✅ ШАГ 1: Загружаем кэш МГНОВЕННО (без await, не блокируем UI)
      _loadCachedMessagesOptimistically();

      // Имя интеграции дочитываем из карточки чата параллельно со списком
      // сообщений. Отдельный запрос интеграции на каждый чат не нужен.
      if (widget.endPointInTab == 'lead') {
        unawaited(_fetchIntegration());
      }

      // ✅ ШАГ 2: Параллельно инициализируем сервисы и загружаем свежие данные
      _initializeServicesOptimized();
    });
  }

  Future<void> _loadChatAppearance() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(ChatAppearanceData.storageKey);
    if (raw == null || raw.isEmpty) {
      return;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && mounted) {
        setState(() {
          _chatAppearance = ChatAppearanceData.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        });
      }
    } catch (error) {
      debugPrint('Failed to decode chat appearance: $error');
    }
  }

  Future<void> _saveChatAppearance(ChatAppearanceData appearance) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      ChatAppearanceData.storageKey,
      jsonEncode(appearance.toJson()),
    );
  }

  Future<void> _openChatAppearanceSheet() async {
    final updated = await showChatAppearanceSheet(
      context: context,
      initialValue: _chatAppearance,
    );

    if (updated == null || !mounted) {
      return;
    }

    setState(() {
      _chatAppearance = updated;
    });

    await _saveChatAppearance(updated);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_persistCurrentChatMessages());
    }
  }

  bool get _isSendingFilesNow {
    return context.read<ListenSenderFileCubit>().state;
  }

  void _dismissKeyboard() {
    _focusNode.unfocus();
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _persistCurrentChatMessages() async {
    if (_isPendingGreenApiChat) return;
    final currentState = _messagingCubit?.state;
    if (currentState is MessagesCollectionState) {
      await _cacheService.cacheMessages(
        widget.chatId,
        currentState.messages,
        chatType: widget.endPointInTab,
      );
    }
  }

  bool _canMutateMessagingCubit(MessagingCubit cubit) {
    return mounted && !cubit.isClosed;
  }

  void _queueSocketMessageDuringSend(Message message) {
    _queuedSocketMessagesDuringSend.add(message);
  }

  void _flushQueuedSocketMessages() {
    if (!mounted || _queuedSocketMessagesDuringSend.isEmpty) return;
    final cubit = context.read<MessagingCubit>();
    for (final message in _queuedSocketMessagesDuringSend) {
      cubit.mergeIncomingMessage(message);
    }
    _queuedSocketMessagesDuringSend.clear();
  }

  Future<void> _retryInitialization() async {
    try {
      await _initializeBaseUrl();
      context
          .read<MessagingCubit>()
          .loadInitialPage(widget.chatId, chatType: widget.endPointInTab);
    } catch (e) {
      debugPrint('Retry failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!
                  .translate('retry_failed_with_error')
                  .replaceFirst('{error}', e.toString()),
            ),
            backgroundColor: context.appColors.error,
          ),
        );
      }
    }
  }

// ✅ НОВЫЙ МЕТОД: Единая логика определения isMyMessage для всех сокет-событий
  /// ✅ ИСПРАВЛЕННЫЙ МЕТОД: Единая логика определения isMyMessage для всех сокет-событий
  Future<bool> _determineIsMyMessage({
    required String? messageSenderId,
    required String? messageSenderType,
    required String? messageSenderName, // Added this parameter
    required String myUserId,
    required bool isLeadChat,
    bool? isMyMessageFromServer,
    String? debugContext = '', // для удобства понимания, откуда пришёл вызов
  }) async {
    // ✅ ПРИОРИТЕТ 1: Для lead-чата определяем сторону строго по sender.type
    if (isLeadChat && messageSenderType != null) {
      final normalizedType = messageSenderType.toLowerCase();
      if (normalizedType == 'lead') return false;
      if (normalizedType == 'user') return true;
    }

    // ✅ ПРИОРИТЕТ 2: Если есть ID отправителя и наш ID, это окончательный ответ
    if (messageSenderId != null &&
        messageSenderId.isNotEmpty &&
        myUserId.isNotEmpty) {
      bool idsMatch =
          (messageSenderId.toString().trim() == myUserId.toString().trim());
      if (idsMatch) {
        debugPrint('✅ [DETERMINE] ID matching success! TRUE');
        return true;
      }

      // Если ID не совпали — значит сообщение ЧУЖОЕ
      debugPrint('ℹ️ [DETERMINE] IDs do NOT match. FALSE');
      return false;
    }

    // ✅ ПРИОРИТЕТ 3: Флаг от сервера
    if (isMyMessageFromServer != null) {
      debugPrint('ℹ️ [DETERMINE] Using server flag: $isMyMessageFromServer');
      return isMyMessageFromServer;
    }

    debugPrint('🏁 [DETERMINE] Fallback → FALSE');
    return false;
  }

  Future<void> _initializeBaseUrl() async {
    debugPrint('Initializing baseUrl...');

    final prefs = await SharedPreferences.getInstance();

    final enteredDomainMap = await ApiService().getEnteredDomain();
    String? enteredMainDomain = enteredDomainMap['enteredMainDomain'];
    String? enteredDomain = enteredDomainMap['enteredDomain'];

    String? verifiedDomain = await ApiService().getVerifiedDomain();
    debugPrint(
        'BaseUrl init - enteredMainDomain=$enteredMainDomain, enteredDomain=$enteredDomain, verifiedDomain=$verifiedDomain');

    if (enteredMainDomain == null || enteredDomain == null) {
      if (verifiedDomain != null && verifiedDomain.isNotEmpty) {
        enteredMainDomain = verifiedDomain.split('-back.').last;
        enteredDomain = verifiedDomain.split('-back.').first;
        debugPrint(
            'BaseUrl init - Using verifiedDomain: $verifiedDomain, parsed mainDomain=$enteredMainDomain, domain=$enteredDomain');

        await prefs.setString('enteredMainDomain', enteredMainDomain);
        await prefs.setString('enteredDomain', enteredDomain);
      } else {
        throw Exception('Cannot determine domain for API calls');
      }
    }

    baseUrl = 'https://$enteredDomain-back.$enteredMainDomain';
    debugPrint('BaseUrl initialized: $baseUrl');

    await prefs.setString('cached_base_url', '$baseUrl/api');
    debugPrint('Cached baseUrl for all ApiService instances: $baseUrl/api');
  }

  /// ✅ НОВЫЙ МЕТОД: Получает и кэширует имя собеседника
  Future<void> _cacheCompanionName() async {
    try {
      debugPrint('🔍 Кэширование имени собеседника...');

      final prefs = await SharedPreferences.getInstance();
      final myUserId = prefs.getString('userID') ?? '';
      final chatData = await widget.apiService.getChatById(widget.chatId);
      final isGroup = chatData.group != null;
      final resolvedName = await ChatTitleResolver.resolve(
        apiService: widget.apiService,
        chat: chatData,
        currentUserId: myUserId,
        pushFallback: widget.chatItem.name,
      );

      if (!mounted) return;
      setState(() {
        _isGroupChat = isGroup;
        if (!ChatTitleResolver.isPlaceholder(resolvedName)) {
          _cachedCompanionName = resolvedName;
        }
      });
      debugPrint('✅ Имя собеседника закэшировано: $_cachedCompanionName');
    } catch (e) {
      debugPrint(
          '=================-=== ❌ Ошибка кэширования имени собеседника: $e');
    }
  }

  Future<String> _getMyDisplayName() async {
    if (_myDisplayName.isNotEmpty) return _myDisplayName;
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = (prefs.getString('userNameProfile') ??
              prefs.getString('userName') ??
              '')
          .trim();
      if (name.isNotEmpty) {
        if (mounted) {
          setState(() {
            _myDisplayName = name;
          });
        } else {
          _myDisplayName = name;
        }
      }
    } catch (e) {
      debugPrint('=================-=== ❌ Failed to load my display name: $e');
    }
    return _myDisplayName;
  }

  double? _parseCoordinate(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  // ========== РЕАКЦИИ ВРЕМЕННО ОТКЛЮЧЕНЫ ==========

  /// ✅ НОВЫЙ МЕТОД: Оптимистичная загрузка из кэша (мгновенно, без await)
  Future<void> _loadCachedMessagesOptimistically() async {
    try {
      setState(() {
        _isLoadingFromCache = true;
      });

      debugPrint(
          '=================-=== 🚀 ChatSmsScreen: Loading cached messages...');

      if (baseUrl.isEmpty) {
        try {
          final resolved = await apiService.getDynamicBaseUrl();
          if (resolved.isNotEmpty && resolved != 'null') {
            baseUrl = resolved;
          }
        } catch (_) {}
      }

      final cachedMessages = await _cacheService.getCachedMessages(
        widget.chatId,
        chatType: widget.endPointInTab,
      );

      if (cachedMessages != null && cachedMessages.isNotEmpty && mounted) {
        debugPrint(
            '=================-=== ✅ ChatSmsScreen: Loaded ${cachedMessages.length} messages from CACHE');

        // Показываем только снимок этого чата. Поздний кэш не затирает сервер.
        context.read<MessagingCubit>().showCachedMessages(
              cachedMessages,
              chatId: widget.chatId,
            );

        setState(() {
          _isLoadingFromCache = false;
        });

        // ✅ Скроллим вниз после небольшой задержки (чтобы UI успел отрисоваться)
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) {
            _scrollToBottom(force: true);
          }
        });
      } else {
        debugPrint(
            '=================-=== ⚠️ ChatSmsScreen: No cached messages found');
        setState(() {
          _isLoadingFromCache = false;
        });
      }
    } catch (e) {
      debugPrint(
          '=================-=== ❌ ChatSmsScreen: Error loading cache: $e');
      setState(() {
        _isLoadingFromCache = false;
      });
    }
  }

  /// ✅ ОПТИМИЗИРОВАННЫЙ МЕТОД: Параллельная инициализация (без блокировки UI)
  Future<void> _initializeServicesOptimized() async {
    setState(() {
      _isLoadingFromApi = true;
    });

    try {
      debugPrint(
          '🔧 ChatSmsScreen: Starting optimized parallel initialization...');

      // ✅ Запускаем ВСЁ параллельно (Future.wait)
      await Future.wait([
        _ensureDomainConfiguration(),
        apiService.initialize(),
        // ✅ Имя собеседника можно загрузить в фоне (не блокирует показ сообщений)
        _cacheCompanionName().catchError((e) {
          debugPrint(
              '=================-=== ⚠️ ChatSmsScreen: Name cache error (non-critical): $e');
        }),
      ], eagerError: false);

      baseUrl = await apiService.getDynamicBaseUrl();
      debugPrint(
          '=================-=== ✅ ChatSmsScreen: BaseURL initialized: $baseUrl');

      // ✅ Сокет подключается В ФОНЕ (не блокирует показ сообщений)
      _initializeSocket().catchError((e) {
        debugPrint(
            '=================-=== ⚠️ ChatSmsScreen: Socket init error (non-critical): $e');
      });

      // ✅ Загружаем свежие сообщения с API (обновляет кэш)
      await _loadMessagesFromApi();

      if (widget.endPointInTab != 'lead') {
        _syncOpenedChatReadState().catchError((e) {
          debugPrint(
              '=================-=== ⚠️ ChatSmsScreen: Read-state sync error (non-critical): $e');
        });
      }

      debugPrint(
          '=================-=== ✅ ChatSmsScreen: Optimized initialization completed');
    } catch (e, stackTrace) {
      debugPrint(
          '=================-=== ❌ ChatSmsScreen: Initialization error: $e');
      debugPrint('StackTrace: $stackTrace');

      if (mounted) {
        _showInitializationError(friendlyError(e));

        // ✅ Пытаемся загрузить сообщения даже при ошибке инициализации
        try {
          await _loadMessagesFromApi();
        } catch (e2) {
          debugPrint(
              '❌ ChatSmsScreen: Failed to load messages after init error: $e2');
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFromApi = false;
        });
      }
    }
  }

  /// ✅ НОВЫЙ МЕТОД: Загрузка сообщений с API + кэширование
  Future<void> _loadMessagesFromApi() async {
    try {
      debugPrint('🌐 ChatSmsScreen: Fetching fresh messages from API...');

      final messagingCubit = context.read<MessagingCubit>();
      await messagingCubit.loadInitialPage(
        widget.chatId,
        chatType: widget.endPointInTab,
      );

      final state = messagingCubit.state;
      if (state is MessagesCollectionState && state.messages.isNotEmpty) {
        await _cacheService.cacheMessages(
          widget.chatId,
          state.messages,
          chatType: widget.endPointInTab,
        );
        debugPrint(
            '=================-=== ✅ ChatSmsScreen: Cached ${state.messages.length} fresh messages');
        _schedulePendingMessageReconciliation(state.messages);
      }

      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          _scrollToBottom();
        }
      });
    } catch (e) {
      debugPrint(
          '=================-=== ❌ ChatSmsScreen: Error loading messages from API: $e');
    }
  }

  /// ✅ СТАРЫЙ МЕТОД: Оставлен для совместимости (можно использовать для retry)
  Future<void> _initializeServices() async {
    // Перенаправляем на оптимизированную версию
    await _initializeServicesOptimized();
  }

  Future<void> _ensureDomainConfiguration() async {
    final prefs = await SharedPreferences.getInstance();

    final enteredDomainMap = await ApiService().getEnteredDomain();
    String? enteredMainDomain = enteredDomainMap['enteredMainDomain'];
    String? enteredDomain = enteredDomainMap['enteredDomain'];

    String? verifiedDomain = await ApiService().getVerifiedDomain();

    debugPrint(
        'Domain check: enteredMainDomain=$enteredMainDomain, enteredDomain=$enteredDomain, verifiedDomain=$verifiedDomain');

    if ((enteredMainDomain == null || enteredDomain == null) &&
        verifiedDomain != null) {
      if (verifiedDomain.contains('-back.')) {
        final parts = verifiedDomain.split('-back.');
        enteredDomain = parts[0];
        enteredMainDomain = parts[1];
      } else {
        enteredDomain = 'default';
        enteredMainDomain = verifiedDomain;
      }

      await prefs.setString('enteredMainDomain', enteredMainDomain);
      await prefs.setString('enteredDomain', enteredDomain);

      debugPrint(
          'Domain configured from verifiedDomain: $enteredDomain-back.$enteredMainDomain');
    } else if (enteredMainDomain == null || enteredDomain == null) {
      final qrData = await ApiService().getQrData();
      if (qrData['domain'] != null && qrData['mainDomain'] != null) {
        await prefs.setString('enteredDomain', qrData['domain']!);
        await prefs.setString('enteredMainDomain', qrData['mainDomain']!);
        debugPrint(
            'Domain configured from QR data: ${qrData['domain']}-back.${qrData['mainDomain']}');
      } else {
        throw Exception('Не удалось определить домен для подключения');
      }
    }
  }

  Future<void> _initializeSocket() async {
    try {
      debugPrint(
          '=================-=== 🔌 ChatSmsScreen: Starting socket initialization...');
      await setUpServices();
      debugPrint(
          '=================-=== ✅ ChatSmsScreen: Socket initialization completed');
    } catch (e) {
      debugPrint(
          '=================-=== ❌ ChatSmsScreen: Socket initialization error: $e');
    }
  }

  void _showInitializationError(String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${AppLocalizations.of(context)!.translate('partial_connection_error')}: ${_getReadableError(error)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: context.appColors.surfacePrimary,
          ),
        ),
        backgroundColor: context.appColors.warning,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: AppLocalizations.of(context)!.translate('retry'),
          textColor: context.appColors.textInverse,
          onPressed: () {
            _initializeServices();
          },
        ),
      ),
    );
  }

  String _getReadableError(String error) {
    if (error.contains('type \'Null\' is not a subtype of type \'String\'')) {
      return 'ошибка данных сервера';
    }
    if (error.contains('No host specified in URI null')) {
      return 'проблема настроек подключения';
    }
    if (error.contains('Не удалось определить домен')) {
      return 'не настроен домен';
    }
    return 'неизвестная ошибка';
  }

  Future<void> _forceInitializeDomain() async {
    final prefs = await SharedPreferences.getInstance();

    String? verifiedDomain = await ApiService().getVerifiedDomain();

    if (verifiedDomain != null && verifiedDomain.isNotEmpty) {
      String enteredMainDomain = verifiedDomain.split('-back.').last;
      String enteredDomain = verifiedDomain.split('-back.').first;

      await prefs.setString('enteredMainDomain', enteredMainDomain);
      await prefs.setString('enteredDomain', enteredDomain);

      debugPrint(
          'Force initialized domain: $enteredDomain-back.$enteredMainDomain');
    }
  }

  /// Кладёт голосовые чата в очередь, чтобы после одного включилось следующее.
  void _scheduleVoiceCatalog(List<Message> messages) {
    final voiceMessages = messages.where(_isVoiceMessage).toList();
    final signature = '$baseUrl|'
        '${voiceMessages.map((message) => '${message.id}:${message.filePath}').join('|')}';
    if (signature == _voiceCatalogKey) return;
    _voiceCatalogKey = signature;

    final apiBase = baseUrl.replaceAll('/api', '');
    final tracks = <ChatVoiceTrack>[];
    for (final message in voiceMessages) {
      final source = resolveFileUrl(message.filePath, apiBase);
      final playable = source.isNotEmpty ? source : (message.filePath ?? '');
      if (playable.isEmpty) continue;
      tracks.add(
        ChatVoiceTrack(
          messageId: message.id,
          chatId: widget.chatId,
          filePath: message.filePath ?? '',
          localPath: playable,
          senderName: message.senderName,
          sentAtLabel: formatChatVoiceSentAt(message.createMessateTime),
          duration: message.duration,
          chatItem: widget.chatItem,
          endPointInTab: widget.endPointInTab,
          canSendMessage: widget.canSendMessage,
          chatUniqueId: widget.chatUniqueId,
          channelName: channelName ?? widget.initialChannelName,
        ),
      );
    }

    ChatVoiceCatalog.replaceChat(widget.chatId, tracks);
  }

  bool _isVoiceMessage(Message message) {
    final type = message.type.toLowerCase();
    if (type == 'voice' ||
        type == 'audio' ||
        type == 'ptt' ||
        type == 'voice_message') {
      return true;
    }
    if (type == 'file' || type == 'document') {
      return Message.looksLikeVoice(message.filePath) ||
          Message.looksLikeVoice(message.text);
    }
    return false;
  }

  /// Ставит отметку в очередь. Сеть уходит один раз на самый новый id.
  void _markMessagesAsRead() {
    final messageId = _latestUnreadServerMessageId();
    if (messageId == null) return;
    _readMarker.request(messageId);
  }

  /// Новейшее серверное сообщение, которое ещё не прочитано.
  /// Локальные id (<= 0) пропускаем: их нет в message_reads.
  int? _latestUnreadServerMessageId() {
    if (_isPendingGreenApiChat || !_isNearBottom) return null;
    final state = _messagingCubit?.state ??
        (mounted ? context.read<MessagingCubit>().state : null);
    if (state is! MessagesCollectionState) return null;

    final messages = state.messages;
    if (messages.isEmpty || !messages.any((message) => !message.isRead)) {
      return null;
    }
    for (final message in messages) {
      if (message.id > 0) return message.id;
    }
    return null;
  }

  Future<void> _syncOpenedChatReadState() async {
    final chatData = await widget.apiService.getChatById(widget.chatId);
    _applyOpenedChatReadState(chatData);
  }

  void _applyOpenedChatReadState(ChatsGetId chatData) {
    if (chatData.uniqueId != null && chatData.uniqueId!.isNotEmpty) {
      _chatTracker.setActiveChat(chatData.uniqueId, chatId: widget.chatId);
    }
    if (chatData.unreadCount > 0 && widget.chatItem.unreadCount <= 0) {
      ChatUnreadCounterService.instance.markChatOpened(
        unreadCount: chatData.unreadCount,
        type: widget.endPointInTab,
      );
    }
    _chatsBloc?.add(ResetUnreadCount(widget.chatId));
  }

  /// Карточка чата. Если первый заход сорвался из-за ещё пустого адреса,
  /// повторяем один раз уже после инициализации.
  Future<ChatsGetId> _loadOpenedChat() async {
    try {
      return await widget.apiService.getChatById(widget.chatId);
    } catch (error) {
      debugPrint('ChatSmsScreen: chat card retry after $error');
      await widget.apiService.initialize();
      return widget.apiService.getChatById(widget.chatId);
    }
  }

  Future<void> _fetchIntegration() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('integration_username_${widget.chatId}');
    if (mounted &&
        (integrationUsername == null || integrationUsername!.trim().isEmpty) &&
        savedName != null &&
        savedName.trim().isNotEmpty) {
      setState(() {
        integrationUsername = savedName.trim();
      });
    }

    try {
      debugPrint(
          'ChatSmsScreen: Fetching integration data for chatId: ${widget.chatId}');

      final chatData = await _loadOpenedChat();
      debugPrint('=================-=== ChatSmsScreen: Chat data received');
      _applyOpenedChatReadState(chatData);

      setState(() {
        referralBody = chatData.referralBody;
        _chatAdvertising = chatData.advertising;
        _isAiPaused = chatData.isAiPaused;
        _isAiFollowupPaused = chatData.isAiFollowupPaused;
        prefs.setString('referral_body_${widget.chatId}', referralBody ?? '');
      });

      // Флаги ИИ приходят из /chat/{id} (без v2). Тянем их отдельно,
      // чтобы кнопка/шторка показывали реальное вкл/выкл.
      _refreshAiState();

      // Имя уже лежит в /chat/{id}. Отдельный /get-integration не зовём:
      // из-за него баннер выскакивал вторым кадром и сдвигал переписку.
      final resolvedUsername = _firstNonEmpty([
        chatData.integrationUsername,
        chatData.integrationName,
        widget.initialIntegrationName,
        integrationUsername,
      ]);

      final resolvedChannel = _firstNonEmpty([
            chatData.channelName,
            widget.initialChannelName,
            channelName,
          ]) ??
          '';

      if (!mounted) return;
      setState(() {
        _leadIntegrationAttached = chatData.hasIntegration;
        if (resolvedUsername != null) {
          integrationUsername = resolvedUsername;
          _rememberedIntegrationNames[widget.chatId] = resolvedUsername;
        }
        if (resolvedChannel.isNotEmpty) {
          channelName = resolvedChannel;
        }
      });

      // ВАЖНО: кэшируем только реальное значение. Заглушку "неизвестно"
      // не сохраняем, иначе она залипает в prefs и показывается всегда.
      if (resolvedUsername != null) {
        prefs.setString(
            'integration_username_${widget.chatId}', resolvedUsername);
      }
      if (resolvedChannel.isNotEmpty) {
        prefs.setString('channel_name_${widget.chatId}', resolvedChannel);
      }

      debugPrint(
          '=================-=== ChatSmsScreen: Integration configured - username: $integrationUsername, channel: $channelName');
    } catch (e) {
      debugPrint(
          '=================-=== ChatSmsScreen: Error fetching integration data: $e');

      final savedName = prefs.getString('integration_username_${widget.chatId}');
      final savedChannel = prefs.getString('channel_name_${widget.chatId}');
      if (!mounted) return;
      setState(() {
        if ((integrationUsername == null || integrationUsername!.isEmpty) &&
            savedName != null &&
            savedName.isNotEmpty) {
          integrationUsername = savedName;
        }
        if ((channelName == null || channelName!.isEmpty) &&
            savedChannel != null &&
            savedChannel.isNotEmpty) {
          channelName = savedChannel;
        }
        referralBody ??= prefs.getString('referral_body_${widget.chatId}');
      });

      debugPrint(
          '=================-=== ChatSmsScreen: Using cached integration data');
    }
  }

  // Возвращает первое непустое значение (без 'null' и пробелов).
  String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final trimmed = value?.trim();
      if (trimmed != null && trimmed.isNotEmpty && trimmed != 'null') {
        return trimmed;
      }
    }
    return null;
  }

  Future<void> _openTargetMediaUrl() async {
    final advertising = _chatAdvertising;
    if (advertising == null || !mounted) {
      return;
    }

    final mediaUrl = advertising.mediaUrl?.trim();
    if (mediaUrl == null || mediaUrl.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.translate('target_has_no_media_url'),
          ),
        ),
      );
      return;
    }

    final uri = Uri.tryParse(mediaUrl);
    if (uri == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.translate('invalid_media_url'),
          ),
        ),
      );
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.translate('failed_to_open_media_url'),
          ),
        ),
      );
    }
  }

  Future<void> _playSound() async {
    try {
      await _audioPlayer.setAsset('assets/audio/send.mp3');
      await _audioPlayer.play();
    } catch (e) {
      ////print('Error playing sound: $e');
    }
  }

  Future<void> _fetchBaseUrl() async {
    baseUrl = await apiService.getDynamicBaseUrl();
  }

  Future<void> _showDatePicker(
      BuildContext context, List<Message> messages) async {
    final DateTime currentDate = DateTime.now();
    final Map<DateTime, List> events = {};
    for (var message in messages) {
      try {
        final date = DateTime.parse(message.createMessateTime).toLocal();
        final eventDate = DateTime(date.year, date.month, date.day);
        if (events[eventDate] == null) {
          events[eventDate] = [true];
        }
      } catch (e) {
        ////print('Ошибка парсинга даты ${message.createMessateTime}: $e');
      }
    }

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
              maxWidth: MediaQuery.of(context).size.width * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 450,
                  width: double.maxFinite,
                  color: context.appColors.surfacePrimary,
                  child: TableCalendar(
                    firstDay: DateTime(2020),
                    lastDay: DateTime(2101),
                    focusedDay: currentDate,
                    calendarFormat: CalendarFormat.month,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    locale: 'ru_RU',
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        border: Border.all(
                          color: context.appColors.buttonPrimaryBg,
                          width: 2,
                        ),
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: TextStyle(
                        color: context.appColors.buttonPrimaryBg,
                      ),
                      outsideDaysVisible: true,
                      outsideTextStyle: TextStyle(
                        color: context.appColors.textSecondary
                            .withValues(alpha: 0.3),
                      ),
                    ),
                    daysOfWeekStyle: DaysOfWeekStyle(
                      weekdayStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      weekendStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.appColors.error,
                      ),
                    ),
                    headerStyle: HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                      leftChevronVisible: true,
                      rightChevronVisible: true,
                      titleTextStyle:
                          const TextStyle(fontSize: 18, fontFamily: 'Gilroy'),
                      titleTextFormatter: (date, locale) {
                        return DateFormat.yMMMM(locale).format(date);
                      },
                    ),
                    calendarBuilders: CalendarBuilders(
                      markerBuilder: (context, date, events) {
                        if (events.isNotEmpty) {
                          return Positioned(
                            right: 18,
                            bottom: 0,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: context.appColors.buttonPrimaryBg,
                                shape: BoxShape.circle,
                              ),
                            ),
                          );
                        }
                        return null;
                      },
                    ),
                    eventLoader: (day) {
                      final normalizedDay =
                          DateTime(day.year, day.month, day.day);
                      return events[normalizedDay] ?? [];
                    },
                    onDaySelected: (selectedDay, focusedDay) {
                      final index =
                          _findMessageIndexByDate(messages, selectedDay);
                      if (index != -1) {
                        Navigator.pop(context);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _scrollToMessageIndex(selectedDay);
                        });
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(context)!
                                  .translate('no_messages_for_date')
                                  .replaceFirst(
                                      '{date}', formatDate(selectedDay)),
                              style: const TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            backgroundColor: context.appColors.error,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  int _findMessageIndexByDate(List<Message> messages, DateTime targetDate) {
    for (int i = messages.length - 1; i >= 0; i--) {
      final messageDate =
          DateTime.parse(messages[i].createMessateTime).toLocal();
      if (isSameDay(messageDate, targetDate)) {
        return i;
      }
    }
    return -1;
  }

  Future<void> _scrollToMessageIndex(DateTime selectedDate) async {
    int messageIndex = -1;

    while (mounted) {
      final state = context.read<MessagingCubit>().state;
      if (state is! MessagesCollectionState) {
        return;
      }

      messageIndex = _findMessageIndexByDate(state.messages, selectedDate);
      if (messageIndex != -1) {
        break;
      }

      if (state.hasReachedMax) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!
                  .translate('no_messages_for_date')
                  .replaceFirst('{date}', formatDate(selectedDate)),
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            backgroundColor: context.appColors.error,
            duration: const Duration(seconds: 3),
          ),
        );
        return;
      }

      await context.read<MessagingCubit>().loadOlderPage(
            widget.chatId,
            chatType: widget.endPointInTab,
          );
    }

    if (!_scrollControllerMessage.isAttached || messageIndex == -1) return;

    await _scrollControllerMessage.scrollTo(
      index: messageIndex,
      alignment: 0.1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  bool isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  String formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}";
  }

  Widget _buildStickyDateChip(String label) {
    final appearance = ChatAppearanceScope.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: appearance.chromeBlurSigma(),
          sigmaY: appearance.chromeBlurSigma(),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: appearance.chromeSurfaceColor(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: context.appColors.borderSubtle.withValues(alpha: 0.28),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.appColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String avatar) {
    bool isSupportAvatar = avatar == 'assets/icons/Profile/support_chat.png';
    bool isTaskSection = widget.endPointInTab == 'task';

    if (isTaskSection && !avatar.contains('<svg')) {
      return CircleAvatar(
        backgroundImage: AssetImage('assets/images/AvatarTask.png'),
        radius: ChatSmsStyles.avatarRadius,
        backgroundColor: context.appColors.surfacePrimary,
        onBackgroundImageError: (exception, stackTrace) {},
      );
    }

    if (avatar.contains('<svg')) {
      final imageUrl = extractImageUrlFromSvg(avatar);
      if (imageUrl != null) {
        return Container(
          width: ChatSmsStyles.avatarRadius * 2,
          height: ChatSmsStyles.avatarRadius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            image: DecorationImage(
              image: NetworkImage(imageUrl),
              fit: BoxFit.cover,
            ),
          ),
        );
      } else {
        final text = extractTextFromSvg(avatar);
        final backgroundColor = extractBackgroundColorFromSvg(avatar);
        if (text != null && backgroundColor != null) {
          return Container(
            width: ChatSmsStyles.avatarRadius * 2,
            height: ChatSmsStyles.avatarRadius * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: backgroundColor,
              border: Border.all(
                color: context.appColors.surfacePrimary,
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                text,
                style: TextStyle(
                  color: context.appColors.textInverse,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        } else {
          return SvgPicture.string(
            avatar,
            width: ChatSmsStyles.avatarRadius * 2,
            height: ChatSmsStyles.avatarRadius * 2,
            placeholderBuilder: (context) => CircularProgressIndicator(),
          );
        }
      }
    }

    try {
      return CircleAvatar(
        backgroundImage: AssetImage(avatar),
        radius: ChatSmsStyles.avatarRadius,
        backgroundColor: isSupportAvatar
            ? context.appColors.textPrimary
            : context.appColors.surfacePrimary,
        onBackgroundImageError: (exception, stackTrace) {},
      );
    } catch (e) {
      return CircleAvatar(
        backgroundImage: AssetImage(isTaskSection
            ? 'assets/images/AvatarTask.png'
            : 'assets/images/AvatarChat.png'),
        radius: ChatSmsStyles.avatarRadius,
        backgroundColor: isSupportAvatar
            ? context.appColors.textPrimary
            : context.appColors.surfacePrimary,
      );
    }
  }

  String? extractImageUrlFromSvg(String svg) {
    if (svg.contains('href="')) {
      final start = svg.indexOf('href="') + 6;
      final end = svg.indexOf('"', start);
      return svg.substring(start, end);
    }
    return null;
  }

  String? extractTextFromSvg(String svg) {
    final textMatch = RegExp(r'<text[^>]*>(.*?)</text>').firstMatch(svg);
    return textMatch?.group(1);
  }

  Color? extractBackgroundColorFromSvg(String svg) {
    final fillMatch = RegExp(r'fill="(#[A-Fa-f0-9]+)"').firstMatch(svg);
    if (fillMatch != null) {
      final colorHex = fillMatch.group(1);
      if (colorHex != null) {
        final hex = colorHex.replaceAll('#', '');
        return Color(int.parse('FF$hex', radix: 16));
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    bool isSupportChat =
        widget.chatItem.avatar == 'assets/icons/Profile/image.png';
    return BlocListener<MessagingCubit, MessagingState>(
      listener: (context, state) {
        if (kDebugMode) {
          //print('ChatSmsScreen: Слушатель MessagingCubit, текущее состояние: $state');
        }
        if (state is MessagesCollectionState) {
          _markMessagesAsRead();
          _handleMessagesForDialogStatus(state);
        }
      },
      child: BlocListener<DeleteMessageBloc, DeleteMessageState>(
        listener: (context, state) {
          if (state is DeleteMessageSuccess) {
            context
                .read<MessagingCubit>()
                .removeMessageLocally(state.messageId);
            if (widget.endPointInTab == 'task' ||
                widget.endPointInTab == 'corporate') {
              final chatsBloc = context.read<ChatsBloc>();
              chatsBloc.add(ClearChats());
              chatsBloc.add(FetchChats(endPoint: widget.endPointInTab));
            }
          }
        },
        child: ClaritySensitive(
          child: Scaffold(
            extendBodyBehindAppBar: true,
            appBar: TelegramChatAppBar(
              dialogCubit: _supportsDialogClosing ? _dialogCubit : null,
              onCloseDialogTap: _closeDialog,
              name: isSupportChat
                  ? AppLocalizations.of(context)!.translate('support_chat_name')
                  : (_headerChatName.isNotEmpty
                      ? _headerChatName
                      : AppLocalizations.of(context)!.translate('no_name')),
              avatar: widget.chatItem.avatar,
              isGroupChat: _isGroupChat == true,
              isSearching: _isSearching,
              isSupportChat: isSupportChat,
              appearance: _chatAppearance,
              searchController: _searchController,
              searchFocusNode: _searchFocusNode,
              onBack: () => Navigator.pop(context),
              onAppearanceTap: _openChatAppearanceSheet,
              onProfileTap: isSupportChat || _isPendingGreenApiChat
                  ? null
                  : () async {
                      if (_isRequestInProgress) return;
                      setState(() => _isRequestInProgress = true);
                      try {
                        if (widget.endPointInTab == 'lead') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  UserProfileScreen(chatId: widget.chatId),
                            ),
                          );
                        } else if (widget.endPointInTab == 'task') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  TaskByIdScreen(chatId: widget.chatId),
                            ),
                          );
                        } else if (widget.endPointInTab == 'corporate') {
                          try {
                            final getChatById = await widget.apiService
                                .getChatById(widget.chatId);
                            if (getChatById.chatUsers.isNotEmpty &&
                                getChatById.chatUsers.length == 2 &&
                                getChatById.group == null) {
                              final prefs =
                                  await SharedPreferences.getInstance();
                              final userIdCheck =
                                  prefs.getString('userID') ?? '';
                              final otherUsers = getChatById.chatUsers
                                  .where((user) =>
                                      user.participant.id.toString() !=
                                      userIdCheck)
                                  .toList();

                              if (otherUsers.isNotEmpty) {
                                final participant =
                                    otherUsers.first.participant;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        ParticipantProfileScreen(
                                      userId: participant.id.toString(),
                                      image: participant.image,
                                      name: participant.name,
                                      email: participant.email,
                                      phone: participant.phone,
                                      login: participant.login,
                                      lastSeen: participant.lastSeen.toString(),
                                      buttonChat: false,
                                    ),
                                  ),
                                );
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        CorporateProfileScreen(
                                      chatId: widget.chatId,
                                      chatItem: widget.chatItem,
                                    ),
                                  ),
                                );
                              }
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => CorporateProfileScreen(
                                    chatId: widget.chatId,
                                    chatItem: widget.chatItem,
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            debugPrint(
                              'Ошибка при открытии профиля корпоративного чата: $e',
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => CorporateProfileScreen(
                                  chatId: widget.chatId,
                                  chatItem: widget.chatItem,
                                ),
                              ),
                            );
                          }
                        }
                      } finally {
                        if (mounted) {
                          setState(() => _isRequestInProgress = false);
                        } else {
                          _isRequestInProgress = false;
                        }
                      }
                    },
              onSearchToggle: () {
                if (_isPendingGreenApiChat) return;
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchQuery = null;
                  }
                });
                if (!_isSearching) {
                  _searchDebounce?.cancel();
                  context.read<MessagingCubit>().resetAndSearch(
                        widget.chatId,
                        search: null,
                        chatType: widget.endPointInTab,
                      );
                } else {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _searchFocusNode.requestFocus();
                    }
                  });
                }
              },
              onSearchChanged: _onSearchChanged,
            ),
            backgroundColor: Colors.transparent,
            body: ChatAppearanceScope(
              appearance: _chatAppearance,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _dismissKeyboard,
                child: DecoratedBox(
                  decoration:
                      _chatAppearance.buildFullScreenDecoration(context),
                  child: Stack(
                    children: [
                      _chatAppearance.buildBackgroundLayer(context),
                      ..._chatAppearance.buildBackgroundOrbs(context),
                      Padding(
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top +
                              kToolbarHeight +
                              22,
                        ),
                        child: Column(
                          children: [
                            Expanded(child: messageListUi()),
                            if (_canComposeMessage)
                              inputWidget()
                            else
                              Padding(
                                padding: const EdgeInsets.only(bottom: 50),
                                child: Center(
                                  child: Text(
                                    _isLeadWithoutIntegration
                                        ? AppLocalizations.of(context)!
                                            .translate(
                                                'no_integration_cannot_send')
                                        : widget.canSendMessage
                                            ? AppLocalizations.of(context)!
                                                .translate(
                                                    'not_premission_to_send_sms')
                                            : AppLocalizations.of(context)!
                                                .translate('24_hour_leads'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontFamily: 'Gilroy',
                                      color: context.appColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _scrollToMessageReply(int messageId) async {
    int messageIndex = -1;

    while (mounted) {
      final state = context.read<MessagingCubit>().state;
      if (state is! MessagesCollectionState) {
        return;
      }

      messageIndex = state.messages.indexWhere((msg) => msg.id == messageId);
      if (messageIndex != -1) {
        break;
      }

      if (state.hasReachedMax) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!
                  .translate('message_not_found_in_history'),
            ),
            backgroundColor: context.appColors.error,
          ),
        );
        return;
      }

      await context.read<MessagingCubit>().loadOlderPage(
            widget.chatId,
            chatType: widget.endPointInTab,
          );
    }

    if (!_scrollControllerMessage.isAttached || messageIndex == -1) return;

    await _scrollControllerMessage.scrollTo(
      index: messageIndex,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
    );

    setState(() {
      _highlightedMessageId = messageId;
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightedMessageId == messageId) {
        setState(() {
          _highlightedMessageId = null;
        });
      }
    });
  }

  Widget messageListUi() {
    return BlocBuilder<MessagingCubit, MessagingState>(
      builder: (context, state) {
        final localizations = AppLocalizations.of(context)!;
        debugPrint(
            '=================-=== messageListUi: Building with state: $state');

        if (state is MessagesPartialErrorState) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 64, color: context.appColors.warning),
                SizedBox(height: 16),
                Text(
                  localizations.translate('partial_connection_error'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Gilroy',
                    color: context.appColors.warning,
                  ),
                ),
                SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    state.error,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontFamily: 'Gilroy',
                      color: context.appColors.textSecondary,
                    ),
                  ),
                ),
                SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        context.read<MessagingCubit>().getMessagesWithFallback(
                            widget.chatId,
                            chatType: widget.endPointInTab);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.appColors.warning,
                        foregroundColor: context.appColors.textInverse,
                        padding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      child: Text(
                        localizations.translate('retry'),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    TextButton(
                      onPressed: () {
                        context.read<MessagingCubit>().showEmptyChat();
                      },
                      child: Text(
                        localizations.translate('empty_chat'),
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          color: context.appColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        if (state is MessagesErrorState) {
          if (state.error.contains('No host specified in URI null')) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline,
                      size: 64, color: context.appColors.error),
                  SizedBox(height: 16),
                  Text(
                    localizations.translate('server_connection_error'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Gilroy',
                      color: context.appColors.error,
                    ),
                  ),
                  SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      context.read<MessagingCubit>().getMessagesWithFallback(
                          widget.chatId,
                          chatType: widget.endPointInTab);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.appColors.error,
                      foregroundColor: context.appColors.textInverse,
                    ),
                    child: Text(localizations.translate('retry_attempt')),
                  ),
                  SizedBox(height: 12),
                  TextButton(
                    onPressed: () {
                      context.read<MessagingCubit>().showEmptyChat();
                    },
                    child: Text(localizations.translate('open_empty_chat')),
                  ),
                ],
              ),
            );
          }
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(localizations.translate('messages_load_error')),
                SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    context.read<MessagingCubit>().getMessagesWithFallback(
                        widget.chatId,
                        chatType: widget.endPointInTab);
                  },
                  child: Text(localizations.translate('retry')),
                ),
              ],
            ),
          );
        }

        if (state is MessagesLoadingState) {
          return Center(child: CircularProgressIndicator.adaptive());
        }
        if (state is MessagesCollectionState) {
          final messages = state.messages;
          _scheduleVoiceCatalog(messages);
          debugPrint('messageListUi: Rendering ${messages.length} messages');
          final pinnedMessages = state.pinnedMessages;
          final hasLeadPinnedHeader = _shouldShowLeadChannelBanner;
          final topOverlayOffset = hasLeadPinnedHeader ? 88.0 : 0.0;

          if (messages.isEmpty) {
            return Stack(
              children: [
                Center(
                  child: Text(
                    AppLocalizations.of(context)!.translate('not_sms'),
                    style: TextStyle(color: context.appColors.textPrimary),
                  ),
                ),
                if (_shouldShowLeadChannelBanner)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _buildLeadChannelBanner(),
                  ),
              ],
            );
          }

          debugPrint(
              '=================-=== Rendering messageListUi: integrationUsername=$integrationUsername, channelName=$channelName');

          return Stack(
            children: [
              GestureDetector(
                onTap: () {
                  _dismissKeyboard();
                },
                child: Padding(
                  padding: EdgeInsets.only(
                    top: topOverlayOffset,
                    left: 8,
                    right: 8,
                    bottom: (_isInstagramCommentChannel &&
                            _instagramResponseType == null)
                        ? 80
                        : 0,
                  ),
                  child: NotificationListener<ScrollStartNotification>(
                    onNotification: (notification) {
                      if (notification.dragDetails != null) {
                        _dismissKeyboard();
                      }
                      return false;
                    },
                    child: ScrollablePositionedList.builder(
                      itemScrollController: _scrollControllerMessage,
                      itemPositionsListener: _itemPositionsListener,
                      itemCount:
                          messages.length + (state.isLoadingMore ? 1 : 0),
                      reverse: true,
                      itemBuilder: (context, index) {
                        if (index >= messages.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          );
                        }

                        final message = messages[index];
                        final messageDate =
                            DateTime.parse(message.createMessateTime).toLocal();

                        bool shouldShowDate = false;
                        if (index == messages.length - 1) {
                          shouldShowDate = true;
                        } else {
                          final previousMessage = messages[index + 1];
                          final previousMessageDate =
                              DateTime.parse(previousMessage.createMessateTime)
                                  .toLocal();
                          shouldShowDate =
                              !isSameDay(messageDate, previousMessageDate);
                        }

                        bool isFirstMessage = index == messages.length - 1;

                        List<Widget> widgets = [];

                        // «Диалог #N создан / закрыт» между сообщениями.
                        // В поиске не показываем: лента там не сплошная.
                        final dialogTimeline =
                            (state.searchQuery ?? '').trim().isEmpty
                            ? _dialogCubit.state.timeline
                            : const <ChatDialogTimelineEvent>[];
                        final dialogEventsAbove = dialogTimeline.isEmpty
                            ? const <ChatDialogTimelineEvent>[]
                            : ChatDialogTimelineEvent.above(
                                dialogTimeline,
                                messageAt:
                                    DateTime.parse(message.createMessateTime),
                                olderMessageAt: index + 1 < messages.length
                                    ? DateTime.tryParse(messages[index + 1]
                                        .createMessateTime)
                                    : null,
                                includeOlder: state.hasReachedMax,
                              );
                        // События прошлых дней — над плашкой даты,
                        // события этого дня — под ней, как на вебе.
                        for (final event in dialogEventsAbove) {
                          if (!isSameDay(event.at.toLocal(), messageDate)) {
                            widgets.add(_buildDialogEventDivider(event));
                          }
                        }

                        if (shouldShowDate) {
                          final appearance = ChatAppearanceScope.of(context);
                          widgets.add(
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 16, bottom: 8),
                              child: GestureDetector(
                                onTap: () => _showDatePicker(context, messages),
                                child: Center(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: appearance.chromeBlurSigma(),
                                        sigmaY: appearance.chromeBlurSigma(),
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: appearance
                                              .chromeSurfaceColor(context),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: context
                                                .appColors.borderSubtle
                                                .withValues(alpha: 0.28),
                                          ),
                                        ),
                                        child: Text(
                                          formatDate(messageDate),
                                          style: TextStyle(
                                            fontSize: appearance.scaledFont(13),
                                            fontFamily: "Gilroy",
                                            fontWeight: FontWeight.w600,
                                            color:
                                                context.appColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        final effectiveMessage =
                            _messageWithLocalReactions(message);
                        final mediaGroupMessages = _collectMediaGroupMessages(
                          messages,
                          index,
                        );
                        final shouldSkipAsGroupedMedia =
                            _shouldSkipGroupedMediaMessage(
                          messages,
                          index,
                        );

                        for (final event in dialogEventsAbove) {
                          if (isSameDay(event.at.toLocal(), messageDate)) {
                            widgets.add(_buildDialogEventDivider(event));
                          }
                        }
                        if (!shouldSkipAsGroupedMedia) {
                          widgets.add(
                            MessageItemWidget(
                              message: effectiveMessage,
                              mediaGroupMessages: mediaGroupMessages,
                              chatId: widget.chatId,
                              chatItem: widget.chatItem,
                              chatUniqueId: widget.chatUniqueId,
                              endPointInTab: widget.endPointInTab,
                              isInstagramCommentChannel:
                                  _isInstagramCommentChannel,
                              onInstagramReplyTap: (type) {
                                final resolvedType =
                                    type ?? _instagramResponseType;
                                if (resolvedType == null) {
                                  _showInstagramResponseTypePicker(message);
                                  return;
                                }
                                setState(() {
                                  _instagramResponseType = resolvedType;
                                });
                                context
                                    .read<MessagingCubit>()
                                    .setReplyMessage(message);
                                Future<void>.delayed(
                                  const Duration(milliseconds: 50),
                                  () {
                                    if (_focusNode.canRequestFocus) {
                                      _focusNode.requestFocus();
                                    }
                                  },
                                );
                              },
                              isPostExpanded:
                                  _expandedPostIds.contains(message.id),
                              onTogglePost: () {
                                setState(() {
                                  if (_expandedPostIds.contains(message.id)) {
                                    _expandedPostIds.remove(message.id);
                                  } else {
                                    _expandedPostIds.add(message.id);
                                  }
                                });
                              },
                              apiServiceDownload: widget.apiServiceDownload,
                              baseUrl: baseUrl,
                              onReplyTap: _scrollToMessageReply,
                              highlightedMessageId: _highlightedMessageId,
                              onMenuStateChanged: (isOpen) {
                                setState(() {
                                  _isMenuOpen = isOpen;
                                });
                              },
                              isMenuOpen: _isMenuOpen,
                              focusNode: _focusNode,
                              isRead: message.isRead,
                              isFirstMessage: isFirstMessage,
                              referralBody:
                                  state.hasReachedMax ? referralBody : null,
                              onTargetReferralTap:
                                  isFirstMessage && _chatAdvertising != null
                                      ? _openTargetMediaUrl
                                      : null,
                              isGroupChat: _isGroupChat,
                              chatChannelName: channelName,
                              companionName: _headerChatName.isNotEmpty
                                  ? _headerChatName
                                  : null,
                              canSendMessageInChat: widget.canSendMessage,
                              onDeliveryErrorTap: message.deliveryStatus ==
                                      MessageDeliveryStatus.failed
                                  ? () => _showFailedMessageActions(message)
                                  : null,
                              onReactionToggle: _canUseReactionsInCurrentChat
                                  ? _toggleMessageReaction
                                  : null,
                              // Оценку показываем только на ИИ-сообщениях.
                              onRateMessage: _rateAiMessage,
                            ),
                          );
                        }
                        if (index == 0 && dialogTimeline.isNotEmpty) {
                          for (final event in ChatDialogTimelineEvent.below(
                            dialogTimeline,
                            newestMessageAt:
                                DateTime.parse(message.createMessateTime),
                          )) {
                            widgets.add(_buildDialogEventDivider(event));
                          }
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: widgets,
                        );
                      },
                    ),
                  ),
                ),
              ),
              if (_stickyDateLabel != null && !_isNearBottom)
                Positioned(
                  top: (_shouldShowLeadChannelBanner ? 88 : 8) +
                      (pinnedMessages.isNotEmpty ? 52 : 0),
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(child: _buildStickyDateChip(_stickyDateLabel!)),
                  ),
                ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    if (_shouldShowLeadChannelBanner) _buildLeadChannelBanner(),
                    if (pinnedMessages.isNotEmpty)
                      Material(
                        color: context.appColors.overlay.withValues(alpha: 0.0),
                        child: PinnedMessageWidget(
                          message: pinnedMessages.last.text,
                          onUnpin: () {
                            context
                                .read<MessagingCubit>()
                                .unpinMessage(pinnedMessages.last);
                          },
                          onTap: () {
                            _scrollToMessageReply(pinnedMessages.last.id);
                            if (pinnedMessages.isNotEmpty) {
                              final updatedPinnedMessages =
                                  List<Message>.from(pinnedMessages);
                              final firstPinnedMessage =
                                  updatedPinnedMessages.removeAt(0);
                              updatedPinnedMessages.add(firstPinnedMessage);
                              context
                                  .read<MessagingCubit>()
                                  .updatePinnedMessages(updatedPinnedMessages);
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              if (_isMenuOpen)
                Positioned.fill(
                  child: Container(
                    color: context.appColors.overlay.withValues(alpha: 0.3),
                  ),
                ),
              Positioned(
                right: 14,
                bottom: 18,
                child: _buildScrollToBottomButton(),
              ),
            ],
          );
        }
        return Container();
      },
    );
  }

  Widget inputWidget() {
    if (widget.endPointInTab == 'lead' && channelName == null) {
      return const SizedBox.shrink();
    }
    if (_isInstagramCommentChannel && _instagramResponseType == null) {
      return _buildInstagramReplyHint();
    }

    return SafeArea(
      bottom: true,
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isInstagramCommentChannel && _instagramResponseType != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.check_circle,
                      size: 16, color: context.appColors.success),
                  const SizedBox(width: 6),
                  Text(
                    _instagramResponseType == 'direct'
                        ? AppLocalizations.of(context)!
                            .translate('answer_direct')
                        : AppLocalizations.of(context)!
                            .translate('answer_comment'),
                    style: TextStyle(
                        fontSize: 12, color: context.appColors.textSecondary),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _showInstagramResponseTypePicker(null),
                    child:
                        Text(AppLocalizations.of(context)!.translate('edit')),
                  ),
                ],
              ),
            ),
          InputField(
            onSend: _onSendInButton,
            onAttachFile: _onPickFilePressed,
            focusNode: _focusNode,
            isLeadChat: widget.endPointInTab == 'lead',
            onGenerateAiDraft: _isPendingGreenApiChat
                ? null
                : () {
                    // Черновик только когда чат уже есть — ИИ отвечает по истории.
                    return widget.apiService.generateChatAiDraft(widget.chatId);
                  },
            onGenerateAiInstruct: _isPendingGreenApiChat
                ? null
                : (String instruction, String type) async {
                    final text = await widget.apiService.generateChatAiInstruct(
                      chatId: widget.chatId,
                      instruction: instruction,
                      type: type,
                    );
                    if (type == 'immediate') {
                      await context.read<MessagingCubit>().refreshLatestPage(
                        widget.chatId,
                        chatType: widget.endPointInTab,
                      );
                      _scrollToBottom(force: true);
                    }
                    return text;
                  },
            onRecordVoice: () {
              debugPrint('Record voice triggered');
            },
            messageController: _messageController,
            sendRequestFunction: (File soundFile, String time) async {
              if (_guardPendingGreenApiNonText()) return;
              final myName = await _getMyDisplayName();
              Duration calculateDuration(String time) {
                List<String> parts = time.split(':');
                int minutes = int.parse(parts[0]);
                int seconds = int.parse(parts[1]);
                return Duration(minutes: minutes, seconds: seconds);
              }

              final tempMessage = Message(
                id: -DateTime.now().millisecondsSinceEpoch,
                text: AppLocalizations.of(context)!.translate('voice_message'),
                type: 'voice',
                createMessateTime: DateTime.now().toUtc().toIso8601String(),
                isMyMessage: true,
                senderName: myName,
                filePath: soundFile.path,
                duration: calculateDuration(time),
              );

              context.read<MessagingCubit>().addLocalMessage(tempMessage);
              _scrollToBottom(force: true);

              await _playSound();

              String inputPath = soundFile.path;
              String outputPath = await getOutputPath('converted_file.ogg');

              File? convertedFile =
                  await convertAudioFile(inputPath, outputPath);

              if (convertedFile != null) {
                String uploadUrl = '$baseUrl/chat/sendVoice/${widget.chatId}';
                await uploadFile(convertedFile, uploadUrl);
              } else {
                debugPrint('Conversion failed');
              }
              try {
                await widget.apiService.sendChatAudioFile(
                  widget.chatId,
                  soundFile,
                  responseType: _isInstagramCommentChannel
                      ? _instagramResponseType
                      : null,
                );
              } catch (e) {
                context.read<ListenSenderVoiceCubit>().updateValue(false);
              }
              context.read<ListenSenderVoiceCubit>().updateValue(false);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInstagramReplyHint() {
    return SafeArea(
      bottom: true,
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: context.appColors.surfacePrimary,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.appColors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: context.appColors.shadow.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.appColors.backgroundSecondary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.swipe_left_alt_rounded,
                  color: context.appColors.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!
                      .translate('instagram_comment_reply_hint'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.appColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> getOutputPath(String fileName) async {
    final directory = await getTemporaryDirectory();
    return '${directory.path}/$fileName';
  }

  Future<void> setUpServices() async {
    debugPrint(
        '=================-=== 🔌 ChatSmsScreen: setUpServices() STARTED');

    if (baseUrl.isEmpty || baseUrl == 'null') {
      debugPrint('=================-=== BaseURL not initialized, fetching...');
      baseUrl = await apiService.getDynamicBaseUrl();

      if (baseUrl.isEmpty || baseUrl == 'null') {
        debugPrint(
            '=================-=== ❌ Failed to get baseURL, aborting socket setup');
        return;
      }
    }

    debugPrint('=================-=== ✅ BaseURL for socket: $baseUrl');

    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');
    if (token == null || token.isEmpty) {
      debugPrint('❌ Error: Token is null or empty');
      return;
    }
    debugPrint('✅ Token retrieved successfully');

    final enteredDomainMap = await ApiService().getEnteredDomain();
    String? enteredMainDomain = enteredDomainMap['enteredMainDomain'];
    String? enteredDomain = enteredDomainMap['enteredDomain'];

    String? verifiedDomain = await ApiService().getVerifiedDomain();
    debugPrint(
        '=================-=== 📡 Domain check: enteredMainDomain=$enteredMainDomain, enteredDomain=$enteredDomain, verifiedDomain=$verifiedDomain');

    if (enteredMainDomain == null || enteredDomain == null) {
      if (verifiedDomain != null && verifiedDomain.isNotEmpty) {
        enteredMainDomain = verifiedDomain.split('-back.').last;
        enteredDomain = verifiedDomain.split('-back.').first;
        debugPrint(
            '=================-=== ✅ Using verifiedDomain: $verifiedDomain → mainDomain=$enteredMainDomain, domain=$enteredDomain');
      } else if (baseUrl.isNotEmpty && baseUrl != 'null') {
        final urlPattern = RegExp(r'https://(.+?)-back\.(.+?)(/|$)');
        final match = urlPattern.firstMatch(baseUrl);
        if (match != null) {
          enteredDomain = match.group(1);
          enteredMainDomain = match.group(2);
          debugPrint(
              '✅ Extracted from baseUrl: domain=$enteredDomain, mainDomain=$enteredMainDomain');

          await prefs.setString('enteredMainDomain', enteredMainDomain!);
          await prefs.setString('enteredDomain', enteredDomain!);
        } else {
          debugPrint(
              '=================-=== ❌ Failed to parse baseUrl, aborting socket setup');
          return;
        }
      } else {
        debugPrint(
            '=================-=== ❌ No domain configuration available, aborting socket setup');
        return;
      }
    }

    debugPrint(
        '=================-=== ✅ Final domains for socket: $enteredDomain-back.$enteredMainDomain');

    final socketUrl = 'wss://soketi.$enteredMainDomain/app/app-key';
    final authUrl =
        'https://$enteredDomain-back.$enteredMainDomain/broadcasting/auth';

    debugPrint('=================-=== 🔌 Socket URL: $socketUrl');
    debugPrint('=================-=== 🔌 Auth URL: $authUrl');

    final customOptions = PusherChannelsOptions.custom(
      uriResolver: (metadata) => Uri.parse(socketUrl),
      metadata: PusherChannelsOptionsMetadata.byDefault(),
    );

    final client = createLoggedPusherClient(
      options: customOptions,
      connectionErrorHandler: (exception, trace, refresh) {
        debugPrint(
            '=================-=== ❌ Socket connection error: $exception');
        // refresh() уже переподключает сокет. Второй connect() через 5 секунд
        // заново авторизовал все presence-каналы этого чата.
        if (_isDisposing) return;
        refresh();
      },
      minimumReconnectDelayDuration: const Duration(seconds: 3),
    );
    socketClient = client;

    String chatIdentifier = widget.chatUniqueId ?? widget.chatId.toString();
    if (widget.chatUniqueId == null || widget.chatUniqueId!.isEmpty) {
      try {
        final chatData = await widget.apiService.getChatById(widget.chatId);
        if (chatData.uniqueId != null && chatData.uniqueId!.isNotEmpty) {
          chatIdentifier = chatData.uniqueId!;
        }
      } catch (e) {
        debugPrint(
            '=================-=== ⚠️ Failed to resolve chat unique_id: $e');
      }
    }
    final channelName = 'presence-v2.chat.$chatIdentifier';
    final legacyReactionChannelName = 'presence-chat.$chatIdentifier';

    debugPrint(
        '=================-=== 📱 Chat identifier for socket: $chatIdentifier (uniqueId: ${widget.chatUniqueId}, chatId: ${widget.chatId})');
    debugPrint('=================-=== 📢 Channel name: $channelName');
    debugPrint(
        '=================-=== 📢 Legacy reaction channel: $legacyReactionChannelName');

    final myPresenceChannel = client.presenceChannel(
      channelName,
      authorizationDelegate:
          EndpointAuthorizableChannelTokenAuthorizationDelegate
              .forPresenceChannel(
        authorizationEndpoint: Uri.parse(authUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'X-Tenant': '$enteredDomain-back',
        },
        onAuthFailed: (exception, trace) {
          debugPrint(
              '=================-=== ❌ Auth failed for $channelName: $exception');
        },
      ),
    );

    final legacyReactionPresenceChannel = client.presenceChannel(
      legacyReactionChannelName,
      authorizationDelegate:
          EndpointAuthorizableChannelTokenAuthorizationDelegate
              .forPresenceChannel(
        authorizationEndpoint: Uri.parse(authUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'X-Tenant': '$enteredDomain-back',
        },
        onAuthFailed: (exception, trace) {
          debugPrint(
              '=================-=== ❌ Auth failed for $legacyReactionChannelName: $exception');
        },
      ),
    );

    client.onConnectionEstablished.listen((_) {
      debugPrint(
          '=================-=== ✅ Socket connected successfully for chatIdentifier: $chatIdentifier');
      myPresenceChannel.subscribeIfNotUnsubscribed();
      debugPrint('=================-=== ✅ Subscribed to channel: $channelName');
      legacyReactionPresenceChannel.subscribeIfNotUnsubscribed();
      debugPrint(
          '=================-=== ✅ Subscribed to channel: $legacyReactionChannelName');
    });

    myPresenceChannel.bind('pusher:subscription_succeeded').listen((event) {
      debugPrint(
          '=================-=== ✅✅✅ CHAT_SMS: Successfully subscribed to $channelName');
      debugPrint(
          '=================-=== ✅✅✅ CHAT_SMS: Subscription data: ${event.data}');
    });

    myPresenceChannel.bind('pusher:subscription_error').listen((event) {
      debugPrint(
          '=================-=== ❌❌❌ CHAT_SMS: Subscription error for $channelName: ${event.data}');
    });

    legacyReactionPresenceChannel
        .bind('pusher:subscription_succeeded')
        .listen((event) {
      debugPrint(
          '=================-=== ✅✅✅ CHAT_SMS: Successfully subscribed to $legacyReactionChannelName');
      debugPrint(
          '=================-=== ✅✅✅ CHAT_SMS: Legacy subscription data: ${event.data}');
    });

    legacyReactionPresenceChannel
        .bind('pusher:subscription_error')
        .listen((event) {
      debugPrint(
          '=================-=== ❌❌❌ CHAT_SMS: Subscription error for $legacyReactionChannelName: ${event.data}');
    });

    myPresenceChannel.bind('pusher:member_added').listen((event) {
      debugPrint(
          '=================-=== 👤👤👤 CHAT_SMS: Member added: ${event.data}');
    });

    myPresenceChannel.bind('pusher:member_removed').listen((event) {
      debugPrint(
          '=================-=== 👤👤👤 CHAT_SMS: Member removed: ${event.data}');
    });

    debugPrint(
        '=================-=== 🎯🎯🎯 CHAT_SMS: Registering chat.updated listener for $channelName...');

    myPresenceChannel.bind('chat.updated').listen((event) async {
      debugPrint(
          '=================-=== 🔔 CHAT_SMS (ChatUpdated): ===== RECEIVED EVENT =====');

      try {
        final rawData = json.decode(event.data);
        debugPrint('=================-=== 🔔 CHAT_SMS: Raw data: $rawData');

        final chatData = rawData['chat'];
        final eventChatId = chatData?['id'];

        debugPrint(
            '=================-=== 🔔 CHAT_SMS: eventChatId=$eventChatId, widget.chatId=${widget.chatId}');

        if (eventChatId != widget.chatId) {
          debugPrint(
              '=================-=== ⚠️ CHAT_SMS: Different chat, ignoring');
          return;
        }
        debugPrint(
            '=================-=== ℹ️ CHAT_SMS: chat.updated received for active chat, skipping history reload');
      } catch (e) {
        debugPrint('=================-=== ❌ CHAT_SMS (ChatUpdated): ERROR: $e');
      }
    });
    debugPrint(
        '=================-=== ✅✅✅ CHAT_SMS: chat.updated listener registered');

    // ✅ ИСПРАВЛЕНО: Сервер отправляет событие как 'chat.message' (broadcastAs), а не 'MessageSent'
    debugPrint(
        '=================-=== 🎯🎯🎯 CHAT_SMS: Registering chat.message listener for $channelName...');
    chatSubscribtion =
        myPresenceChannel.bind('chat.message').listen((event) async {
      debugPrint('\n\n');
      debugPrint(
          '======================================================================');
      debugPrint('🚀 [SOCKET] chat.message RECEIVED!');
      debugPrint(
          '======================================================================');

      try {
        if (event.data == null || event.data.trim().isEmpty) {
          debugPrint('❌ [SOCKET] chat.message: event.data is empty!');
          return;
        }

        final rawData = json.decode(event.data);
        Map<String, dynamic> messageData;
        if (rawData is Map &&
            rawData['message'] != null &&
            rawData['message'] is Map) {
          messageData = rawData['message'] as Map<String, dynamic>;
        } else if (rawData is Map && rawData['id'] != null) {
          messageData = rawData as Map<String, dynamic>;
        } else {
          return;
        }

        final messageId = messageData['id'] as int?;
        final text = messageData['text'] as String?;
        final type = messageData['type'] as String? ?? 'text';
        final isMyMessageFromServer = messageData['is_my_message'];

        final senderData = messageData['sender'];
        String? senderId;
        String? senderType;
        String? senderName;

        if (senderData is Map) {
          senderId = senderData['id']?.toString();
          senderType = senderData['type']?.toString();
          senderName = senderData['name']?.toString();
        }

        final prefs = await SharedPreferences.getInstance();
        final myUserId = prefs.getString('userID') ?? '';
        final globalUserId = userID.value;
        debugPrint('🏠 [SOCKET] MY DEVICE USER ID (Prefs): "$myUserId"');
        debugPrint('🌍 [SOCKET] GLOBAL USER ID (Variable): "$globalUserId"');

        final isLeadChat = widget.endPointInTab == 'lead';
        debugPrint('📁 [SOCKET] IS LEAD CHAT: $isLeadChat');

        // Parse isMyMessageFromServer safely
        bool? parsedIsMyMessageFromServer;
        if (isMyMessageFromServer != null) {
          if (isMyMessageFromServer is bool) {
            parsedIsMyMessageFromServer = isMyMessageFromServer;
          } else if (isMyMessageFromServer is int) {
            parsedIsMyMessageFromServer = isMyMessageFromServer == 1;
          } else if (isMyMessageFromServer is String) {
            parsedIsMyMessageFromServer =
                isMyMessageFromServer.toLowerCase() == 'true' ||
                    isMyMessageFromServer == '1';
          }
        }

        final isMyMessageResult = await _determineIsMyMessage(
          messageSenderId: senderId,
          messageSenderType: senderType,
          messageSenderName: senderName,
          myUserId: myUserId.isNotEmpty ? myUserId : globalUserId,
          isLeadChat: isLeadChat,
          isMyMessageFromServer: parsedIsMyMessageFromServer,
          debugContext: 'SOCKET chat.message',
        );

        debugPrint('🎯 [SOCKET] FINAL isMyMessage RESULT: $isMyMessageResult');

        ForwardedMessage? forwardedMessage;
        if (messageData['forwarded_message'] != null) {
          try {
            forwardedMessage =
                ForwardedMessage.fromJson(messageData['forwarded_message']);
            debugPrint('↪️ [SOCKET] Forwarded message detected and parsed');
          } catch (e) {
            debugPrint('⚠️ [SOCKET] Error parsing forwarded_message: $e');
          }
        }

        final myName = await _getMyDisplayName();
        final fallbackCompanionName =
            _isGroupChat == true ? '' : _headerChatName;

        final senderDisplayName = isMyMessageResult
            ? (senderName ?? myName)
            : (senderName ?? fallbackCompanionName);
        final locationData = messageData['location'];
        final latitude = _parseCoordinate(messageData['lattitude'] ??
            messageData['latitude'] ??
            (locationData is Map
                ? locationData['lattitude'] ?? locationData['latitude']
                : null));
        final longitude = _parseCoordinate(messageData['longitude'] ??
            (locationData is Map ? locationData['longitude'] : null));
        final inferredLocation =
            Message.extractLocationCoordinatesFromText(text ?? '');
        final resolvedLatitude = latitude ?? inferredLocation?['latitude'];
        final resolvedLongitude = longitude ?? inferredLocation?['longitude'];
        var resolvedType = Message.resolveIncomingType(
          type,
          text ?? '',
          latitude: resolvedLatitude,
          longitude: resolvedLongitude,
          filePath: messageData['file_path']?.toString(),
        );
        if (messageData['voice_duration'] != null &&
            resolvedType != 'location') {
          resolvedType = 'voice';
        }

        final msg = Message(
          id: messageId ?? -1,
          text: text ??
              (type == 'voice'
                  ? AppLocalizations.of(context)!.translate('voice_message')
                  : type),
          type: resolvedType,
          createMessateTime:
              messageData['created_at'] ?? DateTime.now().toIso8601String(),
          isMyMessage: isMyMessageResult,
          senderName: senderDisplayName,
          filePath: messageData['file_path']?.toString(),
          latitude: resolvedLatitude,
          longitude: resolvedLongitude,
          duration: parseVoiceDuration(messageData['voice_duration']),
          forwardedMessage: forwardedMessage,
        );

        debugPrint(
            '✨ [SOCKET] Message object created: id=${msg.id}, isMyMsg=${msg.isMyMessage}, senderName="${msg.senderName}"');

        if (_isSendingFilesNow && !msg.isMyMessage) {
          debugPrint(
              '⏸️ [SOCKET] chat.message queued during active send: id=${msg.id}');
          _queueSocketMessageDuringSend(msg);
          return;
        }

        if (mounted) {
          debugPrint('📡 [SOCKET] Dispatching message to MessagingCubit...');
          context.read<MessagingCubit>().mergeIncomingMessage(msg);
        }

        if (!msg.isMyMessage) {
          _audioPlayer
              .setAsset('assets/audio/get.mp3')
              .then((_) => _audioPlayer.play())
              .catchError((e) => debugPrint('⚠️ Sound error: $e'));
        }

        if (msg.isMyMessage || _isNearBottom) {
          _scrollToBottom(force: true);
          if (!msg.isMyMessage) {
            _markMessagesAsRead();
          }
        } else {
          _registerIncomingMessageForScrollButton(msg);
        }
        debugPrint('✅ [SOCKET] chat.message processing FINISHED');
        debugPrint(
            '======================================================================');
      } catch (e, stackTrace) {
        debugPrint('❌ [SOCKET] FATAL ERROR in chat.message listener: $e');
        debugPrint('$stackTrace');
        debugPrint(
            '======================================================================');
      }
    });
    debugPrint(
        '=================-=== ✅✅✅ CHAT_SMS: chat.message listener registered');

    _bindMessageEditedAliasesToChannel(
      channel: myPresenceChannel,
      channelName: channelName,
      logPrefix: '[CHAT PRESENCE]',
    );
    debugPrint(
        '=================-=== ✅✅✅ CHAT_SMS: chat.messageEdited listeners registered');

    const reactionEventAliases = [
      'chat.messageReacted',
      '.chat.messageReacted',
      'chat.message_reacted',
      '.chat.message_reacted',
      'chat.messageReaction',
      'chat.reactionUpdated',
      'chat.reaction.updated',
      'message.reacted',
      'MessageReacted',
      '.MessageReacted',
      'App\\Events\\MessageReacted',
      '.App\\Events\\MessageReacted',
    ];
    _bindReactionAliasesToChannel(
      channel: myPresenceChannel,
      channelName: channelName,
      reactionEventAliases: reactionEventAliases,
      logPrefix: '[CHAT PRESENCE]',
    );
    _bindReactionAliasesToChannel(
      channel: legacyReactionPresenceChannel,
      channelName: legacyReactionChannelName,
      reactionEventAliases: reactionEventAliases,
      logPrefix: '[CHAT LEGACY PRESENCE]',
    );
    debugPrint(
        '=================-=== ✅✅✅ CHAT_SMS: reaction listeners registered (${reactionEventAliases.length})');

    final chatReactionPrivateChannelNames = <String>{
      'private-v2.chat.$chatIdentifier',
      'private-chat.$chatIdentifier',
      'private-v2.chat.${widget.chatId}',
      'private-chat.${widget.chatId}',
    };
    final chatReactionPublicChannelNames = <String>{
      'v2.chat.$chatIdentifier',
      'chat.$chatIdentifier',
      'v2.chat.${widget.chatId}',
      'chat.${widget.chatId}',
    };

    for (final privateName in chatReactionPrivateChannelNames) {
      final privateChannel = client.privateChannel(
        privateName,
        authorizationDelegate:
            EndpointAuthorizableChannelTokenAuthorizationDelegate
                .forPrivateChannel(
          authorizationEndpoint: Uri.parse(authUrl),
          headers: {
            'Authorization': 'Bearer $token',
            'X-Tenant': '$enteredDomain-back',
          },
          onAuthFailed: (exception, trace) {
            debugPrint(
                '=================-=== ❌ Auth failed for $privateName: $exception');
          },
        ),
      );

      client.onConnectionEstablished.listen((_) {
        debugPrint(
            '=================-=== ✅ Subscribing to private reaction channel: $privateName');
        privateChannel.subscribeIfNotUnsubscribed();
      });

      _bindReactionAliasesToChannel(
        channel: privateChannel,
        channelName: privateName,
        reactionEventAliases: reactionEventAliases,
        logPrefix: '[CHAT PRIVATE]',
      );
    }

    for (final publicName in chatReactionPublicChannelNames) {
      final publicChannel = client.publicChannel(publicName);

      client.onConnectionEstablished.listen((_) {
        debugPrint(
            '=================-=== ✅ Subscribing to public reaction channel: $publicName');
        publicChannel.subscribeIfNotUnsubscribed();
      });

      _bindReactionAliasesToChannel(
        channel: publicChannel,
        channelName: publicName,
        reactionEventAliases: reactionEventAliases,
        logPrefix: '[CHAT PUBLIC]',
      );
    }
    // presence-user уже открыт в UserRealtimeSocket.
    // Свой сокет чата его не авторизует: иначе каждый чат снова бьёт broadcasting/auth.
    // Запасные private/public user-каналы убраны по той же причине.
    final userId = prefs.getString('unique_id') ?? '';
    if (userId.isNotEmpty) {
      final userChannelName = 'presence-user.$userId';
      final userPresenceChannel = await UserRealtimeSocket.instance.userChannel();
      if (userPresenceChannel != null && !_isDisposing) {
        debugPrint(
            '=================-=== 🎯 CHAT_SMS: reuse shared $userChannelName');
        _sharedUserSubscriptions.add(
          userPresenceChannel.bind('chat.updated').listen((event) async {
            debugPrint('🔔🔔🔔 CHAT_SMS (USER CHANNEL): Received chat.updated!');

            try {
              final chatData = json.decode(event.data);
              final chatObj = chatData['chat'];
              final eventChatId = chatObj?['id'];

              if (eventChatId != widget.chatId) {
                return;
              }

              final prefs = await SharedPreferences.getInstance();
              final myUserId = prefs.getString('userID') ?? '';

              String? extractedName;

              String? resolveNameFromMap(Map<dynamic, dynamic> data) {
                final firstName = data['name']?.toString() ?? '';
                final lastName = data['lastname']?.toString() ?? '';
                final fullName = '$firstName $lastName'.trim();
                return fullName.isNotEmpty ? fullName : null;
              }

              final chatUsers = chatObj?['chatUsers'];
              if (chatUsers is List) {
                for (final user in chatUsers) {
                  if (user is Map) {
                    final participant = user['participant'];
                    if (participant is Map) {
                      final participantId = participant['id']?.toString();
                      if (participantId != null &&
                          participantId.isNotEmpty &&
                          participantId != myUserId) {
                        extractedName = resolveNameFromMap(participant);
                        if (extractedName != null) break;
                      }
                    }
                  }
                }
              }

              if (extractedName == null) {
                final user = chatObj?['user'];
                if (user is Map) {
                  final userId = user['id']?.toString();
                  if (userId != null && userId.isNotEmpty && userId != myUserId) {
                    extractedName = resolveNameFromMap(user);
                  }
                }
              }

              if (extractedName == null) {
                final chatName = chatObj?['name'];
                if (chatName is String && chatName.trim().isNotEmpty) {
                  extractedName = chatName.trim();
                }
              }

              if (mounted &&
                  extractedName != null &&
                  extractedName.isNotEmpty &&
                  (_cachedCompanionName == null ||
                      _cachedCompanionName!.isEmpty)) {
                setState(() {
                  _cachedCompanionName = extractedName;
                });
                debugPrint(
                    '✅ Обновлено имя собеседника из chat.updated: $extractedName');
              }
            } catch (e) {
              debugPrint('❌ Ошибка парсинга chat.updated: $e');
            }
          }),
        );
        _sharedUserSubscriptions.addAll(
          _bindMessageEditedAliasesToChannel(
            channel: userPresenceChannel,
            channelName: userChannelName,
            logPrefix: '[USER PRESENCE]',
          ),
        );
        _sharedUserSubscriptions.addAll(
          _bindReactionAliasesToChannel(
            channel: userPresenceChannel,
            channelName: userChannelName,
            reactionEventAliases: reactionEventAliases,
            logPrefix: '[USER PRESENCE]',
          ),
        );
      }
    }

    try {
      debugPrint('=================-=== 🚀 Initiating socket connection...');
      await client.connect();
      debugPrint(
          '=================-=== ✅ Socket connection initiated successfully');
    } catch (e) {
      debugPrint('=================-=== ❌ Error connecting to socket: $e');
    }

    debugPrint(
        '=================-=== 🔌 ChatSmsScreen: setUpServices() COMPLETED');
  }

  /// Instagram отвечает в комментарий только на комментарий клиента.
  /// Если отвечаем на свой ответ, идём по цепочке до сообщения клиента.
  String? _resolveInstagramCommentReplyId(String? replyMessageId) {
    if (!_isInstagramCommentChannel || _instagramResponseType != 'comment') {
      return replyMessageId;
    }
    var currentId = int.tryParse(replyMessageId ?? '');
    if (currentId == null) return replyMessageId;

    final cubit = context.read<MessagingCubit>();
    final visited = <int>{};
    while (visited.add(currentId!)) {
      final message = cubit.findMessageById(currentId);
      if (message == null || !message.isMyMessage) break;
      final parentId = message.forwardedMessage?.id ??
          int.tryParse(message.localReplyMessageId ?? '');
      if (parentId == null || parentId <= 0) break;
      currentId = parentId;
    }
    return currentId.toString();
  }

  Future<void> _onSendInButton(
      String messageText, String? replyMessageId) async {
    final normalizedMessageText = messageText.trim();
    if (normalizedMessageText.isNotEmpty) {
      final resolvedReplyMessageId =
          _resolveInstagramCommentReplyId(replyMessageId);
      final myName = await _getMyDisplayName();
      final localMessage = Message(
        id: -DateTime.now().microsecondsSinceEpoch,
        text: normalizedMessageText,
        type: 'text',
        createMessateTime: DateTime.now().toUtc().toIso8601String(),
        isMyMessage: true,
        senderName: myName,
        deliveryStatus: MessageDeliveryStatus.pending,
        localReplyMessageId: resolvedReplyMessageId,
        localResponseType:
            _isInstagramCommentChannel ? _instagramResponseType : null,
      );

      context.read<MessagingCubit>().addLocalMessage(localMessage);
      _scrollToBottom(force: true);
      unawaited(_playSound().catchError((error) {
        debugPrint('Не удалось воспроизвести звук отправки: $error');
      }));
      _messageController.clear();
      unawaited(ChatDraftStore.instance.clear(widget.chatId));
      await _sendLocalTextMessage(localMessage);
    } else {
      debugPrint('Сообщение пустое, отправка не выполнена');
    }
  }

  Future<void> _sendLocalTextMessage(Message message) async {
    if (!mounted) return;
    final cubit = context.read<MessagingCubit>();
    cubit.mergeMessageUpdate(
      message.copyWith(deliveryStatus: MessageDeliveryStatus.pending),
    );

    try {
      if (_isPendingGreenApiChat) {
        // Первое сообщение создаёт WhatsApp-чат. Остальные уже по chatId.
        final leadId = widget.leadId!;
        final createdChatId = await widget.apiService
            .sendGreenApiLeadMessage(
              leadId: leadId,
              message: message.text,
              forwardedMessageId: message.localReplyMessageId,
              responseType: message.localResponseType,
            )
            .timeout(const Duration(seconds: 30));

        if (!_canMutateMessagingCubit(cubit)) return;
        final currentMessage = cubit.findMessageById(message.id) ?? message;
        cubit.mergeMessageUpdate(
          currentMessage.copyWith(deliveryStatus: MessageDeliveryStatus.sent),
        );
        context.read<ListenSenderTextCubit>().updateValue(false);
        _replaceWithCreatedGreenApiChat(createdChatId);
        return;
      }

      await widget.apiService
          .sendMessage(
            widget.chatId,
            message.text,
            replyMessageId: message.localReplyMessageId,
            responseType: message.localResponseType,
          )
          .timeout(const Duration(seconds: 30));

      if (!_canMutateMessagingCubit(cubit)) return;
      final currentMessage = cubit.findMessageById(message.id) ?? message;
      cubit.mergeMessageUpdate(
        currentMessage.copyWith(deliveryStatus: MessageDeliveryStatus.sent),
      );
      context.read<ListenSenderTextCubit>().updateValue(false);
    } on TimeoutException catch (error) {
      debugPrint('Отправка сообщения всё ещё ожидает подтверждения: $error');
      if (!_canMutateMessagingCubit(cubit)) return;
      final currentMessage = cubit.findMessageById(message.id) ?? message;
      cubit.mergeMessageUpdate(
        currentMessage.copyWith(
          deliveryStatus: MessageDeliveryStatus.pending,
        ),
      );
      unawaited(_persistCurrentChatMessages());
      if (!_isPendingGreenApiChat) {
        _schedulePendingMessageReconciliation(<Message>[currentMessage]);
      }
    } catch (error) {
      debugPrint('Ошибка отправки сообщения через API: $error');
      if (!_canMutateMessagingCubit(cubit)) return;
      final currentMessage = cubit.findMessageById(message.id) ?? message;
      cubit.mergeMessageUpdate(
        currentMessage.copyWith(deliveryStatus: MessageDeliveryStatus.failed),
      );
      unawaited(_persistCurrentChatMessages());
    }
  }

  void _schedulePendingMessageReconciliation(List<Message> messages) {
    for (final message in messages) {
      if (message.id >= 0 ||
          message.deliveryStatus != MessageDeliveryStatus.pending ||
          !_pendingMessageReconciliationIds.add(message.id)) {
        continue;
      }
      unawaited(_reconcilePendingMessage(message.id));
    }
  }

  Future<void> _reconcilePendingMessage(int localMessageId) async {
    const retryDelays = <Duration>[
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
    ];

    try {
      for (final delay in retryDelays) {
        await Future<void>.delayed(delay);
        if (!mounted || _isDisposing) return;

        final cubit = context.read<MessagingCubit>();
        final pendingMessage = cubit.findMessageById(localMessageId);
        if (pendingMessage == null ||
            pendingMessage.deliveryStatus != MessageDeliveryStatus.pending) {
          return;
        }

        await cubit.refreshLatestPage(
          widget.chatId,
          chatType: widget.endPointInTab,
        );

        if (cubit.findMessageById(localMessageId) == null) {
          unawaited(_persistCurrentChatMessages());
          return;
        }
      }
    } finally {
      _pendingMessageReconciliationIds.remove(localMessageId);
    }
  }

  Future<void> _showFailedMessageActions(Message message) async {
    final localizations = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(
                Icons.refresh_rounded,
                color: context.appColors.buttonPrimaryBg,
              ),
              title: Text(localizations.translate('retry_dialog')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _sendLocalTextMessage(message);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: context.appColors.error,
              ),
              title: Text(localizations.translate('delete_for_me')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.read<MessagingCubit>().removeMessageLocally(message.id);
                unawaited(_persistCurrentChatMessages());
              },
            ),
          ],
        ),
      ),
    );
  }

  bool _guardPendingGreenApiNonText() {
    if (!_isPendingGreenApiChat) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.translate('green_api_first_text_only'),
        ),
        backgroundColor: context.appColors.error,
      ),
    );
    return true;
  }

  void _replaceWithCreatedGreenApiChat(int chatId) {
    if (!mounted || chatId <= 0) return;
    // Снимаем скролл со старого экрана, чтобы не ушёл getMessages/0.
    _itemPositionsListener.itemPositions
        .removeListener(_handleVisiblePositionsChanged);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, _, __) => BlocProvider(
          create: (_) => MessagingCubit(ApiService()),
          child: ChatSmsScreen(
            chatItem: widget.chatItem,
            chatId: chatId,
            endPointInTab: widget.endPointInTab,
            canSendMessage: true,
            initialChannelName: widget.initialChannelName ?? 'green_api',
          ),
        ),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  void _onPickFilePressed() async {
    if (_guardPendingGreenApiNonText()) return;
    if (_isAttachmentPickerOpen) return;

    _isAttachmentPickerOpen = true;
    try {
      final result = await showChatMediaPreviewSheet(context: context);
      if (!mounted || result == null) return;

      switch (result.action) {
        case ChatMediaPickerAction.send:
          if (result.items.isNotEmpty) {
            await _sendPickedFiles(result.items, quality: result.quality);
          }
          break;
        case ChatMediaPickerAction.openFilePicker:
          await _pickFilesFromDevice();
          break;
        case ChatMediaPickerAction.openLocationPicker:
          await _openLocationPicker();
          break;
        case ChatMediaPickerAction.openCameraPhoto:
          await _pickPhotoFromCamera(result.quality);
          break;
        case ChatMediaPickerAction.openCameraVideo:
          await _pickVideoFromCamera(result.quality);
          break;
      }
    } finally {
      _isAttachmentPickerOpen = false;
    }
  }

  Future<void> _pickPhotoFromCamera(ChatMediaQuality quality) async {
    final XFile? image =
        await ImagePicker().pickImage(source: ImageSource.camera);
    if (!mounted || image == null) return;

    await _sendPickedFiles(
      [
        PickedChatMedia(
          path: image.path,
          name: image.name,
          isImage: true,
          isVideo: false,
        ),
      ],
      quality: quality,
    );
  }

  Future<void> _pickVideoFromCamera(ChatMediaQuality quality) async {
    final XFile? video =
        await ImagePicker().pickVideo(source: ImageSource.camera);
    if (!mounted || video == null) return;

    await _sendPickedFiles(
      [
        PickedChatMedia(
          path: video.path,
          name: video.name,
          isImage: false,
          isVideo: true,
        ),
      ],
      quality: quality,
    );
  }

  Future<void> _pickFilesFromDevice() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (!mounted || result == null) return;

    final files = result.files
        .where((file) => file.path != null)
        .take(50)
        .map(
          (file) => PickedChatMedia(
            path: file.path!,
            name: file.name,
            isImage: _isImagePath(file.path!),
            isVideo: _isVideoPath(file.path!),
          ),
        )
        .toList();

    if (files.isNotEmpty) {
      await _sendPickedFiles(
        files,
        quality: ChatMediaQuality.hd,
      );
    }
  }

  Future<void> _openLocationPicker() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationPickerScreen(),
      ),
    );
    if (result == null) return;

    await _sendLocationMessage(result);
  }

  Future<void> _sendLocationMessage(PickedLocation location) async {
    try {
      final myName = await _getMyDisplayName();
      final localMessage = Message(
        id: -DateTime.now().millisecondsSinceEpoch,
        text: AppLocalizations.of(context)!.translate('geolocation'),
        type: 'location',
        createMessateTime: DateTime.now().toUtc().toIso8601String(),
        isMyMessage: true,
        senderName: myName,
        latitude: location.latitude,
        longitude: location.longitude,
      );

      context.read<MessagingCubit>().addLocalMessage(localMessage);
      _scrollToBottom(force: true);
      await _playSound();

      await widget.apiService.sendLocation(
        widget.chatId,
        latitude: location.latitude,
        longitude: location.longitude,
        responseType:
            _isInstagramCommentChannel ? _instagramResponseType : null,
      );
    } catch (e) {
      debugPrint('Ошибка отправки местоположения: $e');
    }
  }

  bool _isImagePath(String path) {
    final value = path.toLowerCase();
    return value.endsWith('.jpg') ||
        value.endsWith('.jpeg') ||
        value.endsWith('.png') ||
        value.endsWith('.gif') ||
        value.endsWith('.webp') ||
        value.endsWith('.bmp') ||
        value.endsWith('.heic');
  }

  bool _isVideoPath(String path) {
    final value = path.toLowerCase();
    return value.endsWith('.mp4') ||
        value.endsWith('.mov') ||
        value.endsWith('.m4v') ||
        value.endsWith('.avi') ||
        value.endsWith('.mkv') ||
        value.endsWith('.webm') ||
        value.endsWith('.3gp') ||
        value.endsWith('.mpeg') ||
        value.endsWith('.mpg') ||
        value.endsWith('.mts') ||
        value.endsWith('.m2ts') ||
        value.endsWith('.ts') ||
        value.endsWith('.wmv') ||
        value.endsWith('.flv') ||
        value.endsWith('.hevc');
  }

  Future<void> _sendPickedFiles(
    List<PickedChatMedia> items, {
    required ChatMediaQuality quality,
  }) async {
    final messagingCubit = _messagingCubit ?? context.read<MessagingCubit>();
    final senderFileCubit = context.read<ListenSenderFileCubit>();
    final myName = await _getMyDisplayName();
    try {
      await _chatFileSendService.sendPickedFiles(
        items,
        quality: quality,
        context: ChatFileSendContext(
          chatId: widget.chatId,
          apiService: widget.apiService,
          isInstagramCommentChannel: _isInstagramCommentChannel,
          instagramResponseType: _instagramResponseType,
          myDisplayName: myName,
          onAddLocalMessage: (message) {
            if (!mounted || messagingCubit.isClosed) return;
            messagingCubit.addLocalMessage(message);
            _scrollToBottom(force: true);
          },
          onUpdateLocalMessageProgress: (localMessageId, updatedItems) {
            if (!mounted || messagingCubit.isClosed) return;
            final currentState = messagingCubit.state;
            if (currentState is! MessagesCollectionState) return;
            final localMessage = currentState.messages
                .where((message) => message.id == localMessageId)
                .cast<Message?>()
                .firstWhere((message) => message != null, orElse: () => null);
            if (localMessage == null) return;
            messagingCubit.mergeMessageUpdate(
              localMessage.copyWith(mediaItems: updatedItems),
            );
          },
          onFinalizeLocalMessages: (localMessageIds) {
            if (!mounted || messagingCubit.isClosed) return;
            final currentState = messagingCubit.state;
            if (currentState is! MessagesCollectionState) return;
            for (final localMessageId in localMessageIds) {
              final localMessage = currentState.messages
                  .where((message) => message.id == localMessageId)
                  .cast<Message?>()
                  .firstWhere((message) => message != null, orElse: () => null);
              if (localMessage == null) continue;
              messagingCubit.mergeMessageUpdate(
                localMessage.copyWith(
                  isUploading: false,
                  mediaItems: localMessage.mediaItems
                      .map((item) => item.copyWith(uploadProgress: 1))
                      .toList(),
                ),
              );
            }
          },
          onPersistState: _persistCurrentChatMessages,
          onSentSound: _playSound,
        ),
      );
      senderFileCubit.updateValue(false);
      _flushQueuedSocketMessages();
      unawaited(_persistCurrentChatMessages());
    } catch (e) {
      senderFileCubit.updateValue(false);
      if (_canMutateMessagingCubit(messagingCubit)) {
        _flushQueuedSocketMessages();
      }
      debugPrint('Ошибка пакетной отправки файлов: $e');
    }
  }

  List<Message> _collectMediaGroupMessages(
      List<Message> messages, int startIndex) {
    final current = messages[startIndex];
    if (!_isRenderableMediaMessage(current)) return const [];

    if (current.type == 'media_group') {
      return [current];
    }

    final group = <Message>[current];
    for (int index = startIndex + 1; index < messages.length; index++) {
      final next = messages[index];
      if (!_canBeGroupedTogether(messages[index - 1], next) ||
          group.length >= 10) {
        break;
      }
      group.add(next);
    }
    return group.length > 1 ? group : const [];
  }

  bool _shouldSkipGroupedMediaMessage(List<Message> messages, int index) {
    final current = messages[index];
    if (!_isRenderableMediaMessage(current) || current.type == 'media_group') {
      return false;
    }

    int runStart = index;
    while (runStart > 0 &&
        _canBeGroupedTogether(messages[runStart - 1], messages[runStart])) {
      runStart--;
    }

    final offsetInRun = index - runStart;
    return offsetInRun % 10 != 0;
  }

  bool _isRenderableMediaMessage(Message message) {
    return message.type == 'image' ||
        message.type == 'video' ||
        message.type == 'media_group';
  }

  bool _canBeGroupedTogether(Message first, Message second) {
    if (!_isRenderableMediaMessage(first) ||
        !_isRenderableMediaMessage(second)) {
      return false;
    }

    if (first.type == 'media_group' || second.type == 'media_group') {
      return false;
    }

    if (first.isMyMessage != second.isMyMessage) return false;
    if (first.senderName != second.senderName) return false;

    final firstTime = DateTime.tryParse(first.createMessateTime);
    final secondTime = DateTime.tryParse(second.createMessateTime);
    if (firstTime == null || secondTime == null) return false;

    final difference = firstTime.difference(secondTime).inSeconds.abs();
    return difference <= 90;
  }

  void _restoreChatDraft() {
    final ready = ChatDraftStore.instance.peek(widget.chatId);
    if (ready != null) {
      _applyChatDraft(ready);
    }
    unawaited(ChatDraftStore.instance.ensureLoaded().then((_) {
      if (!mounted || _messageController.text.trim().isNotEmpty) return;
      final draft = ChatDraftStore.instance.peek(widget.chatId);
      if (draft == null) return;
      _applyChatDraft(draft);
    }));
  }

  void _applyChatDraft(String draft) {
    _messageController.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    _messageController.htmlContent = draft;
  }

  void _persistChatDraft() {
    unawaited(
      ChatDraftStore.instance.save(widget.chatId, _messageController.text),
    );
  }

  @override
  void dispose() {
    // ✅ Защита от двойного вызова dispose
    if (_isDisposing) {
      debugPrint(
          '⚠️ ChatSmsScreen.dispose already in progress for chat ${widget.chatId}');
      return;
    }
    _isDisposing = true;

    debugPrint('🗑️ ChatSmsScreen.dispose START for chat ${widget.chatId}');

    _persistChatDraft();
    _dialogTimelineSub?.cancel();
    _dialogCubit.close();

    if (_isPendingGreenApiChat) {
      _searchDebounce?.cancel();
      _itemPositionsListener.itemPositions
          .removeListener(_handleVisiblePositionsChanged);
      _messageController.dispose();
      _searchController.dispose();
      _focusNode.dispose();
      _searchFocusNode.dispose();
      WidgetsBinding.instance.removeObserver(this);
      super.dispose();
      return;
    }

    // ✅ ШАГ 1: Убираем флаг активности (ВАЖНО: передаём chatId для проверки)
    // Это нужно сделать ДО пометки сообщений как прочитанных,
    // чтобы обновления через сокет не инкрементировали счетчик
    // ✅ ИСПРАВЛЕНО: Используем uniqueId для привязки чата
    _chatTracker.clearActiveChat(widget.chatUniqueId, widget.chatId);
    ChatHeartbeatService.instance.stop(widget.chatId);
    if (ChatVoicePlayerService.instance.foregroundChatId == widget.chatId) {
      ChatVoicePlayerService.instance.setForegroundChatId(null);
    }

    // ✅ ШАГ 2: Закрываем сокет-соединение для текущего чата
    unawaited(_closeLegacyChatCache());

    // ✅ ШАГ 3: Закрываем WebSocket соединение, если оно открыто
    if (_webSocket != null && _webSocket!.readyState != WebSocket.closed) {
      _webSocket?.close();
    }

    // ✅ ШАГ 4: Отменяем подписку на события чата через сокет
    if (chatSubscribtion != null) {
      chatSubscribtion?.cancel();
      chatSubscribtion = null;
    }

    // ✅ ШАГ 5: Освобождаем ресурсы контроллеров и фокус-ноды
    _searchDebounce?.cancel();
    _itemPositionsListener.itemPositions
        .removeListener(_handleVisiblePositionsChanged);

    final currentState = _messagingCubit?.state;
    if (currentState is MessagesCollectionState) {
      unawaited(
          _cacheService.cacheMessages(
            widget.chatId,
            currentState.messages,
            chatType: widget.endPointInTab,
          ));
    }

    _messageController.dispose();
    _searchController.dispose();
    for (final subscription in _sharedUserSubscriptions) {
      subscription.cancel();
    }
    _sharedUserSubscriptions.clear();
    socketClient?.dispose();
    _focusNode.dispose();
    _searchFocusNode.dispose();
    WidgetsBinding.instance.removeObserver(this);

    // ✅ ШАГ 6: Обнуляем счетчик непрочитанных сообщений локально
    // Это скрывает счетчик до момента прихода нового сообщения от сервера
    _chatsBloc?.add(ResetUnreadCount(widget.chatId));

    // ✅ ШАГ 7: Помечаем сообщения как прочитанные на сервере, затем обновляем
    // серверные счетчики. Не делаем refresh раньше readMessages, иначе сервер
    // вернет старый unreadCount и перезапишет локальный ноль.
    unawaited(_markMessagesAsReadOnExit());

    debugPrint(
        '=================-=== ✅ ChatSmsScreen.dispose COMPLETED for chat ${widget.chatId}');

    super.dispose();
  }

  Future<void> _closeLegacyChatCache() async {
    try {
      await apiService.closeChatSocket(widget.chatId);
    } catch (e) {
      debugPrint(
          'ChatSmsScreen: legacy clearCache ignored for chat ${widget.chatId}: $e');
    }
  }

  // ✅ НОВЫЙ МЕТОД: Помечает сообщения как прочитанные при выходе из чата и обновляет список чатов
  Future<void> _markMessagesAsReadOnExit() async {
    try {
      // ✅ Используем сохраненную ссылку на MessagingCubit, так как context может быть недоступен в dispose
      if (_messagingCubit == null) {
        debugPrint(
            'ChatSmsScreen: MessagingCubit is null, skipping mark as read');
        _readMarker.dispose();
        return;
      }

      final state = _messagingCubit!.state;
      List<Message> messages = [];

      if (state is MessagesCollectionState) {
        messages = state.messages;
      }

      // ✅ Если есть сообщения, помечаем все как прочитанные на сервере
      final latestServerMessage = messages
          .where((message) => message.id > 0)
          .cast<Message?>()
          .firstWhere((message) => message != null, orElse: () => null);
      if (latestServerMessage != null) {
        final latestMessageId = latestServerMessage.id;
        debugPrint(
            'ChatSmsScreen: Marking messages as read on exit, chatId: ${widget.chatId}, latestMessageId: $latestMessageId');

        // Тот же шлагбаум, что и у живой ленты: повторный id на сервер не уходит.
        final marked = await _readMarker.markNow(latestMessageId);
        if (!marked) {
          debugPrint(
              'ChatSmsScreen: readMessages on exit was not confirmed for $latestMessageId');
          return;
        }
        debugPrint(
            'ChatSmsScreen: Messages marked as read on server successfully');
        ChatUnreadCounterService.instance.refreshCounts(silent: true);
        if (_chatsBloc != null && !_chatsBloc!.isClosed) {
          _chatsBloc!.add(ClearChats());
          _chatsBloc!.add(FetchChats(endPoint: widget.endPointInTab));
        }
      } else {
        debugPrint('ChatSmsScreen: No server messages to mark as read on exit');
        _readMarker.dispose();
        ChatUnreadCounterService.instance.refreshCounts(silent: true);
      }

      // ✅ ИСПРАВЛЕНО: НЕ обновляем список чатов сразу после выхода
      // Список чатов будет обновляться через сокет естественным образом
      // ActiveChatTracker уже убран в dispose, поэтому обновления через сокет будут правильно обрабатываться
      debugPrint(
          '=================-=== ChatSmsScreen: Messages marked as read, chats list will update via socket naturally');
    } catch (e) {
      debugPrint(
          '=================-=== ChatSmsScreen: Error marking messages as read on exit: $e');
      // Не критично, продолжаем работу
    }
  }
}

class MessageItemWidget extends StatelessWidget {
  final Message message;
  final List<Message> mediaGroupMessages;
  final int chatId;
  final ChatItem chatItem;
  final String? chatUniqueId;
  final String endPointInTab;
  final ApiServiceDownload apiServiceDownload;
  final String baseUrl;
  final bool isInstagramCommentChannel;
  final void Function(String?)? onInstagramReplyTap;
  final bool isPostExpanded;
  final VoidCallback? onTogglePost;
  final void Function(int)? onReplyTap;
  final int? highlightedMessageId;
  final void Function(bool)? onMenuStateChanged;
  final bool isMenuOpen;
  final FocusNode focusNode;
  final bool isRead;
  final bool isFirstMessage;
  final String? referralBody;
  final bool? isGroupChat;
  final String? chatChannelName;
  final String? companionName;
  final bool canSendMessageInChat;
  final void Function(Message message, String emoji)? onReactionToggle;
  // Оценка ответа ИИ: value = 'good' | 'bad'. null => оценка недоступна.
  final void Function(Message message, String rating)? onRateMessage;
  final VoidCallback? onTargetReferralTap;
  final VoidCallback? onDeliveryErrorTap;

  const MessageItemWidget({
    super.key,
    required this.message,
    this.mediaGroupMessages = const [],
    required this.endPointInTab,
    required this.chatId,
    required this.chatItem,
    this.chatUniqueId,
    required this.apiServiceDownload,
    required this.baseUrl,
    this.isInstagramCommentChannel = false,
    this.onInstagramReplyTap,
    this.isPostExpanded = false,
    this.onTogglePost,
    this.onReplyTap,
    this.highlightedMessageId,
    this.onMenuStateChanged,
    this.isMenuOpen = false,
    required this.focusNode,
    required this.isRead,
    required this.isFirstMessage,
    this.referralBody,
    this.isGroupChat,
    this.chatChannelName,
    this.companionName,
    required this.canSendMessageInChat,
    this.onReactionToggle,
    this.onRateMessage,
    this.onTargetReferralTap,
    this.onDeliveryErrorTap,
  });

  String get _normalizedChannelName {
    return (chatChannelName ?? '')
        .toLowerCase()
        .replaceAll('channel-', '')
        .trim();
  }

  bool get _isLead24hRestricted {
    return endPointInTab == 'lead' && !canSendMessageInChat;
  }

  bool get _isInstagramDirectSource {
    return _normalizedChannelName == 'instagram';
  }

  bool get _shouldShowMessageReactions {
    return !isInstagramCommentChannel;
  }

  bool get _isTelegramSourceForEdit {
    return _normalizedChannelName == 'telegram_bot' ||
        _normalizedChannelName == 'telegram_account';
  }

  bool get _canReplyToMessage {
    if (_isLead24hRestricted) return false;
    if (_isInstagramDirectSource) return false;
    return true;
  }

  bool get _canEditOwnTextMessages {
    if (_isLead24hRestricted) return false;
    if (endPointInTab == 'corporate' || endPointInTab == 'task') {
      return true;
    }
    return _isTelegramSourceForEdit;
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(message.id.toString()),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        if (isInstagramCommentChannel) {
          focusNode.requestFocus();
          onInstagramReplyTap?.call(null);
          return false;
        }
        if (_canReplyToMessage) {
          focusNode.requestFocus();
          context.read<MessagingCubit>().setReplyMessage(message);
          return false;
        }
        return false;
      },
      child: PremiumHapticWrapper(
        onDoubleTap: _shouldShowMessageReactions &&
                onReactionToggle != null &&
                message.id > 0
            ? () => onReactionToggle!(message, '👍')
            : null,
        onLongPress: () {
          if (message.type != 'location') {
            _showMessageContextMenu(context, message, focusNode);
          }
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(2),
          child: _buildMessageContent(context),
        ),
      ),
    );
  }

  Widget _buildMessageContent(BuildContext context) {
    String? replyMessageText;
    String? replyPreviewAuthorName;
    bool isTargetReferralReplyPreview = false;
    // Комментарий к посту показываем цитатой внутри того же пузыря, как ответ в Telegram.
    bool isPostReplyPreview = false;
    if (isFirstMessage && referralBody != null && referralBody!.isNotEmpty) {
      replyMessageText = referralBody;
      isTargetReferralReplyPreview = true;
      final fallbackCompanionName =
          (companionName != null && companionName!.trim().isNotEmpty)
              ? companionName!.trim()
              : message.senderName;
      replyPreviewAuthorName = fallbackCompanionName;
    } else if (message.type == 'text' && message.post != null) {
      final localizations = AppLocalizations.of(context)!;
      final caption = message.post!.caption.trim();
      final isYoutubeChannel = _normalizedChannelName.contains('youtube') ||
          _normalizedChannelName.contains('ютуб');
      replyMessageText = caption.isNotEmpty
          ? caption
          : localizations.translate(
              isYoutubeChannel ? 'youtube_post' : 'instagram_post',
            );
      replyPreviewAuthorName = localizations.translate('reply_to_post');
      isPostReplyPreview = true;
    } else if (message.forwardedMessage != null) {
      replyMessageText = message.forwardedMessage!.type == 'voice'
          ? AppLocalizations.of(context)!.translate('voice_message')
          : message.forwardedMessage!.text;
      final forwardedAuthor = message.forwardedMessage!.senderName?.trim();
      if (forwardedAuthor != null && forwardedAuthor.isNotEmpty) {
        replyPreviewAuthorName = forwardedAuthor;
      }
    }

    final bool isLeadChat = endPointInTab == 'lead';

    Widget content;
    switch (message.type) {
      case 'text':
        content = MessageBubble(
          message: message.text,
          time: time(message.createMessateTime),
          isSender: message.isMyMessage,
          senderName: message.senderName.toString(),
          replyMessage: replyMessageText,
          replyAuthorName: replyPreviewAuthorName,
          isTargetReferralReplyPreview: isTargetReferralReplyPreview,
          onTargetReferralTap:
              isTargetReferralReplyPreview ? onTargetReferralTap : null,
          replyMessageId: message.forwardedMessage?.id,
          onReplyTap: (id) => onReplyTap?.call(id),
          replyPreviewMaxLines: isPostReplyPreview
              ? (isPostExpanded ? 30 : 4)
              : 2,
          onReplyPreviewTap: isPostReplyPreview ? onTogglePost : null,
          isHighlighted: highlightedMessageId == message.id,
          isChanged: message.isChanged,
          isRead: message.isRead,
          isNote: message.isNote,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
          deliveryStatus: message.deliveryStatus,
          onDeliveryErrorTap: onDeliveryErrorTap,
          // Значок ИИ рядом с именем, если ответ сгенерирован ИИ.
          isCreatedByAi: message.isCreatedByAi,
        );
        break;
      case 'image':
        if (mediaGroupMessages.isNotEmpty) {
          content = MediaGroupMessageBubble(
            messages: mediaGroupMessages,
            time: time(message.createMessateTime),
            isSender: message.isMyMessage,
            senderName: message.senderName,
            isHighlighted: highlightedMessageId == message.id,
            isRead: message.isRead,
            isLeadChat: isLeadChat,
            isGroupChat: isGroupChat,
            isMenuOpen: isMenuOpen,
            reactions:
                _shouldShowMessageReactions ? message.reactions : const [],
            onReactionTap: _shouldShowMessageReactions
                ? (emoji) => onReactionToggle?.call(message, emoji)
                : null,
          );
          break;
        }
        content = ImageMessageBubble(
          time: time(message.createMessateTime),
          isSender: message.isMyMessage,
          filePath: message.filePath ?? 'Unknown',
          fileName: message.text,
          message: message,
          senderName: message.senderName,
          replyMessage: replyMessageText,
          isHighlighted: highlightedMessageId == message.id,
          isRead: message.isRead,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          isMenuOpen: isMenuOpen,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
        );
        break;
      case 'media_group':
        content = MediaGroupMessageBubble(
          messages:
              mediaGroupMessages.isNotEmpty ? mediaGroupMessages : [message],
          time: time(message.createMessateTime),
          isSender: message.isMyMessage,
          senderName: message.senderName,
          isHighlighted: highlightedMessageId == message.id,
          isRead: message.isRead,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          isMenuOpen: isMenuOpen,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
        );
        break;
      case 'video':
        content = MediaGroupMessageBubble(
          messages:
              mediaGroupMessages.isNotEmpty ? mediaGroupMessages : [message],
          time: time(message.createMessateTime),
          isSender: message.isMyMessage,
          senderName: message.senderName,
          isHighlighted: highlightedMessageId == message.id,
          isRead: message.isRead,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          isMenuOpen: isMenuOpen,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
        );
        break;
      case 'file':
      case 'document':
        if (Message.looksLikeVoice(message.filePath) ||
            Message.looksLikeVoice(message.text)) {
          content = VoiceMessageWidget(
            key: ValueKey('voice-${message.id}-${message.filePath}'),
            message: message,
            baseUrl: baseUrl,
            chatId: chatId,
            chatItem: chatItem,
            endPointInTab: endPointInTab,
            canSendMessage: canSendMessageInChat,
            chatUniqueId: chatUniqueId,
            channelName: chatChannelName,
            isLeadChat: isLeadChat,
            isGroupChat: isGroupChat,
            reactions:
                _shouldShowMessageReactions ? message.reactions : const [],
            onReactionTap: _shouldShowMessageReactions
                ? (emoji) => onReactionToggle?.call(message, emoji)
                : null,
          );
          break;
        }
        content = FileMessageBubble(
          time: time(message.createMessateTime),
          isSender: message.isMyMessage,
          filePath: message.filePath ?? 'Unknown',
          fileName: message.text,
          isHighlighted: highlightedMessageId == message.id,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          onTap: (path) async {
            if (message.filePath == null || message.filePath!.isEmpty) {
              return;
            }
            final looksLikeVideo = Message.resolveIncomingType(
                  'file',
                  message.text,
                  filePath: message.filePath,
                ) ==
                'video';
            if (looksLikeVideo) {
              final source = resolveFileUrl(message.filePath, baseUrl);
              final playable = source.isNotEmpty ? source : message.filePath!;
              await openFullVideoScreenViewer(
                context,
                videoPath: playable,
                fileName: message.text,
                time: time(message.createMessateTime),
                senderName: message.isMyMessage ? '' : message.senderName,
              );
              return;
            }
            try {
              await apiServiceDownload.downloadAndOpenFile(message.filePath!);
            } catch (e) {
              debugPrint('Error downloading file: $e');
            }
          },
          senderName: message.senderName,
          isRead: message.isRead,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
        );
        break;
      case 'voice':
      case 'audio':
      case 'ptt':
      case 'voice_message':
        content = VoiceMessageWidget(
          key: ValueKey('voice-${message.id}-${message.filePath}'),
          message: message,
          baseUrl: baseUrl,
          chatId: chatId,
          chatItem: chatItem,
          endPointInTab: endPointInTab,
          canSendMessage: canSendMessageInChat,
          chatUniqueId: chatUniqueId,
          channelName: chatChannelName,
          isLeadChat: isLeadChat,
          isGroupChat: isGroupChat,
          reactions: _shouldShowMessageReactions ? message.reactions : const [],
          onReactionTap: _shouldShowMessageReactions
              ? (emoji) => onReactionToggle?.call(message, emoji)
              : null,
        );
        break;
      case 'location':
        if (message.latitude == null || message.longitude == null) {
          content = MessageBubble(
            message: message.text.isNotEmpty
                ? message.text
                : AppLocalizations.of(context)!.translate('geolocation'),
            time: time(message.createMessateTime),
            isSender: message.isMyMessage,
            senderName: message.senderName.toString(),
            isHighlighted: highlightedMessageId == message.id,
            isChanged: message.isChanged,
            isRead: message.isRead,
            isNote: message.isNote,
            isLeadChat: isLeadChat,
            isGroupChat: isGroupChat,
          );
        } else {
          content = LocationMessageBubble(
            latitude: message.latitude!,
            longitude: message.longitude!,
            time: time(message.createMessateTime),
            isSender: message.isMyMessage,
            senderName: message.senderName,
            isRead: message.isRead,
            isLeadChat: isLeadChat,
            isGroupChat: isGroupChat,
            isHighlighted: highlightedMessageId == message.id,
            onTap: () => _openLocationInMap(message),
            onLongPress: () =>
                _showMessageContextMenu(context, message, focusNode),
          );
        }
        break;
      default:
        content = const SizedBox();
    }

    // Текст уже содержит цитату поста внутри пузыря.
    // Для фото и файлов карточка поста остаётся над сообщением.
    Widget result;
    if (message.post == null || isPostReplyPreview) {
      result = content;
    } else {
      result = Column(
        crossAxisAlignment: message.isMyMessage
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          _buildPostPreview(context, message.post!),
          content,
        ],
      );
    }

    // Под сообщением ИИ показываем панель оценки (палец вверх/вниз).
    return _maybeAppendAiRating(context, result);
  }

  /// Добавляет панель оценки под сообщением, если оно создано ИИ.
  Widget _maybeAppendAiRating(BuildContext context, Widget content) {
    if (!message.isCreatedByAi || onRateMessage == null) {
      return content;
    }
    return Column(
      crossAxisAlignment: message.isMyMessage
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        content,
        AiMessageRatingBar(
          rating: message.rating,
          alignEnd: message.isMyMessage,
          onRate: (value) => onRateMessage!.call(message, value),
        ),
      ],
    );
  }

  Widget _buildPostPreview(BuildContext context, Post post) {
    final localizations = AppLocalizations.of(context)!;
    final appearance = ChatAppearanceScope.of(context);
    final caption = post.caption.trim();
    final isYoutubeChannel = _normalizedChannelName.contains('youtube') ||
        _normalizedChannelName.contains('ютуб');
    final text = caption.isNotEmpty
        ? caption
        : localizations.translate(
            isYoutubeChannel ? 'youtube_post' : 'instagram_post',
          );

    return GestureDetector(
      onTap: onTogglePost,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8, top: 2),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: message.isMyMessage
              ? appearance.senderBubbleColor(context).withValues(alpha: 0.88)
              : appearance.receiverBubbleColor(context).withValues(alpha: 0.9),
          borderRadius: appearance.bubbleRadius(message.isMyMessage),
          border: Border.all(
            color: appearance.borderColor(context, message.isMyMessage),
          ),
          boxShadow: [
            BoxShadow(
              color: context.appColors.shadow.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  isYoutubeChannel
                      ? 'assets/icons/leads/youtube.png'
                      : 'assets/icons/leads/instagram.png',
                  width: 14,
                  height: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  localizations.translate('reply_to_post'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: appearance.secondaryForeground(
                      context,
                      message.isMyMessage,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              maxLines: isPostExpanded ? null : 5,
              overflow:
                  isPostExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: appearance.scaledFont(13.5),
                color: message.isMyMessage
                    ? appearance.outgoingForeground(context)
                    : appearance.incomingForeground(context),
                fontWeight: appearance.messageFontWeight,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String time(String createMessateTime) {
    try {
      final dateTime = DateTime.parse(createMessateTime).toLocal();
      return DateFormat('HH:mm').format(dateTime);
    } catch (e) {
      return '';
    }
  }

  void _showMessageContextMenu(
      BuildContext context, Message message, FocusNode focusNode) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final RenderBox messageBox = context.findRenderObject() as RenderBox;
    final Offset position =
        messageBox.localToGlobal(Offset.zero, ancestor: overlay);

    onMenuStateChanged?.call(true);

    final List<ContextMenuItem> menuItems = [];

    // 1. Ответить / Instagram comment reply actions
    if (isInstagramCommentChannel) {
      menuItems.add(
        ContextMenuItem(
          icon: 'assets/icons/chats/menu_icons/reply.svg',
          text: AppLocalizations.of(context)!.translate('reply_as_comment'),
          onTap: () {
            onInstagramReplyTap?.call('comment');
          },
        ),
      );
      menuItems.add(
        ContextMenuItem(
          icon: 'assets/icons/chats/menu_icons/reply.svg',
          text: AppLocalizations.of(context)!.translate('reply_in_direct'),
          onTap: () {
            onInstagramReplyTap?.call('direct');
          },
        ),
      );
    } else if (_canReplyToMessage) {
      menuItems.add(
        ContextMenuItem(
          icon: 'assets/icons/chats/menu_icons/reply.svg',
          text: AppLocalizations.of(context)!.translate('reply'),
          onTap: () {
            context.read<MessagingCubit>().setReplyMessage(message);
            Future<void>.delayed(const Duration(milliseconds: 50), () {
              if (focusNode.canRequestFocus) {
                focusNode.requestFocus();
              }
            });
          },
        ),
      );
    }

    // 2. Копировать
    menuItems.add(
      ContextMenuItem(
        icon: 'assets/icons/chats/menu_icons/copy.svg',
        text: AppLocalizations.of(context)!.translate('copy'),
        onTap: () {
          _copyMessageToClipboardByType(context, message);
        },
      ),
    );

    if (_canSaveMessage(message)) {
      final isFile = message.type == 'file' || message.type == 'document';
      menuItems.add(
        ContextMenuItem(
          iconData: Icons.download_rounded,
          text: AppLocalizations.of(context)!.translate(
            isFile ? 'save' : 'save_to_gallery',
          ),
          onTap: () {
            _saveMessageToDevice(message);
          },
        ),
      );
    }

    // 3. Закрепить/Открепить
    menuItems.add(
      ContextMenuItem(
        icon: 'assets/icons/chats/menu_icons/pin.svg',
        text: message.isPinned
            ? AppLocalizations.of(context)!.translate('un_pin')
            : AppLocalizations.of(context)!.translate('pin'),
        onTap: () {
          context.read<MessagingCubit>().pinMessage(message);
        },
      ),
    );

    // 4. Редактировать (только свои тексты)
    if (message.isMyMessage &&
        message.type == 'text' &&
        _canEditOwnTextMessages) {
      menuItems.add(
        ContextMenuItem(
          icon: 'assets/icons/chats/menu_icons/edit.svg',
          text: AppLocalizations.of(context)!.translate('edit'),
          onTap: () {
            context.read<MessagingCubit>().startEditingMessage(message);
            Future<void>.delayed(const Duration(milliseconds: 50), () {
              if (focusNode.canRequestFocus) {
                focusNode.requestFocus();
              }
            });
          },
        ),
      );
    }

    // 5. Удалить (только свои)
    if (message.isMyMessage) {
      menuItems.add(
        ContextMenuItem(
          icon: 'assets/icons/chats/menu_icons/delete-red.svg',
          text: AppLocalizations.of(context)!.translate('delete'),
          isDestructive: true,
          onTap: () {
            _deleteMessage(context);
          },
        ),
      );
    }

    PremiumContextMenu.show(
      context: context,
      messagePosition: position,
      messageSize: messageBox.size,
      // В preview-слое блокируем интерактив, чтобы tap по фото не открывал viewer.
      messageWidget: IgnorePointer(
        child: _buildMessageContent(context),
      ),
      items: menuItems,
      channelKey: chatChannelName,
      onReactionSelected: _shouldShowMessageReactions &&
              message.id > 0 &&
              onReactionToggle != null
          ? (emoji) => onReactionToggle!.call(message, emoji)
          : null,
      showReactions: _shouldShowMessageReactions &&
          message.id > 0 &&
          onReactionToggle != null,
      onDismiss: () {
        onMenuStateChanged?.call(false);
      },
    );
  }

  bool _canSaveMessage(Message message) {
    return message.type == 'image' ||
        message.type == 'video' ||
        message.type == 'media_group' ||
        message.type == 'file' ||
        message.type == 'document';
  }

  String? _resolveSaveSource(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('/') || path.startsWith('file:')) {
      return path.replaceFirst('file://', '');
    }
    final url = resolveFileUrl(path, baseUrl);
    return url.isEmpty ? null : url;
  }

  ChatDownloadKind _kindForMessage(Message message) {
    if (message.type == 'video') return ChatDownloadKind.video;
    if (message.type == 'image') return ChatDownloadKind.image;
    return ChatDownloadKind.file;
  }

  void _saveMessageToDevice(Message message) {
    final targets = <({String url, String name, ChatDownloadKind kind})>[];

    if (message.type == 'media_group' && message.mediaItems.isNotEmpty) {
      for (final item in message.mediaItems) {
        final url = _resolveSaveSource(item.path);
        if (url == null) continue;
        targets.add((
          url: url,
          name: item.name,
          kind: item.isVideo ? ChatDownloadKind.video : ChatDownloadKind.image,
        ));
      }
    } else {
      final messages =
          mediaGroupMessages.isNotEmpty ? mediaGroupMessages : [message];
      for (final item in messages) {
        final url = _resolveSaveSource(item.filePath);
        if (url == null) continue;
        targets.add((
          url: url,
          name: item.text,
          kind: _kindForMessage(item),
        ));
      }
    }

    if (targets.isEmpty) {
      final fallback = _resolveSaveSource(message.filePath);
      if (fallback != null) {
        targets.add((
          url: fallback,
          name: message.text,
          kind: _kindForMessage(message),
        ));
      }
    }

    for (final target in targets) {
      ChatMediaDownloadManager.instance.start(
        sourceUrl: target.url,
        fileName: target.name,
        kind: target.kind,
        alias: message.filePath,
      );
    }
  }

  void _copyMessageToClipboard(BuildContext context, String messageText) {
    unawaited(copyTextAndNotify(context, messageText));
  }

  void _copyMessageToClipboardByType(BuildContext context, Message message) {
    _copyMessageToClipboard(context, _getCopyableMessageText(message));
  }

  String _getCopyableMessageText(Message message) {
    if (message.type == 'location') {
      if (message.latitude != null && message.longitude != null) {
        return _buildLocationUrl(message.latitude!, message.longitude!);
      }

      final extractedUrl = _extractFirstUrl(message.text);
      if (extractedUrl != null && extractedUrl.isNotEmpty) {
        return extractedUrl;
      }
    }

    return message.text;
  }

  String _buildLocationUrl(double latitude, double longitude) {
    return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
  }

  String? _extractFirstUrl(String rawText) {
    try {
      final document = parse(rawText);
      final href = document.querySelector('a[href]')?.attributes['href'];
      if (href != null && href.trim().isNotEmpty) {
        return href.trim();
      }
    } catch (_) {}

    final match = RegExp("https?://[^\\s'\"<]+", caseSensitive: false)
        .firstMatch(rawText);
    return match?.group(0);
  }

  Future<void> _openLocationInMap(Message message) async {
    final locationUrl = message.latitude != null && message.longitude != null
        ? _buildLocationUrl(message.latitude!, message.longitude!)
        : _extractFirstUrl(message.text);

    if (locationUrl == null || locationUrl.isEmpty) {
      return;
    }

    await launchUrl(
      Uri.parse(locationUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  void _deleteMessage(BuildContext context) {
    if (!message.isMyMessage) return;

    if (endPointInTab == 'corporate') {
      showDeleteDialog(context, () => _confirmDeleteMessage(context));
      return;
    }

    _confirmDeleteMessage(context);
  }

  void _confirmDeleteMessage(BuildContext context) {
    context.read<DeleteMessageBloc>().add(DeleteMessage(message.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.translate('sms_deletes_successfully'),
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: context.appColors.textInverse,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        backgroundColor: context.appColors.success,
        elevation: 3,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
