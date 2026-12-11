import 'package:crm_task_manager/utils/safe_converters.dart';
import 'package:equatable/equatable.dart';

/// Статус диалога в чате: `dialog_status` из `/chat/{id}` и `/v3/chat/{id}/dialogs`.
enum ChatDialogStatus {
  open,
  closed,
  unknown;

  static ChatDialogStatus parse(dynamic raw) {
    switch (raw?.toString().trim().toLowerCase()) {
      case 'open':
      case 'opened':
        return ChatDialogStatus.open;
      case 'closed':
      case 'close':
        return ChatDialogStatus.closed;
      default:
        return ChatDialogStatus.unknown;
    }
  }
}

/// Состояние чата из GET `/chat/{id}` (без v2): флаги ИИ и статус диалога.
class ChatRemoteState {
  final bool isAiPaused;
  final bool isAiFollowupPaused;
  final ChatDialogStatus dialogStatus;

  const ChatRemoteState({
    required this.isAiPaused,
    required this.isAiFollowupPaused,
    required this.dialogStatus,
  });
}

/// Один диалог из GET `/v3/chat/{id}/dialogs`.
class ChatDialogEntry {
  final int id;
  final DateTime? openedAt;

  /// client | manager | backfill | ...
  final String? openTrigger;
  final String? openedByName;
  final int? openedMessageId;
  final DateTime? closedAt;

  /// manual | auto | disabled | ...
  final String? closeType;
  final String? closedByName;

  const ChatDialogEntry({
    required this.id,
    this.openedAt,
    this.openTrigger,
    this.openedByName,
    this.openedMessageId,
    this.closedAt,
    this.closeType,
    this.closedByName,
  });

  factory ChatDialogEntry.fromJson(Map<String, dynamic> json) {
    return ChatDialogEntry(
      id: SafeConverters.toInt(json['id']),
      openedAt: _parseDate(json['opened_at']),
      openTrigger: SafeConverters.toStringOrNull(json['open_trigger']),
      openedByName: _personName(json['opened_by']),
      openedMessageId: SafeConverters.toIntOrNull(json['opened_message_id']),
      closedAt: _parseDate(json['closed_at']),
      closeType: SafeConverters.toStringOrNull(json['close_type']),
      closedByName: _personName(json['closed_by']),
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    final value = raw?.toString();
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  static String? _personName(dynamic raw) {
    if (raw is! Map) return null;
    final name = raw['name']?.toString().trim();
    return (name == null || name.isEmpty) ? null : name;
  }
}

/// Ответ GET `/v3/chat/{id}/dialogs`.
class ChatDialogsSnapshot {
  final ChatDialogStatus status;
  final List<ChatDialogEntry> dialogs;

  const ChatDialogsSnapshot({required this.status, required this.dialogs});

  factory ChatDialogsSnapshot.fromJson(Map<String, dynamic> json) {
    final raw = json['dialogs'];
    final dialogs = <ChatDialogEntry>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          dialogs
              .add(ChatDialogEntry.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ChatDialogsSnapshot(
      status: ChatDialogStatus.parse(json['dialog_status']),
      dialogs: dialogs,
    );
  }
}

/// Разделитель в ленте: «Диалог #12 создан» или
/// «Диалог #11 закрыт: Admin Директор, 11.12 15:24».
class ChatDialogTimelineEvent extends Equatable {
  final DateTime at;
  final bool isClosed;
  final int number;
  final String? actorName;

  const ChatDialogTimelineEvent({
    required this.at,
    required this.isClosed,
    required this.number,
    this.actorName,
  });

  /// Лента событий как на вебе.
  /// Номер — порядковый по `opened_at` (при равном времени — порядок API).
  /// «Создан» не показываем для `open_trigger = backfill`: такие диалоги
  /// бэкенд досоздал задним числом.
  static List<ChatDialogTimelineEvent> build(List<ChatDialogEntry> dialogs) {
    final indexed = dialogs.asMap().entries.toList()
      ..sort((a, b) {
        final at = a.value.openedAt;
        final bt = b.value.openedAt;
        if (at != null && bt != null) {
          final byTime = at.compareTo(bt);
          if (byTime != 0) return byTime;
        }
        return a.key.compareTo(b.key);
      });

    final events = <ChatDialogTimelineEvent>[];
    for (var i = 0; i < indexed.length; i++) {
      final dialog = indexed[i].value;
      final number = i + 1;
      final openedAt = dialog.openedAt;
      if (openedAt != null && dialog.openTrigger != 'backfill') {
        events.add(ChatDialogTimelineEvent(
          at: openedAt,
          isClosed: false,
          number: number,
          actorName: dialog.openedByName,
        ));
      }
      final closedAt = dialog.closedAt;
      if (closedAt != null) {
        events.add(ChatDialogTimelineEvent(
          at: closedAt,
          isClosed: true,
          number: number,
          actorName: dialog.closedByName,
        ));
      }
    }
    events.sort(_compare);
    return events;
  }

  /// По времени; при равном времени закрытие идёт раньше создания.
  static int _compare(ChatDialogTimelineEvent a, ChatDialogTimelineEvent b) {
    final byTime = a.at.compareTo(b.at);
    if (byTime != 0) return byTime;
    if (a.isClosed != b.isClosed) return a.isClosed ? -1 : 1;
    return a.number.compareTo(b.number);
  }

  /// События, которые стоят в ленте над сообщением [messageAt].
  /// [olderMessageAt] — время предыдущего (более старого) сообщения;
  /// null — это самое старое загруженное. Тогда берём всё, что раньше,
  /// только если история загружена целиком ([includeOlder]).
  ///
  /// Создание диалога встаёт перед открывшим его сообщением (то же время),
  /// закрытие — после сообщений с тем же временем.
  static List<ChatDialogTimelineEvent> above(
    List<ChatDialogTimelineEvent> events, {
    required DateTime messageAt,
    DateTime? olderMessageAt,
    bool includeOlder = false,
  }) {
    if (olderMessageAt == null && !includeOlder) return const [];
    return events.where((event) {
      final t = event.at;
      if (event.isClosed) {
        final afterOlder =
            olderMessageAt == null || !t.isBefore(olderMessageAt);
        return afterOlder && t.isBefore(messageAt);
      }
      final afterOlder = olderMessageAt == null || t.isAfter(olderMessageAt);
      return afterOlder && !t.isAfter(messageAt);
    }).toList(growable: false);
  }

  /// События после самого нового сообщения.
  static List<ChatDialogTimelineEvent> below(
    List<ChatDialogTimelineEvent> events, {
    required DateTime newestMessageAt,
  }) {
    return events.where((event) {
      final t = event.at;
      return event.isClosed
          ? !t.isBefore(newestMessageAt)
          : t.isAfter(newestMessageAt);
    }).toList(growable: false);
  }

  @override
  List<Object?> get props => [at, isClosed, number, actorName];
}
