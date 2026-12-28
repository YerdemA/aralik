import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/core/year_awards.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/features/awards/year_awards_screen.dart';
import 'package:aralik/widgets/award_medal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _winner(
  AwardKind kind,
  String name, {
  int value = 21,
  int times = 1,
  bool me = false,
}) => {
  'kind': kind.id,
  'nickname': name,
  'value': value,
  'times': times,
  'look': '120131212',
  'me': me,
};

Map<String, Object?> _reply({
  int? year = 2026,
  List<int> years = const [2026],
  List<Object?>? winners,
  List<Object?> mine = const [],
}) => {
  'year': year,
  'years': years,
  'winners':
      winners ??
      [for (final k in AwardKind.values) _winner(k, 'Oyuncu ${k.index}')],
  'mine': mine,
};

void main() {
  late SharedPreferences prefs;
  late List<Uri> asked;
  late Object? Function(Uri uri) body;

  Future<LeaderboardStore> open({bool joined = true}) async {
    SharedPreferences.setMockInitialValues(
      joined ? {'lb_id': 'p1', 'lb_token': 't', 'lb_nickname': 'Kaplan'} : {},
    );
    prefs = await SharedPreferences.getInstance();
    asked = [];
    return LeaderboardStore(
      prefs,
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => null,
      request: (method, uri, [_]) async {
        asked.add(uri);
        final json = body(uri);
        return (status: json == null ? 500 : 200, body: json);
      },
    );
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  test('announced in January and February, in Turkey time', () {
    // 31 December 22:00 UTC is already 1 January in Turkey.
    expect(announcedYear(DateTime.utc(2026, 12, 31, 22)), 2026);
    expect(announcedYear(DateTime.utc(2026, 12, 31, 20)), isNull);
    expect(announcedYear(DateTime.utc(2027, 2, 28)), 2026);
    expect(announcedYear(DateTime.utc(2027, 3, 1)), isNull);
  });

  test('the medal changes with every win, up to diamond', () {
    expect([1, 2, 3, 4, 9].map(AwardTier.of), [
      AwardTier.gold,
      AwardTier.emerald,
      AwardTier.ruby,
      AwardTier.diamond,
      AwardTier.diamond,
    ]);
  });

  test('unknown kinds of a newer server are skipped', () {
    final awards = YearAwards.fromJson(
      _reply(
        winners: [
          {'kind': 'yeni', 'nickname': 'A', 'value': 1},
          _winner(AwardKind.wolf, 'B'),
          _winner(AwardKind.gladiator, 'C'),
        ],
      ),
    )!;
    expect(awards.winners.map((w) => w.nickname), ['C', 'B']);
    expect(YearAwards.fromJson('x'), isNull);
  });

  test('announced once, to players without an account too', () async {
    final store = await open(joined: false);
    final january = DateTime.utc(2027, 1, 1, 9);
    // Not settled yet: asked again on the next launch.
    body = (_) => _reply(year: null, years: [], winners: []);
    expect(await store.newAwards(january), isNull);
    body = (_) => _reply();
    final awards = await store.newAwards(january);
    expect(awards!.year, 2026);
    expect(asked.last.query, isEmpty);
    await store.markAwardsSeen(2026);
    asked.clear();
    expect(await store.newAwards(january), isNull);
    expect(asked, isEmpty);
    // A year later, last year's winners are not news.
    expect(await store.newAwards(DateTime.utc(2028, 1, 1, 1)), isNull);
    expect(asked, hasLength(1));
  });

  test('own medals stay on the phone until the player leaves', () async {
    final store = await open();
    body = (_) => _reply(
      mine: [
        {'kind': 'wolf', 'year': 2027, 'value': 3},
        {'kind': 'wolf', 'year': 2026, 'value': 5},
        {'kind': 'record', 'year': 2026, 'value': 400},
      ],
    );
    await store.fetchAwards(year: 2026);
    expect(asked.last.queryParameters, {'year': '2026', 'player': 'p1'});
    body = (_) => null; // the server is away
    await expectLater(
      store.fetchAwards(),
      throwsA(isA<LeaderboardException>()),
    );
    expect(store.ownAwards.map((a) => (a.kind, a.years.length, a.tier)), [
      (AwardKind.wolf, 2, AwardTier.emerald),
      (AwardKind.record, 1, AwardTier.gold),
    ]);
    body = (_) => {'deleted': true};
    await store.leave();
    expect(store.ownAwards, isEmpty);
  });

  for (final scale in [1.0, 1.6]) {
    testWidgets('all winners, the player\'s own first (text × $scale)', (
      tester,
    ) async {
      final store = await open();
      body = (_) => _reply(
        years: [2027, 2026],
        winners: [
          _winner(AwardKind.gladiator, 'Uzun Adlı Oyuncu 12', value: 1245),
          _winner(AwardKind.wolf, 'Kaplan', me: true),
        ],
      );
      await pump(tester, YearAwardsScreen(store: store), scale: scale);
      expect(tester.takeException(), isNull);
      expect(
        find.text(AppStrings.awardsWon([AwardKind.wolf.title])),
        findsOneWidget,
      );
      expect(find.text('Kaplan (${AppStrings.you})'), findsOneWidget);
      expect(find.byType(AwardMedal), findsNWidgets(3));
      await tester.tap(find.text('2027'));
      await tester.pumpAndSettle();
      expect(asked.last.queryParameters['year'], '2027');
    });
  }

  testWidgets('before the first year: what there is to win', (tester) async {
    final store = await open();
    body = (_) => _reply(year: null, years: [], winners: []);
    await pump(tester, YearAwardsScreen(store: store));
    expect(find.text(AppStrings.awardsUpcoming), findsOneWidget);
    expect(find.byType(AwardMedal), findsNWidgets(AwardKind.values.length));
  });

  testWidgets('own medals card: known ones offline, then the screen', (
    tester,
  ) async {
    final store = await open();
    await prefs.setString(
      'lb_awards',
      '[{"kind":"wolf","year":2026},{"kind":"wolf","year":2027}]',
    );
    body = (_) => null;
    await pump(
      tester,
      Scaffold(
        body: ListView(children: [OwnAwardsCard(store: store)]),
      ),
    );
    expect(find.text(AppStrings.awardsOwn(2)), findsOneWidget);
    expect(find.text('2026, 2027'), findsOneWidget);
    await tester.tap(find.text(AppStrings.awards));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.awardsLoadError), findsOneWidget);
  });
}
