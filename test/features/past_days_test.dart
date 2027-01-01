import 'package:aralik/core/daily.dart';
import 'package:aralik/core/scoring.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/answer_history.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/features/past/past_days_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers [n] questions of [day]'s set on the day itself.
Future<void> _onTime(StatsStore stats, int day, int n) async {
  for (var i = 0; i < n; i++) {
    await stats.recordAnswer(
      questionId: 'd$day-$i',
      category: QuestionCategory.geography,
      outcome: Outcome.hit,
      dailyDay: day,
      points: 60,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'tour_home_seen': true,
      'tour_guess_seen': true,
      'tour_range_seen': true,
    });
  });

  test('a late set goes on from its day and earns no day', () async {
    final stats = await StatsStore.open();
    await _onTime(stats, 0, 5);
    await _onTime(stats, 1, 3);
    await _onTime(stats, 2, 5);
    expect(stats.unplayedDays(4), [3, 1]);
    expect(stats.playedLate(1), isFalse);

    for (var i = 0; i < 3; i++) {
      await stats.recordPastAnswer(1, points: 90, hit: true); // one too many
    }
    expect(stats.pastResults(1).map((r) => r.points), [60, 60, 60, 90, 90]);
    expect(stats.dailyResults(1), hasLength(3));
    expect(stats.unplayedDays(4), [3]);

    final again = await StatsStore.open();
    expect(again.playedLate(1), isTrue);
    expect(again.completedDays, {0, 2});
    expect(again.streak(3), 1);
    final record = again.playerRecord(mascotDesigned: false);
    expect(record.longestStreak, 1);
    expect(record.dayResults.keys, [0, 2]);

    // A day finished in time stays as it is.
    await again.recordPastAnswer(0, points: 100, hit: true);
    expect(again.playedLate(0), isFalse);
  });

  final now = DateTime(2026, 11, 4, 12); // day 3
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      // The bank is parsed on another isolate.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> home(WidgetTester tester, StatsStore stats) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeScreen(
          repository: QuestionRepository(),
          stats: stats,
          settings: await SettingsStore.open(),
          now: () => now,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('finishes a missed day from the calendar', (tester) async {
    final stats = await StatsStore.open();
    await _onTime(stats, 0, 5);
    await _onTime(stats, 2, 4);
    await _onTime(stats, 3, 5);
    await home(tester, stats);

    await tester.tap(find.text(AppStrings.pastDaysLeft(2)));
    await settle(tester);
    expect(find.byType(PastDaysScreen), findsOneWidget);
    expect(find.text('4/5'), findsOneWidget);
    await tester.tap(find.text(AppStrings.pastContinue(dateOfDay(2))));
    await settle(tester);
    await tester.tap(find.text('7').last);
    await tester.pump();
    await tester.tap(find.text(AppStrings.next));
    await settle(tester);
    await tester.tap(find.text(AppStrings.lock));
    await settle(tester);
    await tester.tap(find.text(AppStrings.finish));
    await settle(tester);

    expect(find.text(AppStrings.pastSummary(dateOfDay(2))), findsOneWidget);
    expect(find.text(AppStrings.comeBackTomorrow), findsNothing);
    expect(stats.pastResults(2), hasLength(5));
    expect(stats.completedDays, {0, 3});
    expect(stats.streak(3), 1);
    expect(stats.history.single.mode, AnswerMode.past);

    await tester.tap(find.widgetWithText(TextButton, AppStrings.pastDays));
    await settle(tester);
    expect(find.text(AppStrings.pastDaysLeft(1)), findsOneWidget);
    expect(find.text(AppStrings.pastPlay(dateOfDay(1))), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('today cannot be played after its set was played late', (
    tester,
  ) async {
    final stats = await StatsStore.open();
    await _onTime(stats, 2, 5);
    await stats.recordPastAnswer(3, points: 90, hit: true); // phone's date
    await home(tester, stats);
    expect(find.text(AppStrings.todayPlayedBefore), findsOneWidget);
    expect(find.text(AppStrings.playToday), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing to offer before today is done or without a miss', (
    tester,
  ) async {
    final stats = await StatsStore.open();
    await home(tester, stats);
    expect(find.text(AppStrings.pastDaysLeft(3)), findsNothing);
    for (var d = 0; d < 4; d++) {
      await _onTime(stats, d, 5);
    }
    await settle(tester);
    expect(find.text(AppStrings.todayDone), findsOneWidget);
    expect(find.byIcon(Icons.calendar_month_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the calendar fits a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final stats = await StatsStore.open();
    await _onTime(stats, 60, 5);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PastDaysScreen(
          stats: stats,
          today: 62,
          open: stats.unplayedDays,
          onPlay: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
