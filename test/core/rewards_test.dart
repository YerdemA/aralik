import 'package:aralik/core/rewards.dart';
import 'package:aralik/data/question.dart';
import 'package:flutter_test/flutter_test.dart';

Question q(num answer, {QuestionKind kind = QuestionKind.magnitude}) =>
    Question(
      id: 'q',
      text: 'Soru',
      answer: answer,
      unit: kind == QuestionKind.year ? '' : 'm',
      kind: kind,
      category: QuestionCategory.geography,
      source: 'https://example.org',
      dataYear: 2026,
    );

void main() {
  // Day 0 is 1 November 2026; day 30 is 1 December.
  group('streakSaveDay', () {
    test('saves a missed yesterday after a streak', () {
      expect(streakSaveDay(completed: {40, 41, 42}, saved: {}, today: 44), 43);
    });

    test('nothing to save when yesterday was played or saved', () {
      expect(streakSaveDay(completed: {42, 43}, saved: {}, today: 44), isNull);
      expect(
        streakSaveDay(completed: {41, 42}, saved: {43}, today: 44),
        isNull,
      );
    });

    test('a one-day streak or a gap of two days is not saved', () {
      expect(streakSaveDay(completed: {42}, saved: {}, today: 44), isNull);
      expect(streakSaveDay(completed: {40, 41}, saved: {}, today: 44), isNull);
    });

    test('earlier saved days count in the streak', () {
      expect(streakSaveDay(completed: {40, 42}, saved: {41}, today: 44), 43);
    });

    test('at most two saves in a calendar month', () {
      // Days 31 and 35 are in December, like day 44.
      expect(
        streakSaveDay(completed: {40, 41, 42}, saved: {31, 35}, today: 44),
        isNull,
      );
      // Days 20 and 25 are in November: December still has both.
      expect(
        streakSaveDay(completed: {40, 41, 42}, saved: {20, 25}, today: 44),
        43,
      );
    });
  });

  test('savesInMonth counts the calendar month of today', () {
    expect(savesInMonth({29, 30, 31}, 31), 2);
    expect(savesInMonth({29, 30, 31}, 29), 1);
  });

  group('answerHint', () {
    test('digits of a magnitude', () {
      expect(answerHint(q(5137)), 'Cevap 4 basamaklı bir sayı.');
      expect(answerHint(q(62.6)), 'Cevabın tam kısmı 2 basamaklı.');
      expect(answerHint(q(0.36)), "Cevap 1'den küçük.");
    });

    test('the hundred years of a year', () {
      expect(
        answerHint(q(1863, kind: QuestionKind.year)),
        'Cevap 1800 ile 1899 arasında bir yıl.',
      );
      expect(
        answerHint(q(2001, kind: QuestionKind.year)),
        'Cevap 2000 ile 2099 arasında bir yıl.',
      );
      expect(
        answerHint(q(64, kind: QuestionKind.year)),
        'Cevap 100 yılından önce.',
      );
    });
  });
}
