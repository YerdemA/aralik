// Renders the leaderboard (light and dark), settings (the one name),
// the duel lobby, the duel search and a tournament (room, reveal, standings) with the real Roboto font into
// build/screens/, to look at the design:
//
//   flutter test tools/screens/render_screens_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aralik/features/achievements/achievements_screen.dart';
import 'package:aralik/core/mascot_parts.dart';
import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/daily.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/duel_client.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/duel/duel_lobby_screen.dart';
import 'package:aralik/features/duel/duel_screen.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/features/duel/duel_search_view.dart';
import 'package:aralik/data/tournament_client.dart';
import 'package:aralik/features/tournament/tournament_entry_screen.dart';
import 'package:aralik/features/tournament/tournament_screen.dart';
import 'package:aralik/features/leaderboard/leaderboard_screen.dart';
import 'package:aralik/data/ranked_client.dart';
import 'package:aralik/features/profile/player_screen.dart';
import 'package:aralik/features/profile/profile_screen.dart';
import 'package:aralik/features/settings/mascot_screen.dart';
import 'package:aralik/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Directory _materialFonts() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    final fonts = Directory('${dir.path}/bin/cache/artifacts/material_fonts');
    if (fonts.existsSync()) return fonts;
    if (dir.parent.path == dir.path) throw StateError('fonts not found');
    dir = dir.parent;
  }
}

Future<void> _loadRoboto() async {
  final loader = FontLoader('Roboto');
  for (final f in ['regular', 'medium', 'bold', 'black']) {
    final bytes = File('${_materialFonts().path}/roboto-$f.ttf')
        .readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('${_materialFonts().path}/materialicons-regular.otf')
              .readAsBytesSync(),
        ),
      ),
    );
  await icons.load();
}

ThemeData _withRoboto(ThemeData t) => t.copyWith(
  textTheme: t.textTheme.apply(fontFamily: 'Roboto'),
  filledButtonTheme: FilledButtonThemeData(
    style: t.filledButtonTheme.style?.copyWith(
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Roboto',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: (t.outlinedButtonTheme.style ?? const ButtonStyle()).copyWith(
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w700),
      ),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: (t.textButtonTheme.style ?? const ButtonStyle()).copyWith(
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
      ),
    ),
  ),
);

Map<String, Object?> _entry(int rank, String name, int points, int hits) => {
  'rank': rank,
  'nickname': name,
  'points': points,
  'hits': hits,
  'me': false,
};

void main() {
  final out = Directory('build/screens')..createSync(recursive: true);
  final boundary = GlobalKey();

  Future<void> snap(WidgetTester tester, String name) async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${out.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('render leaderboard', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    final day = dayIndexFor(DateTime.now());
    for (final (name, theme, tab) in [
      ('liderlik', AppTheme.light, LeaderboardTab.day),
      ('liderlik-koyu', AppTheme.dark, LeaderboardTab.day),
      ('liderlik-arsiv', AppTheme.light, LeaderboardTab.archive),
      ('liderlik-arsiv-koyu', AppTheme.dark, LeaderboardTab.archive),
    ]) {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = LeaderboardStore(
        prefs,
        serviceUri: () => Uri.parse('https://lb.example/'),
        deviceKey: () async => null,
        request: (method, uri, [body]) async => (
          status: 200,
          body: uri.path == '/v1/archive'
              ? _archive(day)
              : {
                  'day': day,
                  'players': 64,
                  'limit': 10,
                  'top': [
                    _entry(1, 'Aslan', 482, 5),
                    _entry(2, 'Pars', 455, 5),
                    _entry(3, 'Kartal', 431, 5),
                    _entry(4, 'Tilki', 402, 4),
                    _entry(5, 'Ceylan', 377, 4),
                    _entry(6, 'Baykuş', 350, 4),
                  ],
                  'me': {'rank': 9, 'points': 311, 'hits': 4},
                },
        ),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: LeaderboardScreen(
              store: store,
              settings: SettingsStore(prefs),
              day: day,
              dayDone: true,
              initialTab: tab,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await snap(tester, name);
    }
  });

  testWidgets('render duel search', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    for (final (name, theme) in [
      ('duello-arama', AppTheme.light),
      ('duello-arama-koyu', AppTheme.dark),
    ]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: Scaffold(
              appBar: AppBar(
                leading: const CloseButton(),
                title: const Text('Düello'),
              ),
              body: const SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: DuelSearchView(name: 'Ayşe', firstTip: 5),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(seconds: 4));
      await snap(tester, name);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('render settings', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'duel_name': 'Ayşe',
      'name_changed_at': DateTime.now().millisecondsSinceEpoch,
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Ayşe',
    });
    final prefs = await SharedPreferences.getInstance();
    final store = LeaderboardStore(
      prefs,
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => null,
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(AppTheme.light),
          home: SettingsScreen(
            settings: SettingsStore(prefs),
            leaderboard: store,
            onProfile: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await snap(tester, 'ayarlar');
  });

  // Another player's profile, whole, and the notice about it.
  for (final (label, theme, hidden) in [
    ('acik', AppTheme.light, false),
    ('koyu', AppTheme.dark, false),
    ('gizli', AppTheme.light, true),
  ]) {
    testWidgets('render another player, $label', (tester) async {
      phone(tester);
      if (!hidden) {
        tester.view.physicalSize = Size(
          tester.view.physicalSize.width,
          1290 * tester.view.devicePixelRatio,
        );
      }
      await tester.runAsync(_loadRoboto);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({
        'lb_id': 'p1',
        'lb_token': 't',
        'lb_nickname': 'Ayşe',
      });
      final store = LeaderboardStore(
        await SharedPreferences.getInstance(),
        serviceUri: () => Uri.parse('https://lb.example/'),
        deviceKey: () async => null,
        request: (method, uri, [body]) async => (
          status: 200,
          body: {
            'nickname': 'Kaplan',
            'look': '012103112',
            'hidden': hidden,
            'medals': [
              {'kind': 'wolf', 'year': 2026},
              {'kind': 'wolf', 'year': 2027},
              {'kind': 'gladiator', 'year': 2027},
            ],
            'firsts': 7,
            'badges': [for (final a in achievements.take(12)) a.id],
            'stats': {
              'days': 48,
              'longest_streak': 21,
              'average': 312,
              'best': 455,
              'answered': 412,
              'hits': 268,
              'duels': 64,
              'duels_won': 37,
              'tournaments_won': 3,
            },
          },
        ),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: PlayerScreen(store: store, name: 'Kaplan'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await snap(tester, 'oyuncu-$label');
      if (hidden) {
        showProfileNotice(
          tester.element(find.byType(ListView)),
          store,
        ).ignore();
        await tester.pumpAndSettle();
        await snap(tester, 'oyuncu-bilgi');
      }
    });
  }

  for (final (label, theme) in [
    ('acik', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    testWidgets('render profile, $label', (tester) async {
      phone(tester);
      tester.view.physicalSize = Size(
        tester.view.physicalSize.width,
        1560 * tester.view.devicePixelRatio,
      );
      await tester.runAsync(_loadRoboto);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({
        'duel_name': 'Ayşe',
        'mascot_look': '111002024',
        'lb_id': 'p1',
        'lb_token': 't',
        'lb_nickname': 'Ayşe',
        'lb_awards':
            '[{"kind":"wolf","year":2026},{"kind":"wolf","year":2027},'
            '{"kind":"gladiator","year":2027}]',
        'badges': [for (final a in achievements.take(12)) a.id],
        'completed_days': [for (var d = 1; d <= 21; d++) '$d'],
        for (var d = 1; d <= 21; d++)
          'daily_results_$d': ['90:1', '${40 + d}:1', '85:1', '0:0', '70:1'],
        'answered': 412,
        'hits': 268,
        'duels_played': 64,
        'duels_won': 37,
        'tournaments_won': 3,
        'lb_firsts': 7,
      });
      final prefs = await SharedPreferences.getInstance();
      final store = LeaderboardStore(
        prefs,
        serviceUri: () => Uri.parse('https://lb.example/'),
        deviceKey: () async => null,
        request: (method, uri, [body]) async => (status: 500, body: null),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: ProfileScreen(
              settings: SettingsStore(prefs),
              stats: StatsStore(prefs),
              leaderboard: store,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await snap(tester, 'profil-$label');
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      await snap(tester, 'profil-alt-$label');
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.changeName));
      await tester.pumpAndSettle();
      await snap(tester, 'profil-ad-$label');
    });
  }

  testWidgets('render ranked table', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'duel_name': 'Yusuf',
      'mascot_look': '011100100',
    });
    final prefs = await SharedPreferences.getInstance();
    const names = ['Deniz', 'Ayşe', 'Yusuf', 'Bora', 'Cem', 'Ece', 'Gül'];
    const looks = [
      '120131212',
      '111002024',
      '011100100',
      '002240311',
      '014312103',
      '100003020',
      '121110432',
    ];
    Map<String, Object?> row(int i) => {
      'rank': i + 1,
      'nickname': names[i],
      'rating': 386 - i * 23,
      'played': 20 - i,
      'won': 14 - i,
      'drawn': 1,
      'average': 290 - i * 9,
      'hitRate': 81 - i * 2,
      'look': looks[i],
    };
    final service = RankedService(
      serviceUri: () => Uri.parse('https://lb.example/'),
      account: () => (id: 'p3', token: 't', nickname: 'Yusuf'),
      prefs: prefs,
      request: (method, uri, [body]) async => (
        status: 200,
        body: <String, Object?>{
          'month': 202611,
          'current': 202611,
          'mode': 'bank',
          'players': 48,
          'top': [for (var i = 0; i < names.length; i++) row(i)],
          'me': row(2),
        },
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(AppTheme.light),
          home: LeaderboardScreen(
            store: LeaderboardStore(
              prefs,
              serviceUri: () => Uri.parse('https://lb.example/'),
              deviceKey: () async => null,
            ),
            ranked: service,
            settings: SettingsStore(prefs),
            day: 10,
            dayDone: true,
            initialTab: LeaderboardTab.duel,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await snap(tester, 'aylik-siralama');
  });

  testWidgets('render mascot editor', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'mascot_look': '110021212',
      'completed_days': [for (var d = 0; d < 34; d++) '$d'],
      'duels_won': 12,
      'tournaments_played': 4,
      'tournaments_won': 1,
      'free_rounds': 18,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(AppTheme.light),
          home: MascotScreen(
            settings: SettingsStore(prefs),
            stats: StatsStore(prefs),
            leaderboard: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await snap(tester, 'maskot');
    // A locked part tried on, then the rows of clothes further down.
    final mohawk = find.bySemanticsLabel(RegExp('Mohikan'));
    await tester.drag(
      find.text(AppStrings.mascotGender),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.text('Kıvırcık'), const Offset(-900, 0));
    await tester.pumpAndSettle();
    await tester.tap(mohawk);
    await tester.pumpAndSettle();
    await snap(tester, 'maskot-deneme');
    await tester.drag(
      find.text(AppStrings.mascotHairColor),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    await snap(tester, 'maskot-kiyafet');
  });

  testWidgets('render the sheet of new badges and parts', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(AppTheme.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showNewAchievements(
                  context,
                  [achievements.first],
                  parts: [
                    for (final id in const [
                      'hair_mohawk',
                      'glasses_gladiator',
                      'extra_owl',
                    ])
                      mascotParts.firstWhere((p) => p.id == id),
                  ],
                  onSeeAll: () {},
                  onWear: () {},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await snap(tester, 'yeni-parcalar');
  });

  testWidgets('render duel lobby and tournament entry', (tester) async {
    await tester.runAsync(_loadRoboto);
    const named = {'duel_name': 'Ayşe', 'mascot_look': '110030010'};
    for (final (suffix, prefs, theme, size) in [
      ('', named, AppTheme.light, const Size(360, 780)),
      ('-koyu', named, AppTheme.dark, const Size(360, 780)),
      ('-kucuk', named, AppTheme.light, const Size(320, 568)),
      ('-adsiz', <String, Object>{}, AppTheme.light, const Size(360, 780)),
    ]) {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues(prefs);
      final settings = await SettingsStore.open();
      final stats = await StatsStore.open();
      final uri = Uri.parse('https://lb.example/');
      for (final (name, screen) in [
        (
          'duello-lobi',
          DuelLobbyScreen(
            service: DuelService(serviceUri: () => uri),
            repository: QuestionRepository(),
            stats: stats,
            settings: settings,
          ),
        ),
        (
          'turnuva-giris',
          TournamentEntryScreen(
            service: TournamentService(serviceUri: () => uri),
            repository: QuestionRepository(),
            stats: stats,
            settings: settings,
          ),
        ),
      ]) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              key: UniqueKey(),
              debugShowCheckedModeBanner: false,
              theme: _withRoboto(theme),
              home: screen,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await snap(tester, '$name$suffix');
      }
    }
  });

  testWidgets('render tournament rooms', (tester) async {
    await tester.runAsync(_loadRoboto);
    final repository = QuestionRepository();
    await tester.runAsync(repository.load);
    const people = [
      ('Ayşe', '110030010'),
      ('Bora', '011211101'),
      ('Cem', '014110303'),
      ('Deniz', '120010004'),
      ('Ece', '100020022'),
      ('Kartal', '013300211'),
      ('Pars', '022400131'),
      ('Baykuş', '010000040'),
    ];
    for (final (name, theme, size, count, you) in [
      ('uc', AppTheme.light, const Size(360, 780), 3, 1),
      ('sekiz', AppTheme.light, const Size(360, 780), 8, 1),
      ('sekiz-koyu', AppTheme.dark, const Size(360, 780), 8, 2),
      ('kucuk', AppTheme.light, const Size(320, 568), 5, 1),
    ]) {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final stats = await StatsStore.open();
      final channel = _Channel();
      void say(Map<String, Object?> m) => channel.incoming.add(jsonEncode(m));
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: TournamentScreen(
              service: TournamentService(
                serviceUri: () => Uri.parse('https://lb.example/'),
                connect: (_) async => channel,
              ),
              repository: repository,
              stats: stats,
              code: 'K7M2P',
              name: people[you - 1].$1,
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      say({'t': 'welcome', 'you': you});
      say({
        't': 'room',
        'code': 'K7M2P',
        'host': 1,
        'count': 5,
        'players': [
          for (final (k, (n, look)) in people.take(count).indexed)
            {'id': k + 1, 'name': n, 'look': look, 'results': k == 3},
        ],
        'min': 3,
        'max': 8,
      });
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await snap(tester, 'turnuva-oda-$name');
    }
  });

  for (final (suffix, theme) in [
    ('', AppTheme.light),
    ('-koyu', AppTheme.dark),
  ]) {
    testWidgets('render duel reactions$suffix', (tester) async {
      phone(tester);
      await tester.runAsync(_loadRoboto);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final stats = await StatsStore.open();
      final repository = QuestionRepository();
      final bank = await tester.runAsync(repository.load);
      final channel = _Channel();
      void say(Map<String, Object?> m) => channel.incoming.add(jsonEncode(m));
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: DuelScreen(
              service: DuelService(
                serviceUri: () => Uri.parse('https://lb.example/'),
                connect: (_) async => channel,
              ),
              repository: repository,
              stats: stats,
              code: 'K7M2P',
              name: 'Ayşe',
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      say({
        't': 'start',
        'you': 0,
        'names': ['Ayşe', 'Bora'],
        'looks': ['111002024', '014312103'],
        'questions': [bank!.first.id],
        'questionMs': 15000,
      });
      say({'t': 'question', 'i': 0, 'ms': 15000});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      say({'t': 'react', 'seat': 1, 'r': 'laugh'});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await snap(tester, 'duello-tepki-baloncuk$suffix');
      // Held down: the panel, the finger on "Kıl payı!".
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel(AppStrings.reactionButton)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.moveTo(
        tester.getCenter(find.text(AppStrings.reactionClose)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await snap(tester, 'duello-tepki-panel$suffix');
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 400));
      await snap(tester, 'duello-tepki$suffix');
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('render tournament', (tester) async {
    phone(tester);
    await tester.runAsync(_loadRoboto);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final stats = await StatsStore.open();
    final repository = QuestionRepository();
    final bank = (await tester.runAsync(repository.load))!;
    final question = bank[3];
    final channel = _Channel();
    void say(Map<String, Object?> m) => channel.incoming.add(jsonEncode(m));
    const names = ['Ayşe', 'Bora', 'Cem', 'Deniz', 'Ece'];
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(AppTheme.light),
          home: TournamentScreen(
            service: TournamentService(
              serviceUri: () => Uri.parse('https://lb.example/'),
              connect: (_) async => channel,
            ),
            repository: repository,
            stats: stats,
            code: 'K7M2P',
            name: 'Ayşe',
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    say({'t': 'welcome', 'you': 1});
    say({
      't': 'room',
      'code': 'K7M2P',
      'host': 1,
      'count': 5,
      'players': [
        for (final (k, n) in names.indexed) {'id': k + 1, 'name': n},
      ],
      'min': 3,
      'max': 8,
    });
    await settle();
    await snap(tester, 'turnuva-oda');

    say({
      't': 'start',
      'questions': [question.id],
      'questionMs': 15000,
      'players': [
        for (final (k, n) in names.indexed) {'id': k + 1, 'name': n},
      ],
    });
    say({'t': 'question', 'i': 0, 'ms': 15000});
    await settle();
    final a = question.answer.round();
    say({
      't': 'reveal',
      'i': 0,
      'results': [
        {'id': 1, 'low': a - 2, 'high': a + 3, 'points': 92, 'hit': true},
        {'id': 2, 'low': a - 40, 'high': a + 30, 'points': 48, 'hit': true},
        {'id': 3, 'low': a + 20, 'high': a + 60, 'points': -12, 'hit': false},
        {'id': 4, 'low': null, 'high': null, 'points': -50, 'hit': false},
        {'id': 5, 'low': a - 10, 'high': a + 10, 'points': 77, 'hit': true},
      ],
    });
    say({
      't': 'end',
      'questions': 5,
      'standings': [
        {'id': 1, 'name': 'Ayşe', 'points': 402, 'hits': 5, 'left': false},
        {'id': 5, 'name': 'Ece', 'points': 351, 'hits': 4, 'left': false},
        {'id': 2, 'name': 'Bora', 'points': 280, 'hits': 4, 'left': false},
        {'id': 3, 'name': 'Cem', 'points': 120, 'hits': 2, 'left': false},
        {'id': 4, 'name': 'Deniz', 'points': -150, 'hits': 0, 'left': true},
      ],
    });
    await settle();
    await snap(tester, 'turnuva-soru-sonu');
    await tester.tap(find.byType(FilledButton).last);
    await settle();
    await snap(tester, 'turnuva-sonuc');
    await tester.pumpWidget(const SizedBox());
  });
}

class _Channel implements DuelChannel {
  final incoming = StreamController<String>();

  @override
  Stream<String> get messages => incoming.stream;

  @override
  void send(String message) {}

  @override
  Future<void> close() async {}
}

/// The archive tab's sample: a week of day leaders, last month's podiums.
Map<String, Object?> _archive(int today) => {
  'days': [
    for (final (i, name, look) in [
      (1, 'Aslan', '120131212'),
      (2, 'Ayşe', '111002024'),
      (3, 'Pars', '002240311'),
      (4, 'Ece', '100003020'),
      (5, 'Kartal', '014312103'),
      (6, 'Gül', '121110432'),
      (7, 'Aslan', '120131212'),
    ])
      {'day': today - i, 'nickname': name, 'points': 470 - i * 9, 'look': look},
  ],
  'month': 202610,
  'duels': {
    'bank': [
      {'rank': 1, 'nickname': 'Deniz', 'rating': 412, 'look': '120131212'},
      {'rank': 2, 'nickname': 'Ayşe', 'rating': 377, 'look': '111002024'},
      {'rank': 3, 'nickname': 'Bora', 'rating': 351, 'look': '002240311'},
    ],
    'math': [
      {'rank': 1, 'nickname': 'Cem', 'rating': 298, 'look': '014312103'},
      {'rank': 2, 'nickname': 'Gül', 'rating': 240, 'look': '121110432'},
    ],
  },
};
