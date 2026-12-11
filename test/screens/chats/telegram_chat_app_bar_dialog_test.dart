import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/chat_dialog/chat_dialog_cubit.dart';
import 'package:crm_task_manager/core/theme/app_theme.dart';
import 'package:crm_task_manager/models/chat/chat_dialog.dart';
import 'package:crm_task_manager/screens/chats/chats_widgets/telegram_chat_app_bar.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ChatDialogCubit> cubitWith(ChatDialogStatus status) async {
    SharedPreferences.setMockInitialValues({});
    final cubit = ChatDialogCubit(
      apiService: ApiService(),
      chatId: 1,
      fetchFeatureEnabled: () async => true,
      fetchDialogs: (_) async =>
          ChatDialogsSnapshot(status: status, dialogs: const []),
      closeRequest: (_) async => ChatDialogStatus.closed,
    );
    await cubit.loadSettings();
    cubit.applyStatus(status);
    return cubit;
  }

  Future<void> pumpBar(
    WidgetTester tester,
    ChatDialogCubit cubit, {
    VoidCallback? onClose,
    VoidCallback? onProfile,
  }) async {
    // Узкий телефон: 360 pt.
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      // JSON локализации грузится из ассетов реальным I/O.
      await AppLocalizations(const Locale('ru')).load();
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        appBar: TelegramChatAppBar(
          name: 'Суннат Бакиджанов',
          avatar: '',
          onBack: () {},
          onSearchToggle: () {},
          onAppearanceTap: () {},
          dialogCubit: cubit,
          onCloseDialogTap: onClose,
          onProfileTap: onProfile,
        ),
      ),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
  }

  testWidgets('open dialog shows green «Закрыть диалог» without overflow',
      (tester) async {
    final cubit = await cubitWith(ChatDialogStatus.open);
    var taps = 0;
    await pumpBar(tester, cubit, onClose: () => taps++);

    expect(tester.takeException(), isNull);
    expect(find.text('Закрыть диалог'), findsOneWidget);
    await tester.tap(find.text('Закрыть диалог'));
    expect(taps, 1);
    await cubit.close();
  });

  testWidgets('close tap area is wider than the button, name opens profile',
      (tester) async {
    final cubit = await cubitWith(ChatDialogStatus.open);
    var closeTaps = 0;
    var profileTaps = 0;
    await pumpBar(
      tester,
      cubit,
      onClose: () => closeTaps++,
      onProfile: () => profileTaps++,
    );

    final pill = tester.getRect(find.text('Закрыть диалог'));
    // Выше кнопки (между именем и кнопкой), ниже кнопки — у края капсулы,
    // и правее текста кнопки.
    await tester.tapAt(Offset(pill.center.dx, pill.top - 6));
    await tester.tapAt(Offset(pill.center.dx, pill.bottom + 4));
    await tester.tapAt(Offset(pill.right + 4, pill.center.dy));
    expect(closeTaps, 3);
    expect(profileTaps, 0);

    // Имя по-прежнему открывает профиль.
    await tester.tap(find.text('Суннат Бакиджанов'));
    expect(profileTaps, 1);
    expect(closeTaps, 3);
    await cubit.close();
  });

  testWidgets('closed dialog shows grey «Диалог закрыт»', (tester) async {
    final cubit = await cubitWith(ChatDialogStatus.closed);
    await pumpBar(tester, cubit);

    expect(tester.takeException(), isNull);
    expect(find.text('Закрыть диалог'), findsNothing);
    expect(find.text('Диалог закрыт'), findsOneWidget);
    await cubit.close();
  });
}
