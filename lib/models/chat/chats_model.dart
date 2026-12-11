import 'package:flutter/foundation.dart';
import 'package:crm_task_manager/core/theme/widgets/channel_source_style.dart';
import 'package:crm_task_manager/models/common/integration_model.dart';
import 'package:crm_task_manager/models/task/task_model.dart';
import 'package:crm_task_manager/models/chat/message_reaction_model.dart'; // Из ветки reaction
import 'package:crm_task_manager/screens/chats/chats_widgets/chats_items.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/global_value.dart';
import 'package:crm_task_manager/utils/safe_converters.dart';
import 'package:crm_task_manager/main.dart';

/// Имя канала по id. Список чатов приходит с channel.name,
/// а сокет часто шлёт только channel_id / integration_id.
class ChatChannelDirectory {
  static final Map<int, String> _byChannelId = {};
  static final Map<int, String> _byIntegrationId = {};
  static Future<void>? _loading;
  static var _ready = false;

  /// Грузим справочник один раз. Сокет ждёт его, чтобы иконка
  /// была уже в первой отрисовке, а не после серой заглушки.
  static void begin(Future<void> Function() loader) {
    _loading ??= loader().then((_) {
      _ready = true;
    }).catchError((Object error) {
      _ready = true;
      debugPrint('ChatChannelDirectory: $error');
    });
  }

  static Future<void> waitReady() async {
    final pending = _loading;
    if (pending == null || _ready) return;
    try {
      await pending.timeout(const Duration(milliseconds: 800));
    } catch (_) {
      // Справочник не успел. Дальше сработает запасной запрос чата.
    }
  }

  static void remember({
    int? channelId,
    int? integrationId,
    String? name,
  }) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == 'null') return;
    if (channelId != null && channelId > 0) {
      _byChannelId[channelId] = trimmed;
    }
    if (integrationId != null && integrationId > 0) {
      _byIntegrationId[integrationId] = trimmed;
    }
  }

  static String? lookup({int? channelId, int? integrationId}) {
    if (channelId != null && _byChannelId.containsKey(channelId)) {
      return _byChannelId[channelId];
    }
    if (integrationId != null &&
        _byIntegrationId.containsKey(integrationId)) {
      return _byIntegrationId[integrationId];
    }
    return null;
  }
}

class Integration {
  final int? id;
  final String? name;
  final String? username;
  final String? type;

  Integration({this.id, this.name, this.username, this.type});

  factory Integration.fromJson(Map<String, dynamic> json) {
    return Integration(
      id: SafeConverters.toIntOrNull(json['id']),
      name: SafeConverters.toStringOrNull(json['name']),
      username: SafeConverters.toStringOrNull(json['username']),
      type: SafeConverters.toStringOrNull(json['type']),
    );
  }
}

class ChatLabel {
  final int id;
  final String name;
  final String? color;
  final bool isAiGenerated;

  const ChatLabel({
    required this.id,
    required this.name,
    this.color,
    this.isAiGenerated = false,
  });

  factory ChatLabel.fromJson(Map<String, dynamic> json) {
    return ChatLabel(
      id: SafeConverters.toInt(json['id']),
      name: SafeConverters.toSafeString(json['name']),
      color: SafeConverters.toStringOrNull(json['color']),
      isAiGenerated: json['is_ai_generated'] == true ||
          json['is_ai_generated'] == 1 ||
          json['is_ai_generated'] == '1',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      if (color != null) 'color': color,
      'is_ai_generated': isAiGenerated,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatLabel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          color == other.color;

  @override
  int get hashCode => id.hashCode ^ name.hashCode ^ (color?.hashCode ?? 0);

  @override
  String toString() => name;
}

class Chats {
  final int id;
  final String? uniqueId;
  final String name;
  final String image;
  final String? taskFrom;
  final String? taskTo;
  final String? description;
  final String channel;
  final String lastMessage;
  final String? messageType;
  final String createDate;
  int unreadCount;
  final bool canSendMessage;
  final String? type;
  final List<ChatUser> chatUsers;
  final Group? group;
  final Task? task;
  final ChatUser? user;
  final String? customName;
  final String? customImage;
  final Channel? channelObj;
  final Integration? integration;
  final List<ChatLabel> labels;

  /// `dialog_status` из getMyChats: "open" | "closed" | null.
  final String? dialogStatus;

  Chats({
    required this.id,
    this.uniqueId,
    required this.name,
    required this.image,
    this.taskFrom,
    this.taskTo,
    this.description,
    required this.channel,
    required this.lastMessage,
    this.messageType,
    required this.createDate,
    required this.unreadCount,
    required this.canSendMessage,
    this.type,
    required this.chatUsers,
    this.group,
    this.task,
    this.user,
    this.customName,
    this.customImage,
    this.channelObj,
    this.integration,
    this.labels = const [],
    this.dialogStatus,
  });

  factory Chats.fromJson(Map<String, dynamic> json,
      {String? supportChatName, String? supportChatImage}) {
    List<ChatUser> users = [];
    if (json['chatUsers'] != null) {
      for (var userJson in json['chatUsers']) {
        users.add(ChatUser.fromJson(userJson));
      }
    }

    Group? group;
    if (json['group'] != null) group = Group.fromJson(json['group']);

    Task? task;
    if (json['task'] != null) {
      task = Task.fromJson(json['task'], json['task']['status_id'] ?? 0);
    }

    ChatUser? user;
    if (json['user'] != null)
      user = ChatUser.fromJson({'participant': json['user']});

    String? customName;
    String? customImage;
    if (json['type'] == 'support') {
      customName = json['type'];
      customImage = supportChatImage ?? 'assets/icons/Profile/image.png';
    }

    List<ChatLabel> labels = [];
    if (json['labels'] != null && json['labels'] is List) {
      for (var labelJson in json['labels']) {
        if (labelJson is Map) {
          labels.add(ChatLabel.fromJson(Map<String, dynamic>.from(labelJson)));
        }
      }
    }

    return Chats(
      id: SafeConverters.toInt(json['id']),
      uniqueId: SafeConverters.toStringOrNull(json['unique_id']),
      name: _resolveChatName(
        json: json,
        group: group,
        task: task,
        user: user,
        chatUsers: users,
      ),
      image: SafeConverters.toSafeString(json['image']),
      user: user,
      customName: customName,
      customImage: customImage,
      createDate: json['lastMessage'] != null
          ? SafeConverters.toSafeString(json['lastMessage']['created_at'])
          : '',
      unreadCount: SafeConverters.toInt(json['unread_count']),
      taskFrom: json['task'] != null
          ? SafeConverters.toSafeString(json['task']['from'])
          : '',
      taskTo: json['task'] != null
          ? SafeConverters.toSafeString(json['task']['to'])
          : '',
      description: json['task'] != null
          ? SafeConverters.toSafeString(json['task']['description'])
          : '',
      channel: _channelNameFromJson(json),
      lastMessage: json['lastMessage'] != null
          ? _getLastMessageText(SafeConverters.toMap(json['lastMessage']))
          : '',
      messageType: json['lastMessage'] != null
          ? SafeConverters.toSafeString(json['lastMessage']['type'])
          : '',
      canSendMessage: SafeConverters.toBool(json['can_send_message']),
      type: SafeConverters.toStringOrNull(json['type']),
      chatUsers: users,
      group: group,
      task: task,
      channelObj: () {
        final map = SafeConverters.toMapOrNull(json['channel']);
        if (map != null) return Channel.fromJson(map);
        final chId = SafeConverters.toIntOrNull(json['channel']) ??
            SafeConverters.toIntOrNull(json['channel_id']);
        final chName = json['channel'] is String ? json['channel'] as String : null;
        if (chId != null || chName != null) {
          return Channel(id: chId, name: chName);
        }
        return null;
      }(),
      integration: json['integration'] != null
          ? Integration.fromJson(SafeConverters.toMap(json['integration']))
          : null,
      labels: labels,
      dialogStatus: SafeConverters.toStringOrNull(json['dialog_status']),
    );
  }

  String? get displayName {
    if (type == 'support' && customName != null && customName!.isNotEmpty) {
      return customName;
    }
    final groupName = group?.name.trim() ?? '';
    if (groupName.isNotEmpty) return groupName;
    final taskName = task?.name.trim() ?? '';
    if (taskName.isNotEmpty) return taskName;
    final userName = user?.name.trim() ?? '';
    if (userName.isNotEmpty) return userName;
    if (name.trim().isNotEmpty) return name;
    return _nameFromChatUsers(chatUsers) ?? name;
  }

  /// Имя канала для иконки.
  /// Сначала channel.name / base_name / source_key / label. Если сокет прислал только id,
  /// берём имя из справочника интеграций: Telegram, Instagram, YouTube и остальные.
  static String _channelNameFromJson(Map<String, dynamic> json) {
    final channelMap = SafeConverters.toMapOrNull(json['channel']);
    final integrationMap = SafeConverters.toMapOrNull(json['integration']);
    final channelId = SafeConverters.toIntOrNull(channelMap?['id']) ??
        SafeConverters.toIntOrNull(json['channel_id']) ??
        SafeConverters.toIntOrNull(json['channel']);
    final integrationId = SafeConverters.toIntOrNull(integrationMap?['id']) ??
        SafeConverters.toIntOrNull(json['integration_id']);

    final nestedName = SafeConverters.toStringOrNull(channelMap?['name']) ??
        SafeConverters.toStringOrNull(channelMap?['base_name']) ??
        SafeConverters.toStringOrNull(channelMap?['source_key']) ??
        SafeConverters.toStringOrNull(channelMap?['label']);
    final plainName = json['channel'] is String ? json['channel'] as String : null;
    final topLevelName = SafeConverters.toStringOrNull(json['channel_name']) ??
        SafeConverters.toStringOrNull(json['source_key']);

    final directName = (nestedName != null && nestedName.trim().isNotEmpty)
        ? nestedName.trim()
        : (plainName != null && plainName.trim().isNotEmpty)
            ? plainName.trim()
            : topLevelName?.trim();

    if (directName != null && directName.isNotEmpty && directName != 'null') {
      ChatChannelDirectory.remember(
        channelId: channelId,
        integrationId: integrationId,
        name: directName,
      );
      return directName;
    }

    final cached = ChatChannelDirectory.lookup(
      channelId: channelId,
      integrationId: integrationId,
    );
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final fromPayload = _channelKeyFromPayload(json['data']);
    if (fromPayload != null) {
      ChatChannelDirectory.remember(
        channelId: channelId,
        integrationId: integrationId,
        name: fromPayload,
      );
      return fromPayload;
    }

    // type и name интеграции — короткие подписи канала.
    final fromIntegration = channelIconKey(integrationMap?['type']?.toString()) ??
        channelIconKey(integrationMap?['name']?.toString()) ??
        channelIconKey(integrationMap?['base_name']?.toString()) ??
        channelIconKey(integrationMap?['source_key']?.toString());
    if (fromIntegration != null) {
      ChatChannelDirectory.remember(
        channelId: channelId,
        integrationId: integrationId,
        name: fromIntegration,
      );
      return fromIntegration;
    }

    // Fallback: определяем канал из данных лида в lead или chatUsers
    String? channelFromLead(dynamic leadRaw) {
      final lead = SafeConverters.toMapOrNull(leadRaw);
      if (lead == null) return null;
      if (lead['wa_phone'] != null || lead['wa_name'] != null) return 'whatsapp';
      if (lead['tg_id'] != null || lead['tg_nick'] != null) return 'telegram';
      if (lead['insta_login'] != null) return 'instagram';
      return null;
    }

    final fromLead = channelFromLead(json['lead']);
    if (fromLead != null) {
      ChatChannelDirectory.remember(
        channelId: channelId,
        integrationId: integrationId,
        name: fromLead,
      );
      return fromLead;
    }

    if (json['chatUsers'] is List) {
      for (final u in json['chatUsers']) {
        if (u is Map && u['participant'] != null) {
          final fromP = channelFromLead(u['participant']);
          if (fromP != null) {
            ChatChannelDirectory.remember(
              channelId: channelId,
              integrationId: integrationId,
              name: fromP,
            );
            return fromP;
          }
        }
      }
    }

    return '';
  }

  /// Явные метки в data. Общие слова вроде mail и web не используем:
  /// они встречаются в любом JSON и дадут чужую иконку.
  static String? _channelKeyFromPayload(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().toLowerCase();
    if (text.contains('author_channel_id') || text.contains('video_id')) {
      return 'youtube';
    }
    if (text.contains('instagram') || text.contains('инстаграм')) {
      return 'instagram';
    }
    if (text.contains('telegram') || text.contains('телеграм')) {
      return 'telegram_account';
    }
    if (text.contains('whatsapp') || text.contains('green_api')) {
      return 'whatsapp';
    }
    if (text.contains('facebook') || text.contains('фейсбук')) {
      return 'facebook';
    }
    if (text.contains('messenger') || text.contains('мессенджер')) {
      return 'messenger';
    }
    return null;
  }

  static String _cleanName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'Без имени') {
      return '';
    }
    return trimmed;
  }

  static String? _nameFromChatUsers(List<ChatUser> chatUsers) {
    if (chatUsers.isEmpty) return null;
    final currentId = int.tryParse(userID.value) ?? 0;
    if (currentId != 0) {
      for (final chatUser in chatUsers) {
        if (chatUser.id == currentId) continue;
        final otherName = _cleanName(chatUser.name);
        if (otherName.isNotEmpty) return otherName;
      }
    }
    for (final chatUser in chatUsers) {
      final fallbackName = _cleanName(chatUser.name);
      if (fallbackName.isNotEmpty) return fallbackName;
    }
    return null;
  }

  static String _resolveChatName({
    required Map<String, dynamic> json,
    Group? group,
    Task? task,
    ChatUser? user,
    required List<ChatUser> chatUsers,
  }) {
    final groupName = _cleanName(group?.name);
    if (groupName.isNotEmpty) return groupName;

    final userName = _cleanName(user?.name);
    if (userName.isNotEmpty) return userName;

    final taskName = _cleanName(task?.name);
    if (taskName.isNotEmpty) return taskName;

    final leadJson = json['lead'];
    if (leadJson is Map) {
      final leadName = _cleanName(leadJson['name']?.toString());
      if (leadName.isNotEmpty) return leadName;
    }

    final rootName = _cleanName(json['name']?.toString());
    if (rootName.isNotEmpty) return rootName;

    return _nameFromChatUsers(chatUsers) ?? '';
  }

  static String _getLastMessageText(Map<String, dynamic> lastMessage) {
    final isMyMessage = lastMessage['is_my_message'] ?? false;
    final text = lastMessage['text']?.toString() ?? '';
    final hasGeoInText =
        Message.extractLocationCoordinatesFromText(text) != null;
    final context = navigatorKey.currentContext;
    final localizations = context != null ? AppLocalizations.of(context) : null;
    switch (lastMessage['type']) {
      case 'text':
        if (hasGeoInText) {
          return isMyMessage
              ? (localizations?.translate('you_sent_geolocation') ??
                  'Вы отправили геолокацию')
              : (localizations?.translate('received_geolocation') ??
                  'Вам пришла геолокация');
        }
        return lastMessage['text'] ??
            (localizations?.translate('text_message') ?? 'Текстовое сообщение');
      case 'voice':
        return isMyMessage
            ? (localizations?.translate('sent_voice_message') ??
                'Отправлено голосовое сообщение')
            : (localizations?.translate('received_voice_message') ??
                'Вам пришло голосовое сообщение');
      case 'file':
        return localizations?.translate('file_message') ??
            'Файл: неизвестное имя';
      case 'image':
        return localizations?.translate('image_message') ?? 'Изображение';
      case 'video':
        return localizations?.translate('video_message') ??
            'Вам пришло видео сообщение';
      case 'location':
        return isMyMessage
            ? (localizations?.translate('you_sent_geolocation') ??
                'Вы отправили геолокацию')
            : (localizations?.translate('received_geolocation') ??
                'Вам пришла геолокация');
      case 'sticker':
        return localizations?.translate('sticker_message') ??
            'Вам пришел стикер';
      default:
        return localizations?.translate('new_message') ?? 'Новое сообщение';
    }
  }

  Chats copyWith({
    int? id,
    String? uniqueId,
    String? name,
    String? image,
    String? taskFrom,
    String? taskTo,
    String? description,
    String? channel,
    String? lastMessage,
    String? messageType,
    String? createDate,
    int? unreadCount,
    bool? canSendMessage,
    String? type,
    List<ChatUser>? chatUsers,
    Group? group,
    Task? task,
    ChatUser? user,
    String? customName,
    String? customImage,
    Channel? channelObj,
    Integration? integration,
    List<ChatLabel>? labels,
    String? dialogStatus,
  }) {
    return Chats(
      id: id ?? this.id,
      uniqueId: uniqueId ?? this.uniqueId,
      name: name ?? this.name,
      image: image ?? this.image,
      taskFrom: taskFrom ?? this.taskFrom,
      taskTo: taskTo ?? this.taskTo,
      description: description ?? this.description,
      channel: channel ?? this.channel,
      lastMessage: lastMessage ?? this.lastMessage,
      messageType: messageType ?? this.messageType,
      createDate: createDate ?? this.createDate,
      unreadCount: unreadCount ?? this.unreadCount,
      canSendMessage: canSendMessage ?? this.canSendMessage,
      type: type ?? this.type,
      chatUsers: chatUsers ?? this.chatUsers,
      group: group ?? this.group,
      task: task ?? this.task,
      user: user ?? this.user,
      customName: customName ?? this.customName,
      customImage: customImage ?? this.customImage,
      channelObj: channelObj ?? this.channelObj,
      integration: integration ?? this.integration,
      labels: labels ?? this.labels,
      dialogStatus: dialogStatus ?? this.dialogStatus,
    );
  }

  ChatItem toChatItem() {
    String avatar;
    if (type == 'support' && customImage != null) {
      avatar = customImage!;
    } else if (group != null) {
      avatar = "assets/images/GroupChat.png";
    } else if (chatUsers.isNotEmpty) {
      int currentUserId = user?.id ?? 0;
      if (chatUsers.length > 1) {
        avatar = (chatUsers[1].id == currentUserId)
            ? chatUsers[1].image
            : chatUsers[0].image;
      } else {
        avatar = chatUsers[0].image;
      }
    } else {
      avatar = "assets/images/AvatarChat.png";
    }

    if (avatar.isEmpty) {
      avatar = "assets/images/AvatarChat.png";
    }

    String effectiveChannel = channel;
    if (effectiveChannel.trim().isEmpty) {
      effectiveChannel = channelObj?.name ??
          channelObj?.baseName ??
          channelObj?.sourceKey ??
          channelObj?.label ??
          integration?.type ??
          integration?.name ??
          '';
    }

    return ChatItem(
      displayName!,
      lastMessage,
      createDate,
      avatar,
      _mapChannelToIcon(effectiveChannel),
      unreadCount,
      chatId: id,
      labels: labels,
      dialogStatus: dialogStatus,
    );
  }
  
  String _mapChannelToIcon(String channel) {
    final normalized = channel
        .replaceAll('channel-', '')
        .trim()
        .toLowerCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');
    const channelIconMap = {
      'mini_app': 'assets/icons/leads/telegram.png',
      'telegram': 'assets/icons/leads/telegram.png',
      'telegram_bot': 'assets/icons/leads/telegram.png',
      'custom_telegram_bot': 'assets/icons/leads/telegram.png',
      'telegram_account': 'assets/icons/leads/telegram.png',
      'green_api_tg': 'assets/icons/leads/telegram.png',
      'whatsapp': 'assets/icons/leads/whatsapp.png',
      'whatsapp_web': 'assets/icons/leads/whatsapp.png',
      'green_api': 'assets/icons/leads/whatsapp.png',
      'instagram': 'assets/icons/leads/instagram.png',
      'instagram_comment': 'assets/icons/leads/instagram.png',
      'reply_story': 'assets/icons/leads/instagram.png',
      'youtube': 'assets/icons/leads/youtube.png',
      'youtube_comment': 'assets/icons/leads/youtube.png',
      'facebook': 'assets/icons/leads/messenger.png',
      'messenger': 'assets/icons/leads/messenger.png',
      'phone': 'assets/icons/leads/telefon.png',
      'call_center': 'assets/icons/leads/telephone-call.png',
      'email': 'assets/icons/leads/email.png',
      'site': '', // Используется Flutter иконка Icons.language
    };
    final exact = channelIconMap[normalized];
    if (exact != null) return exact;
    // «Telegram», «Instagram», «YouTube» и русские имена.
    final key = channelIconKey(normalized);
    if (key != null && channelIconMap.containsKey(key)) {
      return channelIconMap[key]!;
    }
    return 'assets/icons/leads/default.png';
  }
}

class ChatUser {
  final int id;
  final String name;
  final String login;
  final String email;
  final String phone;
  final String image;
  final String? lastSeen;

  ChatUser(
      {required this.id,
      required this.name,
      required this.login,
      required this.email,
      required this.phone,
      required this.image,
      this.lastSeen});

  factory ChatUser.fromJson(Map<String, dynamic> json) {
    return ChatUser(
      id: json['participant'] != null ? json['participant']['id'] ?? 0 : 0,
      name:
          json['participant'] != null ? json['participant']['name'] ?? '' : '',
      login:
          json['participant'] != null ? json['participant']['login'] ?? '' : '',
      email:
          json['participant'] != null ? json['participant']['email'] ?? '' : '',
      phone:
          json['participant'] != null ? json['participant']['phone'] ?? '' : '',
      image:
          json['participant'] != null ? json['participant']['image'] ?? '' : '',
      lastSeen:
          json['participant'] != null ? json['participant']['last_seen'] : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'participant': {
        'id': id,
        'name': name,
        'login': login,
        'email': email,
        'phone': phone,
        'image': image,
        'last_seen': lastSeen,
      },
    };
  }
}

class Group {
  final int id;
  final String name;
  final String? imgUrl;
  final int authorId;
  final String createdAt;
  final String updatedAt;
  final int organizationId;

  Group(
      {required this.id,
      required this.name,
      this.imgUrl,
      required this.authorId,
      required this.createdAt,
      required this.updatedAt,
      required this.organizationId});

  factory Group.fromJson(Map<String, dynamic> json) {
    return Group(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      imgUrl: json['img_url'],
      authorId: json['author_id'] ?? 0,
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
      organizationId: json['organization_id'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'img_url': imgUrl,
      'author_id': authorId,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'organization_id': organizationId,
    };
  }
}

enum MessageDeliveryStatus { pending, sent, failed }

/// Длительность голосового из поля voice_duration.
/// Если сервер прислал null, длины нет. Нельзя подставлять 20 секунд.
Duration parseVoiceDuration(dynamic value) {
  if (value == null) return Duration.zero;
  final seconds = double.tryParse(value.toString());
  if (seconds == null || seconds <= 0) return Duration.zero;
  return Duration(seconds: seconds.round());
}

class Message {
  static final RegExp _googleMapsQueryRegExp = RegExp(
    r"""https?:\/\/(?:www\.)?google\.com\/maps(?:\/search\/)?(?:\?[^'"\s>]*?(?:q|query)=)([-+]?\d+(?:\.\d+)?),([-+]?\d+(?:\.\d+)?)""",
    caseSensitive: false,
  );

  final int id;
  final String text;
  final String type;
  final String? filePath;
  final double? latitude;
  final double? longitude;
  final bool isMyMessage;
  final String createMessateTime;
  bool isPlaying;
  String senderName;
  bool isPause;
  Duration duration;
  Duration position;
  final ForwardedMessage? forwardedMessage;
  final Post? post;
  bool isPinned;
  bool isChanged;
  bool isRead;
  final bool isNote; // Новое поле
  final ReadStatus? readStatus;
  final String? referralBody;
  final List<MessageReaction> reactions; // Сохранено из ветки reaction
  final String? mediaGroupId;
  final bool isUploading;
  final List<MessageMediaItem> mediaItems;
  final MessageDeliveryStatus deliveryStatus;
  final String? localReplyMessageId;
  final String? localResponseType;
  // Сообщение сгенерировано ИИ (если поле пришло не null).
  final bool isCreatedByAi;
  // Оценка ответа ИИ пользователем: 'good' | 'bad' | null (не оценено).
  final String? rating;

  Message({
    required this.id,
    required this.text,
    required this.type,
    this.filePath,
    this.latitude,
    this.longitude,
    required this.isMyMessage,
    required this.createMessateTime,
    required this.senderName,
    this.isPlaying = false,
    this.isPause = false,
    this.duration = const Duration(),
    this.position = const Duration(),
    this.forwardedMessage,
    this.post,
    this.isPinned = false,
    this.isChanged = false,
    this.isNote = false,
    this.isRead = false,
    this.readStatus,
    this.referralBody,
    this.reactions = const [], // Сохранено из ветки reaction
    this.mediaGroupId,
    this.isUploading = false,
    this.mediaItems = const [],
    this.deliveryStatus = MessageDeliveryStatus.sent,
    this.localReplyMessageId,
    this.localResponseType,
    this.isCreatedByAi = false,
    this.rating,
  });

  Message copyWith({
    int? id,
    String? text,
    String? type,
    String? filePath,
    double? latitude,
    double? longitude,
    bool? isMyMessage,
    String? createMessateTime,
    bool? isPlaying,
    String? senderName,
    bool? isPause,
    Duration? duration,
    Duration? position,
    ForwardedMessage? forwardedMessage,
    Post? post,
    bool? isPinned,
    bool? isChanged,
    bool? isRead,
    bool? isNote, // Новое поле

    ReadStatus? readStatus,
    List<MessageReaction>? reactions, // Сохранено из ветки reaction
    String? mediaGroupId,
    bool? isUploading,
    List<MessageMediaItem>? mediaItems,
    MessageDeliveryStatus? deliveryStatus,
    String? localReplyMessageId,
    String? localResponseType,
    bool? isCreatedByAi,
    String? rating,
  }) {
    return Message(
      id: id ?? this.id,
      text: text ?? this.text,
      type: type ?? this.type,
      filePath: filePath ?? this.filePath,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isMyMessage: isMyMessage ?? this.isMyMessage,
      createMessateTime: createMessateTime ?? this.createMessateTime,
      isPlaying: isPlaying ?? this.isPlaying,
      senderName: senderName ?? this.senderName,
      isPause: isPause ?? this.isPause,
      duration: duration ?? this.duration,
      position: position ?? this.position,
      forwardedMessage: forwardedMessage ?? this.forwardedMessage,
      post: post ?? this.post,
      isPinned: isPinned ?? this.isPinned,
      isChanged: isChanged ?? this.isChanged,
      isRead: isRead ?? this.isRead,
      readStatus: readStatus ?? this.readStatus,
      isNote: isNote ?? this.isNote,
      reactions: reactions ?? this.reactions,
      mediaGroupId: mediaGroupId ?? this.mediaGroupId,
      isUploading: isUploading ?? this.isUploading,
      mediaItems: mediaItems ?? this.mediaItems,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      localReplyMessageId: localReplyMessageId ?? this.localReplyMessageId,
      localResponseType: localResponseType ?? this.localResponseType,
      isCreatedByAi: isCreatedByAi ?? this.isCreatedByAi,
      rating: rating ?? this.rating,
    );
  }

  static Map<String, double>? extractLocationCoordinatesFromText(String text) {
    if (text.isEmpty) return null;

    final match = _googleMapsQueryRegExp.firstMatch(text);
    if (match == null) return null;

    final latitude = _parseDouble(match.group(1));
    final longitude = _parseDouble(match.group(2));
    if (latitude == null || longitude == null) return null;

    return {
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  static String resolveIncomingType(
    String? rawType,
    String text, {
    double? latitude,
    double? longitude,
    String? filePath,
  }) {
    final normalizedType = (rawType ?? 'text').toLowerCase();
    if (normalizedType == 'location') return 'location';
    if (latitude != null && longitude != null) return 'location';
    if (extractLocationCoordinatesFromText(text) != null) return 'location';
    if (normalizedType == 'voice' ||
        normalizedType == 'audio' ||
        normalizedType == 'ptt' ||
        normalizedType == 'voice_message') {
      return 'voice';
    }
    if (looksLikeVoice(filePath) || looksLikeVoice(text)) {
      return 'voice';
    }
    if (normalizedType == 'file' || normalizedType == 'document') {
      final candidate = (filePath?.isNotEmpty == true) ? filePath! : text;
      if (_looksLikeImage(candidate)) return 'image';
      if (_looksLikeVideo(candidate)) return 'video';
    }
    return normalizedType;
  }

  static bool looksLikeVoice(String? value) {
    if (value == null || value.isEmpty) return false;
    final path = (Uri.tryParse(value)?.path.isNotEmpty == true
            ? Uri.parse(value).path
            : value)
        .toLowerCase();
    return path.endsWith('.ogg') ||
        path.endsWith('.opus') ||
        path.endsWith('.oga') ||
        path.endsWith('.m4a') ||
        path.endsWith('.aac') ||
        path.endsWith('.amr') ||
        path.endsWith('.mp3') ||
        path.endsWith('.wav') ||
        path.contains('/voice') ||
        path.contains('/audio');
  }

  static bool _looksLikeImage(String value) {
    final lower = value.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp') ||
        lower.endsWith('.heic') ||
        lower.endsWith('.heif');
  }

  static bool _looksLikeVideo(String value) {
    final lower = value.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.3gp') ||
        lower.endsWith('.mpeg') ||
        lower.endsWith('.mpg') ||
        lower.endsWith('.mts') ||
        lower.endsWith('.m2ts') ||
        lower.endsWith('.ts') ||
        lower.endsWith('.wmv') ||
        lower.endsWith('.flv') ||
        lower.endsWith('.hevc');
  }

  factory Message.fromJson(Map<String, dynamic> json, {String? chatType}) {
    String text = (json['type'] == 'file')
        ? (json['text'] ?? 'unknown_file')
        : (json['text'] ?? '');
    final location = json['location'];
    double? latitude = _parseDouble(json['lattitude'] ??
        json['latitude'] ??
        (location is Map
            ? location['lattitude'] ?? location['latitude']
            : null));
    double? longitude = _parseDouble(
        json['longitude'] ?? (location is Map ? location['longitude'] : null));
    final inferredLocation = extractLocationCoordinatesFromText(text);
    latitude ??= inferredLocation?['latitude'];
    longitude ??= inferredLocation?['longitude'];
    final filePath = json['file_path']?.toString();
    var resolvedType = resolveIncomingType(
      json['type']?.toString(),
      text,
      latitude: latitude,
      longitude: longitude,
      filePath: filePath,
    );
    // voice_duration есть только у голосовых. Нельзя из-за него
    // превращать обычный текст или фото в голосовое сообщение:
    // так кэш на мгновение показывал чужие типы пузырей.
    final explicitType = (json['type']?.toString() ?? '').toLowerCase();
    final canPromoteToVoice = explicitType.isEmpty ||
        explicitType == 'file' ||
        explicitType == 'document' ||
        explicitType == 'voice' ||
        explicitType == 'audio' ||
        explicitType == 'ptt' ||
        explicitType == 'voice_message';
    if (canPromoteToVoice &&
        resolvedType != 'location' &&
        parseVoiceDuration(json['voice_duration']) > Duration.zero) {
      resolvedType = 'voice';
    }

    ReadStatus? readStatus;
    try {
      if (json['read_status'] != null)
        readStatus = ReadStatus.fromJson(json['read_status']);
    } catch (e) {
      readStatus = null;
    }

    // ✅ ЛОГИКА ОПРЕДЕЛЕНИЯ СТОРОНЫ СООБЩЕНИЯ
    bool isMyMessage = false;
    final effectiveChatType = chatType ??
        json['chat_type']?.toString() ??
        json['chat']?['type']?.toString();
    final senderType = json['sender']?['type']?.toString().toLowerCase();
    final senderId = json['sender']?['id']?.toString();
    final myUserId = userID.value;

    // Для lead-чата определяем строго по sender.type
    if (effectiveChatType == 'lead' && senderType != null) {
      if (senderType == 'lead') {
        isMyMessage = false;
      } else if (senderType == 'user') {
        isMyMessage = true;
      } else {
        isMyMessage = json['is_my_message'] ?? false;
      }
    } else if (senderId != null && senderId.isNotEmpty && myUserId.isNotEmpty) {
      isMyMessage = (senderId == myUserId);
    } else {
      if (json['sender'] != null && json['sender']['type'] != null) {
        if (senderType == 'lead') {
          isMyMessage = false;
        } else if (senderType == 'user' && effectiveChatType == 'lead') {
          isMyMessage = true;
        } else {
          isMyMessage = json['is_my_message'] ?? false;
        }
      } else {
        isMyMessage = json['is_my_message'] ?? false;
      }
    }

    // ✅ ПЕРЕСЫЛКА ИЗ ВЕТКИ 1 (с очисткой HTML)
    ForwardedMessage? forwardedMessage;
    if (json['forwarded_message'] != null) {
      try {
        forwardedMessage = ForwardedMessage.fromJson(json['forwarded_message']);
      } catch (_) {
        try {
          final fJson = json['forwarded_message'];
          forwardedMessage = ForwardedMessage(
            id: fJson['id'] ?? 0,
            text: _stripHtmlTags(fJson['text'] ?? ''),
            type: fJson['type'] ?? 'text',
            senderName: fJson['sender']?['name'] ?? 'Без имени',
          );
        } catch (_) {}
      }
    }

    Post? post;
    if (json['post'] != null) {
      try {
        post = Post.fromJson(json['post']);
      } catch (_) {}
    }

    // ✅ РЕАКЦИИ: поддержка как List, так и Map (emoji -> {count, users})
    List<MessageReaction> reactionsList = [];
    final rawReactions = json['reactions'];
    if (rawReactions is List) {
      for (var reactionJson in rawReactions) {
        if (reactionJson is Map<String, dynamic>) {
          reactionsList.add(MessageReaction.fromJson(reactionJson));
        }
      }
    } else if (rawReactions is Map) {
      rawReactions.forEach((emojiKey, reactionData) {
        if (reactionData is! Map) return;

        final emoji = emojiKey.toString();
        final countRaw = reactionData['count'];
        final count = countRaw is int
            ? countRaw
            : int.tryParse(countRaw?.toString() ?? '') ?? 0;

        final usersRaw = reactionData['users'];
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

        reactionsList.add(
          MessageReaction(
            emoji: emoji,
            count: count,
            users: users,
            isMyReaction: reactionData['is_my_reaction'] == true,
          ),
        );
      });
    }

    return Message(
      id: json['id'],
      text: text,
      type: resolvedType,
      senderName: json['sender'] == null
          ? 'Без имени'
          : json['sender']['name'] ?? 'Без имени',
      referralBody: json['chat']?['referral_body'],
      createMessateTime: json['created_at'] ?? '',
      filePath: filePath,
      latitude: latitude,
      longitude: longitude,
      isPinned: json['is_pinned'] ?? false,
      isChanged: json['is_changed'] ?? false,
      isMyMessage: isMyMessage,
      forwardedMessage: forwardedMessage,
      post: post,
      isRead: json['is_read'] ?? false,
      readStatus: readStatus,
      isNote: json['is_note'] ?? false,
      reactions: reactionsList,
      mediaGroupId: json['media_group_id']?.toString(),
      isUploading: false,
      mediaItems: const [],
      deliveryStatus: MessageDeliveryStatus.values.firstWhere(
        (status) => status.name == json['local_delivery_status'],
        orElse: () => MessageDeliveryStatus.sent,
      ),
      localReplyMessageId: json['local_reply_message_id']?.toString(),
      localResponseType: json['local_response_type']?.toString(),
      // ИИ-сообщение: сервер шлёт is_created_by_ai (null => не ИИ).
      isCreatedByAi: json['is_created_by_ai'] != null &&
          json['is_created_by_ai'] != false,
      // Оценка ответа ИИ: 'good' | 'bad' | null.
      rating: json['rating']?.toString(),
      // null с сервера — это «длины ещё нет», а не 20 секунд.
      duration: parseVoiceDuration(json['voice_duration']),
    );
  }

  /// Снимок, из которого пузырь восстанавливается тем же, что пришёл с сервера.
  /// Старый кэш без cache_version рисовал другие типы и сразу сменялся.
  Map<String, dynamic> toCacheJson({String? chatType}) {
    return {
      'cache_version': cachePayloadVersion,
      'id': id,
      'text': text,
      'type': type,
      'file_path': filePath,
      'latitude': latitude,
      'longitude': longitude,
      'is_my_message': isMyMessage,
      'created_at': createMessateTime,
      'sender': {'name': senderName},
      'voice_duration': type == 'voice' && duration > Duration.zero
          ? duration.inSeconds
          : null,
      'is_pinned': isPinned,
      'is_changed': isChanged,
      'is_read': isRead,
      'is_note': isNote,
      'media_group_id': mediaGroupId,
      'is_created_by_ai': isCreatedByAi ? true : null,
      'rating': rating,
      'local_delivery_status': deliveryStatus.name,
      'local_reply_message_id': localReplyMessageId,
      'local_response_type': localResponseType,
      'chat_type': chatType,
      'reactions': reactions.map((reaction) => reaction.toJson()).toList(),
      'forwarded_message': forwardedMessage == null
          ? null
          : {
              'id': forwardedMessage!.id,
              'text': forwardedMessage!.text,
              'type': forwardedMessage!.type,
              'sender': {'name': forwardedMessage!.senderName},
            },
      'post': post == null
          ? null
          : {
              'id': post!.id,
              'caption': post!.caption,
              'media_url': post!.mediaUrl,
            },
    };
  }

  @override
  String toString() {
    return 'Message{id: $id, text: $text, type: $type, filePath: $filePath, latitude: $latitude, longitude: $longitude, isMyMessage: $isMyMessage, isPlaying: $isPlaying, isPause: $isPause, duration: $duration, position: $position, forwardedMessage: $forwardedMessage, isPinned: $isPinned, isChanged: $isChanged, isRead: $isRead, readStatus: $readStatus}';
  }
}

/// Версия снимка истории. Старые записи без неё на экран не выводим.
const int cachePayloadVersion = 2;

bool isDisplaySafeCachePayload(Map<String, dynamic> json) {
  return json['cache_version'] == cachePayloadVersion;
}

class MessageMediaItem {
  final String path;
  final String name;
  final bool isImage;
  final bool isVideo;
  final double uploadProgress;

  const MessageMediaItem({
    required this.path,
    required this.name,
    required this.isImage,
    required this.isVideo,
    this.uploadProgress = 0,
  });

  MessageMediaItem copyWith({
    String? path,
    String? name,
    bool? isImage,
    bool? isVideo,
    double? uploadProgress,
  }) {
    return MessageMediaItem(
      path: path ?? this.path,
      name: name ?? this.name,
      isImage: isImage ?? this.isImage,
      isVideo: isVideo ?? this.isVideo,
      uploadProgress: uploadProgress ?? this.uploadProgress,
    );
  }
}

double? _parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

class ForwardedMessage {
  final int id;
  final String text;
  final String type;
  final String? senderName;

  ForwardedMessage(
      {required this.id,
      required this.text,
      required this.type,
      this.senderName});

  factory ForwardedMessage.fromJson(Map<String, dynamic> json) {
    return ForwardedMessage(
      id: json['id'] ?? 0,
      text: json['text'] ?? '',
      type: json['type'] ?? 'text',
      senderName: json['sender']?['name'] ?? 'Без имени',
    );
  }
  @override
  String toString() {
    return 'ForwardedMessage{id: $id, text: $text, type: $type, senderName: $senderName}';
  }
}

class Post {
  final int id;
  final String caption;
  final String? mediaUrl;

  Post({
    required this.id,
    required this.caption,
    this.mediaUrl,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'] ?? 0,
      caption: json['caption']?.toString() ?? '',
      mediaUrl: json['media_url']?.toString(),
    );
  }

  @override
  String toString() {
    return 'Post{id: $id, caption: $caption, mediaUrl: $mediaUrl}';
  }
}

class ReadStatus {
  final List<User> read;
  final List<User> unread;
  ReadStatus({required this.read, required this.unread});

  factory ReadStatus.fromJson(Map<String, dynamic> json) {
    return ReadStatus(
      read: (json['read'] as List<dynamic>?)?.map((e) {
            DateTime? readAt =
                e['read_at'] != null ? DateTime.tryParse(e['read_at']) : null;
            return User.fromJson(e['user'], readAt);
          }).toList() ??
          [],
      unread: (json['unread'] as List<dynamic>?)
              ?.map((e) => User.fromJson(e['user'], null))
              .toList() ??
          [],
    );
  }
}

class User {
  final int id;
  final String name;
  final String lastname;
  final String? login;
  final String? email;
  final String? phone;
  final String? image;
  final DateTime? lastSeen;
  final String fullName;
  final DateTime? readAt;

  User(
      {required this.id,
      required this.name,
      required this.lastname,
      this.login,
      this.email,
      this.phone,
      this.image,
      this.lastSeen,
      required this.fullName,
      this.readAt});

  factory User.fromJson(Map json, [DateTime? readAt]) {
    return User(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      lastname: json['lastname'] ?? '',
      login: json['login'],
      email: json['email'],
      phone: json['phone'],
      image: json['image'],
      lastSeen: json['last_seen'] != null
          ? DateTime.parse(json['last_seen'])
          : DateTime.now(),
      fullName: json['full_name'] ?? 'Без имени',
      readAt:
          json['read_at'] != null ? DateTime.tryParse(json['read_at']) : readAt,
    );
  }
}

// ✅ ВСПОМОГАТЕЛЬНАЯ ФУНКЦИЯ ИЗ ВЕТКИ 1
String _stripHtmlTags(String html) {
  if (!html.contains('<') || !html.contains('>')) return html;
  try {
    return html.replaceAll(RegExp(r'<[^>]*>'), '').trim();
  } catch (e) {
    return html;
  }
}
