import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/scoring.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _geo = QuestionCategory.geography;

Outcome _outcome(bool hit) => hit ? Outcome.hit : Outcome.tooHigh;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('starts empty', () async {
    final stats = await StatsStore.open();
    expect(stats.seenIds, isEmpty);
    expect(stats.answered, 0);
    expect(stats.hits, 0);
  });

  test('records answers and persists them', () async {
    final stats = await StatsStore.open();
    await stats.recordAnswer(
      questionId: 'q0001',
      category: _geo,
      outcome: Outcome.hit,
    );
    await stats.recordAnswer(
      questionId: 'dist:Q1:Q2',
      category: _geo,
      outcome: Outcome.tooLow,
    );
    expect(stats.seenIds, {'q0001', 'dist:Q1:Q2'});
    expect(stats.answered, 2);
    expect(stats.hits, 1);

    final reopened = await StatsStore.open();
    expect(reopened.seenIds, {'q0001', 'dist:Q1:Q2'});
    expect(reopened.answered, 2);
    expect(reopened.hits, 1);
  });

  test('notifies listeners', () async {
    final stats = await StatsStore.open();
    var calls = 0;
    stats.addListener(() => calls++);
    await stats.recordAnswer(
      questionId: 'q1',
      category: _geo,
      outcome: Outcome.hit,
    );
    expect(calls, 1);
  });

  test('tracks daily progress, completion and streak', () async {
    final stats = await StatsStore.open();
    for (var i = 0; i < 4; i++) {
      await stats.recordAnswer(
        questionId: 'q$i',
        category: _geo,
        outcome: _outcome(true),
        dailyDay: 7,
        points: 50 + i,
      );
    }
    expect(stats.dailyResults(7).map((r) => r.points), [50, 51, 52, 53]);
    expect(stats.isDayComplete(7), isFalse);
    expect(stats.streak(7), 0);

    await stats.recordAnswer(
      questionId: 'q4',
      category: _geo,
      outcome: _outcome(false),
      dailyDay: 7,
      points: 0,
    );
    expect(stats.isDayComplete(7), isTrue);
    expect(stats.streak(7), 1);
    expect(stats.streak(8), 1); // alive until day 8 is over
    expect(stats.lastCompletedDay(8), 7);
    expect(stats.lastCompletedDay(6), isNull);

    final reopened = await StatsStore.open();
    expect(reopened.dailyResults(7), [
      (points: 50, hit: true),
      (points: 51, hit: true),
      (points: 52, hit: true),
      (points: 53, hit: true),
      (points: 0, hit: false),
    ]);
    expect(reopened.completedDays, {7});
    expect(reopened.answered, 5);
    expect(reopened.hits, 4);
  });

  test('free-play answers do not touch daily progress', () async {
    final stats = await StatsStore.open();
    await stats.recordAnswer(
      questionId: 'dist:Q1:Q2',
      category: _geo,
      outcome: Outcome.hit,
    );
    expect(stats.completedDays, isEmpty);
    expect(stats.dailyResults(0), isEmpty);
  });

  test('seenIds is read-only', () async {
    final stats = await StatsStore.open();
    expect(() => stats.seenIds.add('x'), throwsUnsupportedError);
  });

  test('keeps an answer log across launches', () async {
    final stats = await StatsStore.open();
    await stats.recordAnswer(
      questionId: 'q1',
      category: QuestionCategory.history,
      outcome: Outcome.tooLow,
      points: -40,
    );
    await stats.recordAnswer(
      questionId: 'q2',
      category: QuestionCategory.sports,
      outcome: Outcome.hit,
      points: 85,
    );
    final expected = [
      (
        category: QuestionCategory.history,
        points: -40,
        outcome: Outcome.tooLow,
      ),
      (category: QuestionCategory.sports, points: 85, outcome: Outcome.hit),
    ];
    expect(stats.answerLog, expected);
    expect((await StatsStore.open()).answerLog, expected);
  });

  test('skips log entries it cannot read', () async {
    SharedPreferences.setMockInitialValues({
      'answer_log': ['geography:85:h', 'nope', 'music:10:h', 'tarih:x:h'],
    });
    final stats = await StatsStore.open();
    expect(stats.answerLog, [
      (category: QuestionCategory.geography, points: 85, outcome: Outcome.hit),
    ]);
  });

  test(
    'a timeout without a guess counts for the day, not calibration',
    () async {
      final stats = await StatsStore.open();
      await stats.recordAnswer(
        questionId: 'q1',
        category: _geo,
        outcome: null,
        dailyDay: 3,
        points: minPointsPerQuestion,
      );
      expect(stats.seenIds, {'q1'});
      expect(stats.answered, 0);
      expect(stats.hits, 0);
      expect(stats.answerLog, isEmpty);
      expect(stats.dailyResults(3), [
        (points: minPointsPerQuestion, hit: false),
      ]);
      expect((await StatsStore.open()).answered, 0);
    },
  );

  test('a daily question keeps its first start time', () async {
    final stats = await StatsStore.open();
    final first = DateTime(2026, 11, 4, 9);
    final later = first.add(const Duration(minutes: 2));
    expect(stats.startDailyQuestion(3, 0, first), first);
    expect(stats.startDailyQuestion(3, 0, later), first);
    expect((await StatsStore.open()).startDailyQuestion(3, 0, later), first);
    // The next question starts its own clock.
    expect(stats.startDailyQuestion(3, 1, later), later);
    // Other days are independent.
    expect(stats.startDailyQuestion(4, 0, later), later);
  });

  test('math answers count apart and are not marked as seen', () async {
    final stats = await StatsStore.open();
    await stats.recordMathAnswer(hit: true);
    await stats.recordMathAnswer(hit: false);
    expect((stats.mathHits, stats.mathAnswered), (1, 2));
    expect((stats.hits, stats.answered), (0, 0));
    expect(stats.seenIds, isEmpty);
    final again = await StatsStore.open();
    expect((again.mathHits, again.mathAnswered), (1, 2));
  });

  test('a hinted daily answer scores but is not calibrated', () async {
    final stats = await StatsStore.open();
    expect(stats.hintAvailable(40), isFalse);
    await stats.grantHint(40);
    expect(stats.hintAvailable(40), isTrue);
    expect(stats.hintAvailable(41), isFalse);
    await stats.useHint(40, 'q0001');
    expect(stats.hintAvailable(40), isFalse);
    expect(stats.hintedQuestion(40), 'q0001');
    await stats.recordAnswer(
      questionId: 'q0001',
      category: _geo,
      outcome: Outcome.hit,
      dailyDay: 40,
      points: 80,
      calibrated: false,
    );
    expect(stats.answered, 0);
    expect(stats.answerLog, isEmpty);
    expect(stats.dailyResults(40), [(points: 80, hit: true)]);
    expect(stats.seenIds, {'q0001'});
  });

  test('a saved day keeps the streak', () async {
    SharedPreferences.setMockInitialValues({
      'completed_days': ['40', '41', '42'],
    });
    final stats = await StatsStore.open();
    expect(stats.streak(44), 0);
    expect(stats.streakSaveDay(44), 43);
    await stats.saveStreakDay(43);
    expect(stats.streak(44), 4);
    expect(stats.streakSaveDay(44), isNull);
    expect(stats.completedDays, {40, 41, 42});
    expect((await StatsStore.open()).savedDays, {43});
  });

  test('Ramazan sets are kept apart from the daily ones', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await StatsStore.open();
    for (var i = 0; i < 4; i++) {
      await store.recordRamadanAnswer(99, points: 80, hit: true);
    }
    expect(store.ramadanSets, isEmpty);
    await store.recordRamadanAnswer(99, points: 0, hit: false);
    await store.recordRamadanAnswer(99, points: 100, hit: true); // a sixth
    await store.markEidVisited(128);

    final again = await StatsStore.open();
    expect(again.ramadanSets.keys, [99]);
    expect(again.ramadanSets[99], hasLength(5));
    expect(again.ramadanSets[99]!.last, (points: 0, hit: false));
    expect(again.eidVisited, isTrue);
    expect(again.completedDays, isEmpty);
    expect(again.answered, 0);
  });

  test(
    'Kadir Gecesi counts when its set is finished; eid days add up',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = await StatsStore.open();
      PlayerRecord record() => store.playerRecord(mascotDesigned: false);
      for (var i = 0; i < 5; i++) {
        expect(record().kadirSet, isFalse);
        await store.recordRamadanAnswer(
          124,
          ramadanDay: 26,
          points: 60,
          hit: true,
        );
      }
      expect(record().kadirSet, isTrue);
      await store.markEidVisited(128);
      await store.markEidVisited(128);
      await store.markEidVisited(129);
      expect(record().eidDays, {128, 129});
    },
  );
}
