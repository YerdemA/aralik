import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/achievements/achievements_screen.dart';
import 'package:aralik/features/profile/player_screen.dart';
import 'package:aralik/features/profile/profile_screen.dart';
import 'package:aralik/features/settings/mascot_screen.dart';
import 'package:aralik/features/stats/stats_screen.dart';
import 'package:aralik/widgets/award_medal.dart';
import 'package:aralik/widgets/stat_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

Future<SettingsStore> settingsStore([Map<String, Object> prefs = const {}]) {
  SharedPreferences.setMockInitialValues(prefs);
  return SettingsStore.open();
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the one name is chosen in the profile', (tester) async {
    final settings = await settingsStore();
    await tester.pumpWidget(
      app(ProfileScreen(settings: settings, stats: await StatsStore.open())),
    );
    expect(find.text(AppStrings.userNameUnset), findsOneWidget);
    await tester.tap(find.text(AppStrings.duelPickName));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'x');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nicknameTooShort), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Ayşe ');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.userName, 'Ayşe');
    expect(find.text('Ayşe'), findsOneWidget);
    // The first choice is free; a change then waits three days.
    expect(settings.nextNameChange(), isNull);

    await tester.tap(find.text(AppStrings.changeName));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bora');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.userName, 'Bora');
    final next = settings.nextNameChange();
    expect(next, isNotNull);
    expect(find.text(AppStrings.userNameNextChange(next!)), findsOneWidget);

    await tester.tap(find.text(AppStrings.changeName));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.renameWait(next)), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isFalse);
  });

  testWidgets('while joined a change renames on the leaderboard too', (
    tester,
  ) async {
    _tall(tester);
    final settings = await settingsStore({'duel_name': 'Ayşe'});
    final prefs = await SharedPreferences.getInstance();
    final sent = <String, Object?>{};
    var wait = false;
    final store = LeaderboardStore(
      prefs,
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => null,
      request: (method, uri, [body]) async {
        sent[uri.path] = body;
        return switch (uri.path) {
          '/v1/register' => (
            status: 201,
            body: {'id': 'p1', 'token': 't', 'nickname': body!['nickname']},
          ),
          '/v1/rename' when wait => (
            status: 429,
            body: {
              'error': 'rename_wait',
              'retry_at': DateTime(2026, 11, 20).millisecondsSinceEpoch,
            },
          ),
          '/v1/rename' => (status: 200, body: {'nickname': body!['nickname']}),
          _ => (status: 200, body: const <String, Object?>{}),
        };
      },
    );
    await store.join('Ayşe');
    await tester.pumpWidget(
      app(
        ProfileScreen(
          settings: settings,
          stats: await StatsStore.open(),
          leaderboard: store,
        ),
      ),
    );

    await tester.tap(find.text(AppStrings.changeName));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bora');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect((sent['/v1/rename']! as Map)['nickname'], 'Bora');
    expect(store.account?.nickname, 'Bora');
    expect(settings.userName, 'Bora');

    // The server knows of a later change than the app: its date wins.
    await settings.freeNameChange();
    wait = true;
    await tester.tap(find.text(AppStrings.changeName));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cem');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.userName, 'Bora');
    expect(
      settings.nextNameChange(DateTime(2026, 11, 19)),
      DateTime(2026, 11, 20),
    );
    expect(
      find.text(AppStrings.renameWait(DateTime(2026, 11, 20))),
      findsOneWidget,
    );
  });

  testWidgets('medals won, known offline too, and the badges', (tester) async {
    _tall(tester);
    final badges = [for (final a in achievements.take(12)) a.id];
    final settings = await settingsStore({
      'duel_name': 'Ayşe',
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Ayşe',
      'lb_awards':
          '[{"kind":"wolf","year":2026},{"kind":"wolf","year":2027},'
          '{"kind":"gladiator","year":2027}]',
      'badges': badges,
    });
    final stats = await StatsStore.open();
    final store = LeaderboardStore(
      await SharedPreferences.getInstance(),
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => null,
      request: (method, uri, [body]) async => (status: 500, body: null),
    );
    await tester.pumpWidget(
      app(ProfileScreen(settings: settings, stats: stats, leaderboard: store)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final medals = tester.widgetList<AwardMedal>(find.byType(AwardMedal));
    expect(medals.map((m) => m.times), unorderedEquals([2, 1]));
    // All of them, the latest first, each with its name.
    final shown = tester
        .widgetList<AchievementMedal>(find.byType(AchievementMedal))
        .map((m) => m.achievement.id);
    expect(shown, badges.reversed);
    for (final a in achievements.take(12)) {
      expect(find.text(a.title), findsOneWidget);
    }

    await tester.tap(find.text(AppStrings.badges));
    await tester.pumpAndSettle();
    expect(find.byType(AchievementsScreen), findsOneWidget);
  });

  testWidgets('with the statistics it shows all that others see', (
    tester,
  ) async {
    _tall(tester);
    final badges = [for (final a in achievements.take(12)) a.id];
    final settings = await settingsStore({
      'duel_name': 'Ayşe',
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Ayşe',
      'badges': badges,
      'completed_days': ['10'],
      'daily_results_10': ['90:1', '80:1', '-20:0', '0:0', '60:1'],
      'answered': 3,
      'hits': 2,
    });
    final stats = await StatsStore.open();
    for (var i = 0; i < 3; i++) {
      await stats.recordDuel(won: i < 2, math: false);
    }
    await stats.recordTournament(won: true);
    final own = stats.ownProfile();
    final store = LeaderboardStore(
      await SharedPreferences.getInstance(),
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => null,
      request: (method, uri, [body]) async => switch (uri.path) {
        '/v1/firsts' => (status: 200, body: {'firsts': 7}),
        '/v1/profile' => (
          status: 200,
          // What the server gives of what this phone sends.
          body: {
            'nickname': 'Ayşe',
            'firsts': 7,
            'badges': own.badges,
            'stats': own.stats.toJson(),
          },
        ),
        _ => (status: 500, body: null),
      },
    );

    Set<(String, String)> tiles() => {
      for (final t in tester.widgetList<StatTile>(find.byType(StatTile)))
        (t.label, t.value),
    };
    await tester.pumpWidget(app(PlayerScreen(store: store, name: 'Ayşe')));
    await tester.pumpAndSettle();
    final others = tiles();
    expect(others, hasLength(9));

    await tester.pumpWidget(app(StatsScreen(stats: stats, today: 10)));
    await tester.pumpAndSettle();
    final detailed = tiles();
    // The hit rate is in the calibration there.
    expect(find.textContaining(AppStrings.calibration), findsWidgets);

    await tester.pumpWidget(
      app(ProfileScreen(settings: settings, stats: stats, leaderboard: store)),
    );
    await tester.pumpAndSettle();
    expect(tiles(), {
      (AppStrings.dayFirsts, '7'),
      (AppStrings.duelsPlayed, '3'),
      (AppStrings.duelsWon, '2'),
      (AppStrings.tournamentsWon, '1'),
    });
    expect(others.difference({...detailed, ...tiles()}), {
      (AppStrings.hitRate, AppStrings.percent(67)),
    });
    // "Profilimi gizle" is right under the mascot's button.
    final mascot = tester.getBottomLeft(find.text(AppStrings.mascotEdit)).dy;
    final hide = tester.getTopLeft(find.text(AppStrings.profileHide)).dy;
    expect(hide, greaterThan(mascot));
    expect(hide, lessThan(tester.getTopLeft(find.text(AppStrings.awards)).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new player: no name, no server, large text', (tester) async {
    _tall(tester);
    final settings = await settingsStore();
    final stats = await StatsStore.open();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: ProfileScreen(settings: settings, stats: stats),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(AppStrings.userNameUnset), findsOneWidget);
    expect(find.text(AppStrings.awards), findsNothing);
    await tester.tap(find.text(AppStrings.mascotEdit));
    await tester.pumpAndSettle();
    expect(find.byType(MascotScreen), findsOneWidget);
  });

  testWidgets('"Profilimi gizle" for a joined player; offline it stays', (
    tester,
  ) async {
    _tall(tester);
    final settings = await settingsStore({
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Kaplan',
    });
    final stats = await StatsStore.open();
    var online = true;
    final store = LeaderboardStore(
      await SharedPreferences.getInstance(),
      serviceUri: () => Uri.parse('https://lb.example/'),
      request: (_, uri, [body]) async => online
          ? (status: 200, body: {'hidden': body?['hidden'] == true})
          : throw Exception('offline'),
      deviceKey: () async => null,
      ownProfile: stats.ownProfile,
    );
    await tester.pumpWidget(
      app(ProfileScreen(settings: settings, stats: stats, leaderboard: store)),
    );
    await tester.tap(find.text(AppStrings.profileHide));
    await tester.pumpAndSettle();
    expect(store.profileHidden, isTrue);

    online = false;
    await tester.tap(find.text(AppStrings.profileHide));
    await tester.pumpAndSettle();
    expect(store.profileHidden, isTrue);
    expect(find.text(AppStrings.profileHideFailed), findsOneWidget);

    await store.leave().then((_) {}, onError: (_) {});
    online = true;
    await store.leave();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileHide), findsNothing);
  });
}
