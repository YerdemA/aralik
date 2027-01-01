import 'package:flutter/services.dart';

import 'dart:convert';

import 'package:aralik/app.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/season_clock.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/core/mascot_look.dart';
import 'package:aralik/widgets/mascot.dart';
import 'package:aralik/widgets/season_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'tour_home_seen': true,
      'tour_guess_seen': true,
      'tour_range_seen': true,
    });
  });

  testWidgets('the running app puts the look on and takes it off', (
    tester,
  ) async {
    var now = DateTime(2027, 2, 8, 12);
    final season = SeasonClock(clock: () => now);
    await tester.pumpWidget(
      KabacaApp(
        repository: QuestionRepository(),
        stats: await StatsStore.open(),
        settings: await SettingsStore.open(),
        season: season,
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    SeasonLook look() =>
        SeasonLook.from(tester.element(find.byType(HomeScreen)));
    MascotLook worn() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(Mascot),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((p) => p.painter)
        .whereType<MascotPainter>()
        .first
        .look;
    expect(look(), SeasonLook.ramadan);
    expect(worn().hat, MascotHat.takke);
    expect(find.text(AppStrings.ramadanDay(1)), findsOneWidget);
    expect(find.byType(SeasonScene), findsOneWidget);

    now = DateTime(2027, 3, 10, 12);
    season.refresh();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(look(), SeasonLook.eid);
    expect(worn().outfit, MascotOutfit.festive);
    expect(find.text(AppStrings.eidDay(2)), findsOneWidget);

    now = DateTime(2027, 3, 12, 12);
    season.refresh();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(look(), SeasonLook.classic);
    expect(worn(), MascotLook.philosopher);
    expect(find.text(AppStrings.taglineHome), findsOneWidget);
    expect(find.byType(SeasonScene), findsNothing);
    season.dispose();
  });

  testWidgets('every look fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final look in const [SeasonLook.ramadan, SeasonLook.eid]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.light, look),
          home: HomeScreen(
            key: ValueKey(look),
            repository: QuestionRepository(),
            stats: await StatsStore.open(),
            settings: await SettingsStore.open(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(SeasonScene), findsOneWidget);
    }
  });

  testWidgets('opening the app in bayram gives the parts, once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    var now = DateTime(2027, 3, 8, 23);
    final season = SeasonClock(clock: () => now);
    final stats = await StatsStore.open();
    final settings = await SettingsStore.open();
    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeScreen(
            key: UniqueKey(),
            repository: QuestionRepository(),
            stats: stats,
            settings: settings,
            season: season,
            now: () => now,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    await open();
    expect(stats.eidVisited, isFalse);
    expect(stats.unlockedParts, isEmpty);

    now = DateTime(2027, 3, 9, 9);
    season.refresh();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(stats.unlockedParts, hasLength(4));
    expect(find.text(AppStrings.partsNew(4)), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open();
    expect(find.text(AppStrings.partsNew(4)), findsNothing);
    await tester.pumpWidget(const SizedBox());
    season.dispose();
  });

  testWidgets('Ramazan’s set is resumed, finished and opens a part', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final now = DateTime(2027, 2, 10, 12); // the third day
    final season = SeasonClock(clock: () => now);
    final stats = await StatsStore.open();
    for (final (day, n) in [(99, 5), (100, 5), (101, 4)]) {
      for (var i = 0; i < n; i++) {
        await stats.recordRamadanAnswer(day, points: 50, hit: i > 0);
      }
    }
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light, SeasonLook.ramadan),
        home: HomeScreen(
          repository: QuestionRepository(bundle: _RamadanBundle(days: 4)),
          stats: stats,
          settings: await SettingsStore.open(),
          season: season,
          now: () => now,
        ),
      ),
    );
    await settle();
    await tester.tap(find.text(AppStrings.ramadanSet));
    await settle();
    expect(find.text('Gün 3, soru 5?'), findsOneWidget);
    for (final key in ['8', '0']) {
      await tester.tap(find.text(key).last);
      await tester.pump();
    }
    await tester.tap(find.text(AppStrings.next));
    await settle();
    await tester.tap(find.text(AppStrings.lock));
    await settle();
    await tester.tap(find.text(AppStrings.finish));
    await settle();

    expect(stats.ramadanSets.keys, [99, 100, 101]);
    expect(stats.completedDays, isEmpty);
    expect(stats.answered, 1);
    expect(find.text(AppStrings.ramadanSetDone), findsOneWidget);
    expect(find.text(AppStrings.ramadanTomorrow), findsOneWidget);

    await tester.tap(find.text(AppStrings.backHome));
    await settle();
    expect(stats.unlockedParts, contains('hat_takke'));
    expect(find.text(AppStrings.partsNew(1)), findsOneWidget);
    await tester.tap(find.text(AppStrings.badgesClose));
    await settle();

    // Finished: the card shows the summary again, not the questions.
    await tester.tap(find.text(AppStrings.ramadanSet));
    await settle();
    expect(find.text(AppStrings.backHome), findsOneWidget);
    expect(stats.ramadanResults(101), hasLength(5));
    await tester.pumpWidget(const SizedBox());
    season.dispose();
  });

  testWidgets('no card without a set for the day', (tester) async {
    for (final (date, days) in [
      (DateTime(2027, 2, 10), 2), // the third day, two sets
      (DateTime(2027, 2, 7), 30),
      (DateTime(2027, 3, 9), 30),
    ]) {
      final season = SeasonClock(clock: () => date);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeScreen(
            key: UniqueKey(),
            repository: QuestionRepository(bundle: _RamadanBundle(days: days)),
            stats: await StatsStore.open(),
            settings: await SettingsStore.open(),
            season: season,
            now: () => date,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(AppStrings.ramadanSet), findsNothing, reason: '$date');
      await tester.pumpWidget(const SizedBox());
      season.dispose();
    }
  });
}

/// Ramazan sets of its own; everything else from the app's assets.
class _RamadanBundle extends CachingAssetBundle {
  _RamadanBundle({required this.days});

  final int days;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    if (key != QuestionRepository.ramadanAssetPath) {
      return rootBundle.loadString(key, cache: cache);
    }
    return Future.value(
      jsonEncode({
        'days': [
          for (var d = 1; d <= days; d++)
            [
              for (var q = 1; q <= 5; q++)
                {
                  'id': 'ram:$d$q',
                  'text': 'Gün $d, soru $q?',
                  'answer': 80,
                  'unit': 'ayet',
                  'kind': 'magnitude',
                  'category': 'islam',
                  'source': 'https://example.com',
                  'data_year': 2026,
                },
            ],
        ],
      }),
    );
  }
}
