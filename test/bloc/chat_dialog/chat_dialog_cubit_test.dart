import 'dart:convert';
import 'dart:io';

import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/chat_dialog/chat_dialog_cubit.dart';
import 'package:crm_task_manager/models/chat/chat_dialog.dart';
import 'package:crm_task_manager/models/chat/chats_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Реальный ответ GET /v3/chat/65808/dialogs (чат Tursunboy).
ChatDialogsSnapshot _fixture() {
  final raw = File('test/fixtures/chat_dialogs_65808.json').readAsStringSync();
  final json = jsonDecode(raw) as Map<String, dynamic>;
  return ChatDialogsSnapshot.fromJson(json['result'] as Map<String, dynamic>);
}

String _label(ChatDialogTimelineEvent e) {
  final at = e.at.toUtc().add(const Duration(hours: 5)); // как на вебе, +05
  String two(int v) => v.toString().padLeft(2, '0');
  final date =
      '${two(at.day)}.${two(at.month)} ${two(at.hour)}:${two(at.minute)}';
  return e.isClosed
      ? 'Диалог #${e.number} закрыт: ${e.actorName}, $date'
      : 'Диалог #${e.number} создан';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Chats.fromJson reads dialog_status from getMyChats', () {
    final chat = Chats.fromJson({
      'id': 65808,
      'type': 'lead',
      'dialog_status': 'open',
      'chatUsers': [],
    });
    expect(chat.dialogStatus, 'open');
    expect(chat.toChatItem().dialogStatus, 'open');
  });

  group('ChatDialogStatus.parse', () {
    test('parses open / closed / unknown', () {
      expect(ChatDialogStatus.parse('open'), ChatDialogStatus.open);
      expect(ChatDialogStatus.parse('CLOSED'), ChatDialogStatus.closed);
      expect(ChatDialogStatus.parse(null), ChatDialogStatus.unknown);
      expect(ChatDialogStatus.parse('weird'), ChatDialogStatus.unknown);
    });
  });

  group('ChatDialogTimelineEvent (данные чата 65808)', () {
    final snapshot = _fixture();
    final timeline = ChatDialogTimelineEvent.build(snapshot.dialogs);

    test('numbers match the web screenshot', () {
      final labels = timeline.map(_label).toList();
      expect(labels, contains('Диалог #7 закрыт: Admin Директор, 08.12 16:05'));
      expect(labels, contains('Диалог #10 создан'));
      expect(
          labels, contains('Диалог #10 закрыт: Admin Директор, 08.12 16:51'));
      expect(labels, contains('Диалог #9 закрыт: Admin Директор, 11.12 09:04'));
      expect(labels, contains('Диалог #8 закрыт: Admin Директор, 11.12 15:16'));
      expect(labels, contains('Диалог #11 создан'));
      expect(
          labels, contains('Диалог #11 закрыт: Admin Директор, 11.12 15:24'));
      expect(labels, contains('Диалог #12 создан'));
      expect(
          labels, contains('Диалог #12 закрыт: Admin Директор, 11.12 15:24'));
      expect(labels, contains('Диалог #13 создан'));
      expect(
          labels, contains('Диалог #13 закрыт: Admin Директор, 11.12 15:44'));
      // backfill-диалоги (#8, #9) «создан» не показывают.
      expect(labels, isNot(contains('Диалог #8 создан')));
      expect(labels, isNot(contains('Диалог #9 создан')));
      expect(snapshot.status, ChatDialogStatus.open);
    });

    test('events are placed between messages like on the web', () {
      DateTime t(String iso) => DateTime.parse(iso);
      // xcggb 15:16:18, перед ним dsf 08.12 16:47:22 (UTC в ответе).
      final aboveXcggb = ChatDialogTimelineEvent.above(
        timeline,
        messageAt: t('2026-12-11T10:16:18.000000Z'),
        olderMessageAt: t('2026-12-08T11:47:22.000000Z'),
      ).map(_label).toList();
      expect(aboveXcggb, [
        'Диалог #10 закрыт: Admin Директор, 08.12 16:51',
        'Диалог #9 закрыт: Admin Директор, 11.12 09:04',
        'Диалог #8 закрыт: Admin Директор, 11.12 15:16',
        'Диалог #11 создан',
      ]);

      // ffff 15:24:45 открыл #12.
      final aboveFfff = ChatDialogTimelineEvent.above(
        timeline,
        messageAt: t('2026-12-11T10:24:45.000000Z'),
        olderMessageAt: t('2026-12-11T10:16:18.000000Z'),
      ).map(_label).toList();
      expect(aboveFfff, [
        'Диалог #11 закрыт: Admin Директор, 11.12 15:24',
        'Диалог #12 создан',
      ]);

      // Пока история не загружена целиком, старше первого сообщения не рисуем.
      expect(
        ChatDialogTimelineEvent.above(
          timeline,
          messageAt: t('2026-12-08T09:59:22.000000Z'),
        ),
        isEmpty,
      );
    });

    test('closed event after the newest message goes below it', () {
      final below = ChatDialogTimelineEvent.below(
        timeline,
        newestMessageAt: DateTime.parse('2026-12-11T10:43:59.000000Z'),
      ).map(_label).toList();
      expect(below.first, 'Диалог #13 закрыт: Admin Директор, 11.12 15:44');
    });
  });

  group('ChatDialogCubit', () {
    late int closeCalls;
    late ChatDialogStatus remoteStatus;

    ChatDialogCubit build({
      bool closeFails = false,
      bool enabled = true,
      int chatId = 42,
    }) =>
        ChatDialogCubit(
          apiService: ApiService(),
          chatId: chatId,
          fetchDialogs: (_) async =>
              ChatDialogsSnapshot(status: remoteStatus, dialogs: const []),
          fetchFeatureEnabled: () async => enabled,
          closeRequest: (_) async {
            closeCalls++;
            if (closeFails) throw Exception('boom');
            return ChatDialogStatus.closed;
          },
        );

    setUp(() {
      closeCalls = 0;
      remoteStatus = ChatDialogStatus.open;
    });

    test('hidden when feature is disabled in settings', () async {
      SharedPreferences.setMockInitialValues({});
      final cubit = build(enabled: false);
      await cubit.loadSettings();
      cubit.applyStatus(ChatDialogStatus.open);
      expect(cubit.state.canClose, isFalse);
      await cubit.close();
    });

    test('stale cached false is replaced by fresh /setting', () async {
      SharedPreferences.setMockInitialValues(
          {ChatDialogCubit.enabledPrefsKey: false});
      final cubit = build();
      await cubit.loadSettings();
      expect(cubit.state.canClose, isTrue); // статус пришёл из /dialogs
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ChatDialogCubit.enabledPrefsKey), isTrue);
      await cubit.close();
    });

    test('loads timeline from /dialogs', () async {
      SharedPreferences.setMockInitialValues({});
      final cubit = ChatDialogCubit(
        apiService: ApiService(),
        chatId: 65808,
        fetchFeatureEnabled: () async => true,
        fetchDialogs: (_) async => _fixture(),
      );
      await cubit.loadSettings();
      expect(cubit.state.status, ChatDialogStatus.open);
      expect(cubit.state.timeline, isNotEmpty);
      await cubit.close();
    });

    test('close hides the button, new message reopens it', () async {
      SharedPreferences.setMockInitialValues(
          {ChatDialogCubit.enabledPrefsKey: true});
      final cubit = build();
      await cubit.loadSettings();
      expect(cubit.state.canClose, isTrue);

      remoteStatus = ChatDialogStatus.closed;
      expect(await cubit.closeDialog(), isTrue);
      expect(closeCalls, 1);
      expect(cubit.state.status, ChatDialogStatus.closed);
      expect(cubit.state.canClose, isFalse);
      expect(cubit.state.isClosing, isFalse);

      // Повторное нажатие по закрытому диалогу запрос не шлёт.
      expect(await cubit.closeDialog(), isFalse);
      expect(closeCalls, 1);

      // Бэкенд открыл диалог после нового сообщения.
      remoteStatus = ChatDialogStatus.open;
      await cubit.refreshStatus();
      expect(cubit.state.canClose, isTrue);
      await cubit.close();
    });

    test('seed: chat list status, then status seen in this session',
        () async {
      SharedPreferences.setMockInitialValues({});
      final first = build(chatId: 777, enabled: false);
      first.seedStatus('open');
      expect(first.state.status, ChatDialogStatus.open);
      first.applyStatus(ChatDialogStatus.closed);
      await first.close();

      // Список чатов ещё помнит "open", но диалог уже закрыт.
      final second = build(chatId: 777, enabled: false);
      second.seedStatus('open');
      expect(second.state.status, ChatDialogStatus.closed);
      await second.close();
    });

    test('failed close keeps the dialog open', () async {
      SharedPreferences.setMockInitialValues(
          {ChatDialogCubit.enabledPrefsKey: true});
      final cubit = build(closeFails: true);
      await cubit.loadSettings();

      expect(await cubit.closeDialog(), isFalse);
      expect(cubit.state.status, ChatDialogStatus.open);
      expect(cubit.state.isClosing, isFalse);
      expect(cubit.state.canClose, isTrue);
      await cubit.close();
    });
  });
}
