import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/models/chat/chat_dialog.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'chat_dialog_state.dart';

/// «Закрыть диалог» в шапке чата и разделители «Диалог #N создан / закрыт».
///
/// Видимость: `chat_dialogs_enabled` из `/setting` и `dialog_status == open`.
/// История и статус — GET `/v3/chat/{id}/dialogs`. Переоткрытие диалога
/// после нового сообщения и автозакрытие делает бэкенд — здесь только
/// перечитываем.
class ChatDialogCubit extends Cubit<ChatDialogState> {
  ChatDialogCubit({
    required ApiService apiService,
    required this.chatId,
    Future<ChatDialogsSnapshot> Function(int chatId)? fetchDialogs,
    Future<ChatDialogStatus> Function(int chatId)? closeRequest,
    Future<bool> Function()? fetchFeatureEnabled,
  })  : _fetchDialogs = fetchDialogs ?? apiService.getChatDialogs,
        _closeRequest = closeRequest ?? apiService.closeChatDialog,
        _fetchFeatureEnabled = fetchFeatureEnabled ??
            (() => _fetchFeatureEnabledFromApi(apiService)),
        super(const ChatDialogState());

  /// Ключ в SharedPreferences; пишется вместе с остальными настройками
  /// `/setting` при старте приложения.
  static const String enabledPrefsKey = 'chat_dialogs_enabled';

  /// Последний известный статус по чату за сессию. Элемент списка чатов
  /// может отставать (закрыли диалог и вернулись в список).
  static final Map<int, ChatDialogStatus> _knownStatuses = {};

  final int chatId;
  final Future<ChatDialogsSnapshot> Function(int chatId) _fetchDialogs;
  final Future<ChatDialogStatus> Function(int chatId) _closeRequest;
  final Future<bool> Function() _fetchFeatureEnabled;
  bool _isRefreshing = false;
  bool _refreshQueued = false;

  /// Начальный статус: сначала то, что видели в этой сессии,
  /// затем `dialog_status` из списка чатов.
  void seedStatus(String? fromChatList) {
    final known = _knownStatuses[chatId];
    applyStatus(known ?? ChatDialogStatus.parse(fromChatList));
  }

  /// Флаг из кэша показываем сразу, затем всегда перечитываем `/setting`:
  /// значение, закэшированное при старте, могло устареть (включили в вебе).
  /// Если функция включена — грузим историю диалогов.
  Future<void> loadSettings() async {
    if (chatId <= 0) return;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final cached = prefs.getBool(enabledPrefsKey);
      if (cached != null && !isClosed) {
        emit(state.copyWith(isFeatureEnabled: cached));
        if (cached) unawaited(refreshStatus());
      }
    } catch (e) {
      debugPrint('ChatDialogCubit: prefs error: $e');
    }
    try {
      final wasEnabled = state.isFeatureEnabled;
      final enabled = await _fetchFeatureEnabled();
      debugPrint('ChatDialogCubit: chat_dialogs_enabled=$enabled');
      await prefs?.setBool(enabledPrefsKey, enabled);
      if (isClosed) return;
      emit(state.copyWith(isFeatureEnabled: enabled));
      if (enabled && !wasEnabled) await refreshStatus();
    } catch (e) {
      debugPrint('ChatDialogCubit: settings error: $e');
    }
  }

  /// Статус, полученный из списка чатов, `/chat/{id}` или `/dialogs`.
  void applyStatus(ChatDialogStatus status) {
    if (isClosed || status == ChatDialogStatus.unknown) return;
    _knownStatuses[chatId] = status;
    if (status == state.status) return;
    debugPrint('ChatDialogCubit: chat $chatId dialog_status=${status.name}');
    emit(state.copyWith(status: status));
  }

  /// Перечитывает `/dialogs`: статус и историю. Повторные вызовы во время
  /// запроса схлопываются в один дополнительный.
  Future<void> refreshStatus() async {
    if (chatId <= 0 || !state.isFeatureEnabled) return;
    if (_isRefreshing) {
      _refreshQueued = true;
      return;
    }
    _isRefreshing = true;
    try {
      do {
        _refreshQueued = false;
        final snapshot = await _fetchDialogs(chatId);
        if (isClosed) return;
        applyStatus(snapshot.status);
        final timeline = ChatDialogTimelineEvent.build(snapshot.dialogs);
        if (!listEquals(timeline, state.timeline)) {
          emit(state.copyWith(timeline: timeline));
        }
      } while (_refreshQueued && !isClosed);
    } catch (e) {
      debugPrint('ChatDialogCubit: refresh dialogs error: $e');
    } finally {
      _isRefreshing = false;
    }
  }

  /// Закрывает диалог. true — успех (показать «Успешно. Диалог закрыт»).
  Future<bool> closeDialog() async {
    if (chatId <= 0 || state.isClosing || !state.canClose) return false;
    emit(state.copyWith(isClosing: true));
    try {
      final status = await _closeRequest(chatId);
      final resolved =
          status == ChatDialogStatus.unknown ? ChatDialogStatus.closed : status;
      _knownStatuses[chatId] = resolved;
      if (isClosed) return true;
      emit(state.copyWith(isClosing: false, status: resolved));
      // Подтягиваем «Диалог #N закрыт: …» в ленту.
      unawaited(refreshStatus());
      return true;
    } catch (e) {
      debugPrint('ChatDialogCubit: close error: $e');
      if (!isClosed) emit(state.copyWith(isClosing: false));
      return false;
    }
  }

  static Future<bool> _fetchFeatureEnabledFromApi(ApiService api) async {
    final organizationId = await api.getSelectedOrganization();
    final response = await api.getSettings(organizationId);
    final result = response['result'];
    return result is Map && _toBool(result['chat_dialogs_enabled']);
  }

  static bool _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }
}
