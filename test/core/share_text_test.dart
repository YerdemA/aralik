import 'package:aralik/core/daily.dart';
import 'package:aralik/core/interval.dart';
import 'package:aralik/core/number_format.dart';
import 'package:aralik/core/share_text.dart';
import 'package:aralik/widgets/calibration_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shareText', () {
    test('matches the Wordle-style card', () {
      expect(
        shareText(
          dayIndex: 41,
          results: [
            (points: 93, hit: true),
            (points: 75, hit: true),
            (points: 40, hit: true),
            (points: -20, hit: false),
            (points: 72, hit: true),
          ],
        ),
        'Kabaca · 12 Aralık · 260/500\n🟩🟩🟨⬛🟩\nhttps://kabaca.app',
      );
    });

    test('a free round: no day, out of its own questions', () {
      expect(
        shareText(
          results: [
            (points: 93, hit: true),
            (points: -20, hit: false),
            (points: 72, hit: true),
          ],
        ),
        'Kabaca · Serbest tur · 145/300\n🟩⬛🟩\nhttps://kabaca.app',
      );
    });

    test('a near miss shows as a miss', () {
      expect(
        shareText(
          dayIndex: 0,
          results: [
            (points: 100, hit: true),
            (points: 85, hit: false),
            (points: 0, hit: false),
            (points: 0, hit: false),
            (points: 10, hit: true),
          ],
        ),
        'Kabaca · 1 Kasım · 195/500\n🟩⬛⬛⬛🟨\nhttps://kabaca.app',
      );
    });

    test('the caption beside the image repeats nothing it shows', () {
      for (final caption in [
        shareCaption(dayIndex: 41),
        shareCaption(),
        shareCaption(math: true),
      ]) {
        expect(caption, endsWith('\nhttps://kabaca.app'));
        expect(caption, isNot(matches(RegExp(r'\d{2,}|🟩|Kasım|Aralık'))));
        expect(caption.split('\n'), hasLength(2));
      }
    });

    test('dates the closed-test days before the epoch too', () {
      expect(
        shareText(
          dayIndex: -3,
          results: [for (var i = 0; i < 5; i++) (points: 0, hit: false)],
        ),
        startsWith('Kabaca · 29 Ekim · 0/500'),
      );
    });
  });

  group('currentStreak', () {
    test('counts back from today', () {
      expect(currentStreak({3, 4, 5}, 5), 3);
    });

    test('stays alive until today is played', () {
      expect(currentStreak({3, 4}, 5), 2);
    });

    test('breaks on a missed day', () {
      expect(currentStreak({1, 2, 4}, 5), 1);
      expect(currentStreak({1, 2}, 5), 0);
      expect(currentStreak({}, 5), 0);
    });

    test('works before the epoch', () {
      expect(currentStreak({-2, -1}, -1), 2);
    });
  });

  test('formatPercent', () {
    expect(formatPercent(0.8), '%80');
    expect(formatPercent(0.625), '%63');
    expect(formatPercent(1), '%100');
    expect(formatPercent(0), '%0');
  });

  group('calibrationSummary', () {
    test('asks for more games first', () {
      expect(calibrationSummary(3, 3), contains('Birkaç gün oyna'));
    });

    test('shows the rate with feedback', () {
      expect(calibrationSummary(62, 100), '%62 · Aralıkların fazla dar.');
      expect(calibrationSummary(10, 10), '%100 · Daha cesur ol.');
      expect(calibrationSummary(9, 10), '%90 · Harika, tam kıvamında.');
    });
  });

  group('barPositions', () {
    test('keeps everything inside the bar', () {
      for (final (low, high, answer) in [
        (4500, 5500, 5137),
        (100, 200, 5000),
        (5000, 9000, 10),
        (7, 7, 7),
      ]) {
        final p = barPositions(
          isYear: false,
          low: low,
          high: high,
          answer: answer,
        );
        for (final v in [p.low, p.high, p.answer]) {
          expect(v, inInclusiveRange(0, 1), reason: '$low $high $answer');
        }
        expect(p.low, lessThanOrEqualTo(p.high));
      }
    });

    test('puts a hit inside the band and a miss outside', () {
      final hit = barPositions(
        isYear: true,
        low: 1915,
        high: 1925,
        answer: 1923,
      );
      expect(hit.answer, inInclusiveRange(hit.low, hit.high));
      final miss = barPositions(
        isYear: true,
        low: 1900,
        high: 1910,
        answer: 1923,
      );
      expect(miss.answer, greaterThan(miss.high));
    });

    test('uses a log axis for magnitudes', () {
      // ×10 on each side of 1.000 → the guess sits in the middle.
      final p = barPositions(
        isYear: false,
        low: 100,
        high: 10000,
        answer: 1000,
      );
      expect(p.answer, closeTo((p.low + p.high) / 2, 1e-9));
    });
  });

  test('questionsPerDay matches the 5-square card', () {
    expect(questionsPerDay, 5);
  });
}
