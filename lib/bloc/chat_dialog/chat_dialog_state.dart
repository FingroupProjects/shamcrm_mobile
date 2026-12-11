part of 'chat_dialog_cubit.dart';

class ChatDialogState extends Equatable {
  const ChatDialogState({
    this.isFeatureEnabled = false,
    this.status = ChatDialogStatus.unknown,
    this.isClosing = false,
    this.timeline = const [],
  });

  /// `chat_dialogs_enabled` из `/setting`.
  final bool isFeatureEnabled;

  /// `dialog_status` из `/chat/{id}`.
  final ChatDialogStatus status;

  /// Идёт POST `/v3/chat/{id}/close`.
  final bool isClosing;

  /// Разделители «Диалог #N создан / закрыт» из `/v3/chat/{id}/dialogs`.
  final List<ChatDialogTimelineEvent> timeline;

  /// Кнопка «Закрыть диалог» видна только для открытого диалога
  /// и только если функция включена в настройках компании.
  bool get canClose => isFeatureEnabled && status == ChatDialogStatus.open;

  ChatDialogState copyWith({
    bool? isFeatureEnabled,
    ChatDialogStatus? status,
    bool? isClosing,
    List<ChatDialogTimelineEvent>? timeline,
  }) {
    return ChatDialogState(
      isFeatureEnabled: isFeatureEnabled ?? this.isFeatureEnabled,
      status: status ?? this.status,
      isClosing: isClosing ?? this.isClosing,
      timeline: timeline ?? this.timeline,
    );
  }

  @override
  List<Object?> get props => [isFeatureEnabled, status, isClosing, timeline];
}
