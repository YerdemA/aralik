import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/scoring.dart';
import 'package:aralik/core/season.dart';
import 'package:aralik/core/stats.dart';
import 'package:aralik/data/question.dart';
import 'package:flutter_test/flutter_test.dart';

AnswerRecord _a(
  Outcome outcome, {
  int points = 60,
  QuestionCategory category = QuestionCategory.sports,
}) => (category: category, points: points, outcome: outcome);

List<QuestionResult> _day(int points, {bool hit = true}) => [
  for (var i = 0; i < 5; i++) (points: points ~/ 5, hit: hit),
];

Set<String> _ids(PlayerRecord r) => {for (final a in newlyReached(r, {})) a.id};

void main() {
  test('ids are unique, every bank category has a badge', () {
    expect(
      achievements.map((a) => a.id).toSet(),
      hasLength(achievements.length),
    );
    expect(
      achievements.map((a) => a.title).toSet(),
      hasLength(achievements.length),
    );
    for (final c in QuestionCategory.values) {
      const notInBank = {
        QuestionCategory.islam,
        QuestionCategory.math,
        QuestionCategory.other,
      };
      if (notInBank.contains(c)) continue;
      expect(achievements.any((a) => a.id == 'category_${c.name}'), isTrue);
    }
    for (final g in AchievementGroup.values) {
      expect(achievements.where((a) => a.group == g), isNotEmpty);
    }
  });

  test('a new player has none; earned ones are not given again', () {
    expect(_ids(const PlayerRecord()), isEmpty);
    const r = PlayerRecord(longestStreak: 7);
    expect(_ids(r), {'streak_3', 'streak_7'});
    expect(newlyReached(r, {'streak_3'}).single.id, 'streak_7');
  });

  test('days: best, perfect, comeback, hours and weekends', () {
    // Day 6 is Saturday 7 November 2026.
    final r = PlayerRecord(
      completedDays: const {5, 6, 7},
      dayResults: {5: _day(100, hit: false), 6: _day(400), 7: _day(300)},
      dayFinishHours: const {5: 6, 6: 1, 7: 12},
    );
    expect(_ids(r), {
      'days_1',
      'best_300',
      'best_400',
      'perfect_1',
      'comeback',
      'weekend_1',
    });
    int value(String id) =>
        achievements.firstWhere((a) => a.id == id).valueOf(r);
    expect(value('early_5'), 1);
    expect(value('night_5'), 1);
    expect(value('perfect_5'), 2);
  });

  test('aim: runs, bull’s eyes and calibration', () {
    final log = [
      for (var i = 0; i < 50; i++)
        _a(
          i % 10 == 9 ? Outcome.tooLow : Outcome.hit,
          points: i == 0 ? 95 : 60,
        ),
    ];
    final ids = _ids(PlayerRecord(log: log));
    expect(ids, containsAll(['bullseye_1', 'calibrated', 'calibrated_exact']));
    expect(ids, isNot(contains('run_10'))); // nine in a row at most
    expect(ids, contains('category_sports'));
    final allHits = [for (var i = 0; i < 50; i++) _a(Outcome.hit)];
    final sure = _ids(PlayerRecord(log: allHits));
    expect(sure, containsAll(['run_10', 'run_20']));
    expect(sure, isNot(contains('calibrated')));
  });

  test('event badges name their event and follow its own sets', () {
    for (final a in achievements) {
      expect(a.group == AchievementGroup.event, a.season != Season.none);
    }
    expect(
      _ids(
        PlayerRecord(
          completedDays: {for (var d = 99; d < 109; d++) d, 128, 129},
          ramadanSets: {for (var d = 99; d < 114; d++) d: _day(300)},
          eidDays: const {128, 129, 130},
        ),
      ).where((id) => id.startsWith('ramadan') || id.startsWith('eid')),
      {'ramadan_1', 'ramadan_15', 'ramadan_both_10', 'ramadan_hits_75'},
    );
    expect(
      _ids(
        const PlayerRecord(
          completedDays: {128, 129, 130},
          eidDays: {128, 129, 130},
          kadirSet: true,
        ),
      ),
      containsAll(['eid_3', 'ramadan_kadir']),
    );
  });
}
