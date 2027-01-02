import 'package:aralik/features/game/answer_input.dart';
import 'package:aralik/core/question_timer.dart';
import 'package:aralik/features/game/game_screen.dart';
import 'package:aralik/features/math/math_mode_screen.dart';
import 'package:aralik/core/app_update.dart';
import 'package:aralik/core/daily.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/invite_links.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/pending_match.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/reminders.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/duel/duel_lobby_screen.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/features/profile/profile_screen.dart';
import 'package:aralik/features/settings/settings_screen.dart';
import 'package:aralik/features/stats/stats_screen.dart';
import 'package:aralik/features/tournament/tournament_entry_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<StatsStore> pumpHome(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  int? latestAppBuild,
  Future<bool> Function()? openStore,
  bool withServer = false,
  PendingMatchStore? Function(SharedPreferences prefs)? pending,
  bool tour = false,
  InviteLinks? invites,
  JsonRequest? request,
}) async {
  HomeScreen.updateOffered = false;
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // The first-launch tour is tested on its own ([tour]); elsewhere it is
  // taken as seen so it does not cover the screen.
  SharedPreferences.setMockInitialValues({
    if (!tour) ...{
      'tour_home_seen': true,
      'tour_guess_seen': true,
      'tour_range_seen': true,
    },
    ...prefs,
  });
  final stats = await StatsStore.open();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: HomeScreen(
        repository: QuestionRepository(),
        stats: stats,
        settings: await SettingsStore.open(),
        latestAppBuild: () => latestAppBuild,
        invites: invites,
        openStore: openStore ?? () async => true,
        pending: pending?.call(await SharedPreferences.getInstance()),
        leaderboard: withServer
            ? LeaderboardStore(
                await SharedPreferences.getInstance(),
                serviceUri: () => Uri.parse('https://lb.example/'),
                deviceKey: () async => null,
                request: request,
              )
            : null,
      ),
    ),
  );
  return stats;
}

void main() {
  final today = dayIndexFor(DateTime.now());

  testWidgets('offers a newer build on Google Play once per launch', (
    tester,
  ) async {
    var opened = 0;
    await pumpHome(
      tester,
      latestAppBuild: appBuild + 1,
      openStore: () async {
        opened++;
        return true;
      },
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.updateTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.updateNow));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text(AppStrings.updateTitle), findsNothing);
    expect(HomeScreen.updateOffered, isTrue);
  });

  testWidgets('duel and free play sit side by side under the daily set', (
    tester,
  ) async {
    await pumpHome(tester, withServer: true);
    await tester.pumpAndSettle();
    final today = tester.getCenter(find.text(AppStrings.playToday));
    Offset tile(String title) => tester.getCenter(
      find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first,
    );
    final duel = tile(AppStrings.duel);
    final free = tile(AppStrings.freePlay);
    expect(today.dy, lessThan(duel.dy));
    expect(duel.dy, closeTo(free.dy, 1));
    expect(duel.dx, lessThan(free.dx));
  });

  testWidgets('a set played here before the data was cleared is locked', (
    tester,
  ) async {
    await pumpHome(
      tester,
      withServer: true,
      prefs: {
        'lb_device_played': ['$today'],
        'lb_device_checked': today,
      },
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.todayPlayedBefore), findsOneWidget);
    expect(find.text(AppStrings.playToday), findsNothing);
    await tester.tap(find.text(AppStrings.todayPlayedBefore));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.todayPlayedBefore), findsOneWidget);
  });

  testWidgets('once today is done, free play leads and the duel sits below', (
    tester,
  ) async {
    await pumpHome(
      tester,
      withServer: true,
      prefs: {
        'daily_results_$today': ['90:1', '80:1', '70:1', '-50:0', '60:1'],
        'completed_days': ['$today'],
        'lb_device_checked': today,
      },
    );
    await tester.pumpAndSettle();
    final newRound = tester.getCenter(find.text(AppStrings.newRound));
    final duel = tester.getCenter(find.text(AppStrings.duel));
    expect(newRound.dy, lessThan(duel.dy));
    // Today's board is only in the header, not a second time down here.
    expect(find.text(AppStrings.leaderboard), findsNothing);
  });

  testWidgets('without a server the tournament asks for the internet', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(find.text(AppStrings.modeTournament), findsOneWidget);
    expect(find.text(AppStrings.needsInternet), findsOneWidget);
  });

  testWidgets('math mode: pick basic, play with a 60 s clock', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.text(AppStrings.categoryMath));
    // Explicit frames, not pumpAndSettle: the home screen keeps animating.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MathModeScreen), findsOneWidget);
    expect(find.text(AppStrings.mathAdvanced), findsOneWidget);
    await tester.tap(find.text(AppStrings.mathBasic));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(GameScreen), findsOneWidget);
    // The clock counts from 30 s (its text depends on the real time).
    expect(
      find.byWidgetPredicate((w) => w is Countdown && w.limit == mathTimeLimit),
      findsOneWidget,
    );
  });

  testWidgets('no duel without a server', (tester) async {
    await pumpHome(tester);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.duel), findsNothing);
  });

  testWidgets('says nothing when this build is the newest', (tester) async {
    await pumpHome(tester, latestAppBuild: appBuild);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.updateTitle), findsNothing);
  });

  testWidgets('fresh install offers today\'s set', (tester) async {
    await pumpHome(tester);
    expect(find.text(AppStrings.playToday), findsOneWidget);
    expect(find.text(AppStrings.freePlay), findsOneWidget);
    // Only the streak is left of the stats, on today's card.
    expect(find.text(AppStrings.streakPill(0)), findsOneWidget);
    expect(find.text(AppStrings.calibrationNoData), findsNothing);
  });

  testWidgets('a half-played day can be continued', (tester) async {
    await pumpHome(
      tester,
      prefs: {
        'daily_results_$today': ['80:1', '-20:0'],
      },
    );
    expect(find.text(AppStrings.continueToday(2, 5)), findsOneWidget);
  });

  testWidgets('a finished day shows the score and share', (tester) async {
    await pumpHome(
      tester,
      prefs: {
        'daily_results_$today': ['100:1', '75:1', '40:1', '0:0', '72:1'],
        'completed_days': ['$today'],
        'answered': 5,
        'hits': 4,
      },
    );
    expect(find.text(AppStrings.todayDone), findsOneWidget);
    expect(find.text(AppStrings.scoreOutOf(287, 500)), findsOneWidget);
    expect(find.text(AppStrings.share), findsOneWidget);
    expect(find.text(AppStrings.playToday), findsNothing);
    // Free play takes over as the main card.
    expect(find.text(AppStrings.freePlay), findsOneWidget);
    expect(find.text(AppStrings.newRound), findsOneWidget);
    expect(find.text(AppStrings.todayTitle), findsNothing);
    expect(find.text(AppStrings.streakPill(1)), findsOneWidget);
  });

  group('the daily reminder', () {
    /// Finishes today's set (its last question has run out of time) and
    /// comes back from the summary.
    Future<List<String>> finishSet(
      WidgetTester tester, {
      required bool allowed,
    }) async {
      final calls = <String>[];
      rootBundle.clear(); // its cached futures belong to the last test
      const channel = MethodChannel('com.yerdema.kabaca/reminders');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'allowed' => allowed,
          'request' => 'denied',
          _ => null,
        };
      });
      final stats = await pumpHome(
        tester,
        prefs: {
          'daily_results_$today': ['80:1', '-20:0', '50:1', '60:1'],
          'daily_started_$today': '4:0',
        },
      );
      Reminders.instance = Reminders(
        settings: await SettingsStore.open(),
        stats: stats,
      );
      addTearDown(() {
        Reminders.instance = null;
        messenger.setMockMethodCallHandler(channel, null);
      });
      // The bank is read from the assets, outside the fake clock, so what
      // follows it takes turns between the two.
      Future<void> tap(String text) async {
        await tester.tap(find.text(text));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
        }
      }

      await tap(AppStrings.continueToday(4, 5));
      await tap(AppStrings.finish);
      await tap(AppStrings.backHome);
      // The first set also earns badges; their sheet comes first.
      await tap(AppStrings.badgesClose);
      return calls;
    }

    testWidgets('is offered after a finished set, then the phone asks', (
      tester,
    ) async {
      final calls = await finishSet(tester, allowed: false);
      expect(find.text(AppStrings.reminderOfferTitle), findsOneWidget);
      expect(calls, isNot(contains('request')));
      await tester.tap(find.text(AppStrings.reminderOfferYes));
      await tester.pumpAndSettle();
      expect(calls, contains('request'));
      final settings = await SettingsStore.open();
      expect(settings.reminderAsked, isTrue);
      expect(settings.reminderOn, isTrue);
    });

    testWidgets('a no turns it off without the phone asking', (tester) async {
      final calls = await finishSet(tester, allowed: false);
      await tester.tap(find.text(AppStrings.reminderOfferNo));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('request')));
      expect((await SettingsStore.open()).reminderOn, isFalse);
    });

    testWidgets('is not offered where notifications are allowed', (
      tester,
    ) async {
      await finishSet(tester, allowed: true);
      expect(find.text(AppStrings.reminderOfferTitle), findsNothing);
    });
  });

  testWidgets('the date and weekday are on today\'s card', (tester) async {
    await pumpHome(tester);
    expect(find.text(dayLabelWithWeekday(dateOfDay(today))), findsOneWidget);
  });

  testWidgets('fits a small phone without overflowing', (tester) async {
    await pumpHome(tester);
    tester.view.physicalSize = const Size(960, 1600); // 320 x 533 dp
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the four mode tiles are the same size', (tester) async {
    await pumpHome(tester, withServer: true);
    await tester.pumpAndSettle();
    Size tile(String title) => tester.getSize(
      find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first,
    );
    final duel = tile(AppStrings.duel);
    expect(tile(AppStrings.freePlay), duel);
    expect(tile(AppStrings.categoryMath), duel);
    expect(tile(AppStrings.tournament), duel);
  });

  testWidgets('large text makes the tiles taller, not cut', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpHome(tester, withServer: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finished day fits a small phone too', (tester) async {
    await pumpHome(
      tester,
      prefs: {
        'daily_results_$today': ['100:1', '75:1', '40:1', '0:0', '72:1'],
        'completed_days': ['$today'],
      },
    );
    tester.view.physicalSize = const Size(960, 1600); // 320 x 533 dp
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chart icon opens the stats screen', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byTooltip(AppStrings.stats));
    await tester.pumpAndSettle();
    expect(find.byType(StatsScreen), findsOneWidget);
  });

  testWidgets('the mascot opens the profile, settings too', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byTooltip(AppStrings.profile));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.profileHint));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('the gear icon opens settings', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  group('a match left behind', () {
    String record(Duration fromNow) => PendingMatch(
      kind: PendingKind.duel,
      code: 'K7M2P',
      rejoin: 's0',
      name: 'Ayşe',
      until: DateTime.now().add(fromNow),
    ).toJsonString();

    testWidgets('offers to go back or give up while the room waits', (
      tester,
    ) async {
      late PendingMatchStore store;
      await pumpHome(
        tester,
        prefs: {'pending_match': record(const Duration(seconds: 45))},
        pending: (prefs) => store = PendingMatchStore(prefs),
      );
      await tester.pump();
      expect(find.text(AppStrings.pendingDuelTitle), findsOneWidget);
      expect(find.text(AppStrings.pendingJoin), findsOneWidget);
      await tester.tap(find.text(AppStrings.duelResign));
      await tester.pump();
      expect(store.current, isNull);
      expect(find.text(AppStrings.pendingDuelTitle), findsNothing);
    });

    testWidgets('one whose time ran out is forgotten, with a word', (
      tester,
    ) async {
      late PendingMatchStore store;
      await pumpHome(
        tester,
        prefs: {'pending_match': record(const Duration(seconds: -5))},
        pending: (prefs) => store = PendingMatchStore(prefs),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(AppStrings.pendingDuelTitle), findsNothing);
      expect(find.text(AppStrings.pendingDuelExpired), findsOneWidget);
      expect(store.current, isNull);
    });
  });

  testWidgets('a first launch shows the home screen around, once', (
    tester,
  ) async {
    await pumpHome(tester, tour: true, prefs: {'name_asked': true});
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(AppStrings.tourWelcomeTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.tourNext));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AppStrings.tourDay), findsOneWidget);
    await tester.tap(find.text(AppStrings.tourSkip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text(AppStrings.tourDay), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('tour_home_seen'), isTrue);
    // Leaving it leaves all of it: no tour in the first question either.
    expect(prefs.getBool('tour_guess_seen'), isTrue);
    expect(prefs.getBool('tour_range_seen'), isTrue);
  });

  testWidgets(
    'the tour shows the profile, whose name and mascot left Settings',
    (tester) async {
      await pumpHome(tester, tour: true, prefs: {'name_asked': true});
      await tester.pump(const Duration(milliseconds: 800));
      for (var i = 0; i < 9; i++) {
        if (find.text(AppStrings.tourProfile).evaluate().isNotEmpty) break;
        await tester.tap(find.text(AppStrings.tourNext));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(find.text(AppStrings.tourProfile), findsOneWidget);
      await tester.tap(find.text(AppStrings.tourSkip));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    },
  );

  testWidgets('a player from before the tour does not get it', (tester) async {
    await pumpHome(tester, tour: true, prefs: {'answered': 12, 'hits': 10});
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text(AppStrings.tourWelcomeTitle), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('tour_guess_seen'), isTrue);
  });

  testWidgets('a first launch asks for a name, then shows around', (
    tester,
  ) async {
    await pumpHome(tester, tour: true);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AppStrings.userNameWelcomeTitle), findsOneWidget);
    expect(find.text(AppStrings.tourWelcomeTitle), findsNothing);
    await tester.enterText(find.byType(TextField), 'Pars');
    await tester.tap(find.text(AppStrings.save));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(AppStrings.userNameWelcomeTitle), findsNothing);
    expect(find.text(AppStrings.tourWelcomeTitle), findsOneWidget);
    final settings = await SettingsStore.open();
    expect(settings.userName, 'Pars');
    expect(settings.nameAsked, isTrue);
  });

  testWidgets('a name put off on the first launch is not asked again', (
    tester,
  ) async {
    await pumpHome(tester, tour: true, prefs: {'name_asked': true});
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AppStrings.userNameWelcomeTitle), findsNothing);
    expect(find.text(AppStrings.tourWelcomeTitle), findsOneWidget);
  });

  for (final (label, screen) in [
    (AppStrings.duel, DuelLobbyScreen),
    (AppStrings.tournament, TournamentEntryScreen),
  ]) {
    testWidgets('$label without a name asks for it, then opens', (
      tester,
    ) async {
      await pumpHome(tester, withServer: true);
      await tester.pump();
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.userNameNeededTitle), findsOneWidget);
      // Put off: still on the home screen.
      await tester.tap(find.text(AppStrings.userNameLater));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsNothing);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Pars');
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      expect(find.text('Pars'), findsOneWidget);
    });
  }

  testWidgets('an invite opens its room even when the name is put off', (
    tester,
  ) async {
    final invites = InviteLinks.instance..receive('https://kabaca.app/d/K7M3P');
    await pumpHome(tester, withServer: true, invites: invites);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.userNameNeededTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.userNameLater));
    await tester.pumpAndSettle();
    expect(find.byType(DuelLobbyScreen), findsOneWidget);
    expect(find.text('K7M3P', skipOffstage: false), findsOneWidget);
    expect(find.text(AppStrings.duelNameNeeded), findsOneWidget);
  });

  testWidgets('a player who joined earlier hears that profiles open now', (
    tester,
  ) async {
    await pumpHome(
      tester,
      withServer: true,
      prefs: {'lb_id': 'p1', 'lb_token': 't', 'lb_nickname': 'Kaplan'},
      // In January the year's awards are asked for first.
      request: (method, uri, [body]) async => (status: 503, body: null),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileNoticeTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.profileNoticeOk));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('lb_profile_notice'), isTrue);
  });

  group('a name chosen offline', () {
    const waiting = {'duel_name': 'Pars', 'lb_join_later': true};

    testWidgets('joins on the next launch', (tester) async {
      await pumpHome(
        tester,
        withServer: true,
        prefs: waiting,
        request: (method, uri, [body]) async => uri.path == '/v1/register'
            ? (
                status: 201,
                body: {'id': 'p1', 'token': 't', 'nickname': body!['nickname']},
              )
            : (status: 503, body: null),
      );
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lb_nickname'), 'Pars');
      expect(prefs.containsKey('lb_join_later'), isFalse);
    });

    testWidgets('and taken meanwhile is said once, not tried again', (
      tester,
    ) async {
      var tries = 0;
      Future<JsonReply> request(
        String method,
        Uri uri, [
        Map<String, Object?>? body,
      ]) async {
        if (uri.path != '/v1/register') return (status: 503, body: null);
        tries++;
        return (status: 409, body: {'error': 'nickname_taken'});
      }

      await pumpHome(
        tester,
        withServer: true,
        prefs: waiting,
        request: request,
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(AppStrings.joinNameRefused), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tries, 1);
    });

    testWidgets('a name without a wish to join stays off the board', (
      tester,
    ) async {
      final paths = <String>[];
      await pumpHome(
        tester,
        withServer: true,
        prefs: {'duel_name': 'Pars'},
        request: (method, uri, [body]) async {
          paths.add(uri.path);
          return (status: 503, body: null);
        },
      );
      await tester.pumpAndSettle();
      expect(paths, isNot(contains('/v1/register')));
    });
  });
}
