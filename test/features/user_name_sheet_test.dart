import 'package:aralik/core/strings.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/settings/settings_screen.dart';
import 'package:aralik/features/settings/user_name_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('an account that comes back meanwhile keeps its name', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.open();
    final sent = <String>[];
    final leaderboard = LeaderboardStore(
      await SharedPreferences.getInstance(),
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => 'd' * 64,
      request: (method, uri, [body]) async {
        sent.add(uri.path);
        return (
          status: 200,
          body: const {
            'account': {'id': 'p7', 'token': 't7', 'nickname': 'Kaplan'},
            'days': <Object>[],
          },
        );
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showUserNameSheet(context, settings, leaderboard),
            child: const Text('ad'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ad'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Deneme');
    await tester.runAsync(() => leaderboard.checkDevice(4));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nameRestored('Kaplan')), findsOneWidget);
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(settings.userName, 'Kaplan');
    expect(sent, ['/v1/device']); // no rename
  });

  group('a first name joins the leaderboard', () {
    late SettingsStore settings;
    late LeaderboardStore store;
    late List<String> sent;
    late JsonReply Function(Map<String, Object?> body) register;

    JsonReply joined(Map<String, Object?> body) => (
      status: 201,
      body: {'id': 'p1', 'token': 't', 'nickname': body['nickname']},
    );

    Future<void> open(
      WidgetTester tester, {
      Map<String, Object> prefs = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      settings = await SettingsStore.open();
      sent = [];
      register = joined;
      store = LeaderboardStore(
        await SharedPreferences.getInstance(),
        serviceUri: () => Uri.parse('https://lb.example/'),
        deviceKey: () async => null,
        request: (method, uri, [body]) async {
          sent.add(uri.path);
          return uri.path == '/v1/register'
              ? register(body!)
              : (status: 200, body: const <String, Object?>{});
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showUserNameSheet(context, settings, store),
              child: const Text('ad'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ad'));
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester, String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
    }

    testWidgets('and says so first', (tester) async {
      await open(tester);
      expect(find.text(AppStrings.userNameJoins), findsOneWidget);
      expect(sent, isEmpty);
      await save(tester, 'Kaplan');
      expect(find.byType(TextField), findsNothing);
      expect(store.account?.nickname, 'Kaplan');
      expect(settings.userName, 'Kaplan');
      expect(settings.nextNameChange(), isNull);
      expect(store.profileNoticeDue, isFalse);
    });

    testWidgets('fits a small phone with the keyboard up', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.reset);
      await open(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(AppStrings.save));
      await save(tester, 'Kaplan');
      expect(store.joined, isTrue);
    });

    testWidgets('a taken one keeps the sheet open', (tester) async {
      await open(tester);
      register = (_) => (status: 409, body: {'error': 'nickname_taken'});
      await save(tester, 'Kaplan');
      expect(find.text(AppStrings.nicknameTaken), findsOneWidget);
      expect(settings.userName, isNull);
      register = joined;
      await save(tester, 'Pars');
      expect(store.account?.nickname, 'Pars');
    });

    testWidgets('offline it is kept, joining waits and can be called off', (
      tester,
    ) async {
      await open(tester);
      register = (_) => throw const FormatException('offline');
      await save(tester, 'Kaplan');
      expect(find.byType(TextField), findsNothing);
      expect(settings.userName, 'Kaplan');
      expect(store.joinPending, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(settings: settings, leaderboard: store),
        ),
      );
      await tester.scrollUntilVisible(find.text(AppStrings.joinCancel), 200);
      await tester.ensureVisible(find.text(AppStrings.joinCancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.joinCancel));
      await tester.pumpAndSettle();
      expect(store.joinPending, isFalse);
      expect(settings.userName, 'Kaplan');
      expect(sent, isNot(contains('/v1/delete')));
    });

    testWidgets('a restored account keeps its own name and says so', (
      tester,
    ) async {
      await open(tester);
      register = (_) => (
        status: 200,
        body: {'id': 'p7', 'token': 't', 'nickname': 'Aslan', 'restored': true},
      );
      await save(tester, 'Kaplan');
      expect(find.text(AppStrings.nameRestored('Aslan')), findsOneWidget);
      expect(settings.userName, 'Aslan');
    });

    testWidgets('changing an earlier name does not join', (tester) async {
      await open(tester, prefs: {'duel_name': 'Aslan'});
      expect(find.text(AppStrings.userNameJoins), findsNothing);
      await save(tester, 'Kaplan');
      expect(settings.userName, 'Kaplan');
      expect(store.joined, isFalse);
      expect(store.joinPending, isFalse);
      expect(sent, isEmpty);
    });

    testWidgets('who left is not joined again by a new name', (tester) async {
      await open(tester);
      await save(tester, 'Kaplan');
      await store.leave();
      sent.clear();
      await tester.tap(find.text('ad'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.userNameJoins), findsNothing);
      await save(tester, 'Pars');
      expect(store.joined, isFalse);
      expect(sent, isEmpty);
    });
  });
}
