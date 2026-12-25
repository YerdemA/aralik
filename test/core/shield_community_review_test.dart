import 'package:aralik/core/community.dart';
import 'package:aralik/core/review_policy.dart';
import 'package:aralik/core/rewards.dart';
import 'package:flutter_test/flutter_test.dart';

Set<int> _days(int from, int to) => {for (var d = from; d <= to; d++) d};

void main() {
  group('the streak shield', () {
    int? day(
      Set<int> done,
      int today, {
      Set<int> saved = const {},
      Set<int> shielded = const {},
    }) => shieldDay(
      completed: done,
      saved: saved,
      shielded: shielded,
      today: today,
    );

    test('covers a missed yesterday after seven played days', () {
      expect(day(_days(1, 7), 9), 8);
      expect(day(_days(1, 6), 8), isNull); // six are not enough
      expect(day(_days(1, 7), 8), isNull); // nothing missed yet
      expect(day(_days(1, 7), 10), isNull); // two missed days
    });

    test('days an ad saved keep the streak but do not count as played', () {
      expect(day({1, 2, 3, 5, 6, 7}, 9, saved: {4}), isNull);
      expect(day({1, 2, 3, 5, 6, 7, 8}, 10, saved: {4}), 9);
    });

    test('is earned once per streak, again in a new one', () {
      final done = {..._days(1, 7), ..._days(9, 30)};
      expect(day(done, 32, shielded: {8}), isNull);
      expect(day({...done, ..._days(40, 46)}, 48, shielded: {8}), 47);
      final s = streakShield(
        completed: done,
        saved: {},
        shielded: {8},
        last: 30,
      );
      expect(s, (played: 29, earned: true, used: true));
    });
  });

  group('everyone’s results', () {
    final c = DayCommunity.fromJson({
      'day': 3,
      'players': 10,
      'scores': [
        [100, 4],
        [200, 5],
        [300, 1],
      ],
      'questions': [80, 40, 90, 40, 60],
    })!;

    test('better than, with and without the own score among them', () {
      expect(c.betterThan(300, counted: true), 100);
      expect(c.betterThan(200, counted: true), 44); // 4 of 9
      expect(c.betterThan(250, counted: false), 90);
      expect(c.betterThan(100, counted: true), 0);
      expect(c.hardest, (index: 1, percent: 40));
    });

    test('too few players or an unknown reply shows nothing', () {
      expect(
        DayCommunity.fromJson({
          'players': 2,
          'scores': null,
          'questions': null,
        }),
        isNull,
      );
      expect(DayCommunity.fromJson('x'), isNull);
      expect(
        DayCommunity.fromJson({
          'players': 2,
          'scores': [
            ['a', 1],
          ],
        }),
        isNull,
      );
    });
  });

  test('a rating is asked for rarely, after a good set', () {
    bool ask({int days = 3, int points = 300, int? last}) => shouldAskReview(
      completedDays: days,
      points: points,
      today: 200,
      lastAsked: last,
    );
    expect(ask(), isTrue);
    expect(ask(days: 2), isFalse);
    expect(ask(points: 200), isFalse);
    expect(ask(last: 100), isFalse);
    expect(ask(last: 80), isTrue);
  });
}
