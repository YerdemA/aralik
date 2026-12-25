import 'package:aralik/core/math/math_problem.dart';
import 'package:aralik/core/math/math_question.dart';
import 'package:aralik/data/answer_history.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _q = Question(
  id: 'q0001',
  text: 'Kaç?',
  answer: 1863,
  unit: '',
  kind: QuestionKind.year,
  category: QuestionCategory.turkey,
  source: 'https://example.org',
  dataYear: 2026,
);

HistoryEntry _entry(Question q, {int? low, int? high, int n = 0}) =>
    HistoryEntry.of(
      q,
      mode: AnswerMode.duel,
      at: DateTime(2026, 12, 25, 10, 0, n),
      points: 40,
      guess: low,
      low: low,
      high: high,
    );

void main() {
  test('a bank answer is kept by id and survives a round trip', () {
    final e = HistoryEntry.decode(_entry(_q, low: 1850, high: 1870).encode())!;
    expect(e.hit, isTrue);
    expect((e.guess, e.low, e.high, e.points), (1850, 1850, 1870, 40));
    expect(e.mode, AnswerMode.duel);
    expect(e.generated, isNull);
    expect(e.question({'q0001': _q}), _q);
    expect(e.question({}), isNull);
    expect(HistoryEntry.decode('rubbish'), isNull);
  });

  test('a timeout has no interval', () {
    final e = HistoryEntry.decode(_entry(_q).encode())!;
    expect(e.hit, isFalse);
    expect(e.low, isNull);
  });

  test('every generated math question comes back whole', () {
    for (var seed = 0; seed < 40; seed++) {
      for (final p in mathRound(seed)) {
        final q = mathQuestion(p);
        final e = HistoryEntry.decode(_entry(q, low: 1, high: 2).encode());
        expect(e, isNotNull, reason: q.id);
        final back = e!.question(const {})!;
        expect(
          (back.text, back.answer, back.funFact),
          (q.text, q.answer, q.funFact),
        );
      }
    }
  });

  test('the store keeps the latest answers, badges and match counts', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = await StatsStore.open();
    for (var n = 0; n < answerHistoryLimit + 5; n++) {
      await stats.addHistory(_entry(_q, n: n));
    }
    await stats.recordDuel(won: true, math: true);
    await stats.recordDuel(won: false, math: false);
    await stats.recordTournament(won: true);
    final again = await StatsStore.open();
    expect(again.history, hasLength(answerHistoryLimit));
    expect(again.history.first.at, DateTime(2026, 12, 25, 10, 0, 5));
    final record = again.playerRecord(mascotDesigned: true);
    expect(
      (record.duelsPlayed, record.duelsWon, record.mathDuelsWon),
      (2, 1, 1),
    );
    final fresh = await again.earnBadges(record);
    expect(fresh.map((a) => a.id), [
      'duel_first',
      'duel_won_1',
      'cup_first',
      'cup_won_1',
      'mascot',
    ]);
    expect(await again.earnBadges(record), isEmpty);
  });

  test('the shield is spent once and keeps the streak', () async {
    SharedPreferences.setMockInitialValues({
      'completed_days': [for (var d = 1; d <= 7; d++) '$d'],
    });
    final stats = await StatsStore.open();
    expect(await stats.useStreakShield(8), isFalse);
    expect(await stats.useStreakShield(9), isTrue);
    expect(await stats.useStreakShield(9), isFalse);
    expect(stats.streak(9), 8);
    expect(stats.streakShield(9), (played: 7, earned: true, used: true));
  });
}
