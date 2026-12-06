import 'package:aralik/core/math/applied.dart';
import 'package:aralik/core/math/math_problem.dart';
import 'package:aralik/core/math/math_terms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('word problem helpers: known values', () {
    expect(arrangements('KABACA'), 120); // 6! ÷ 3!
    expect(arrangements('MATEMATİK'), 45360); // 9! ÷ (2! 2! 2!)
    expect(arrangements('ABRAKADABRA'), 83160);
    expect(harmonic(1), 1);
    expect(harmonic(4), closeTo(25 / 12, 1e-12));
    expect(clockAngle(3, 0), 90);
    expect(clockAngle(3, 30), 75);
    expect(clockAngle(12, 0), 0);
    expect(clockAngle(9, 0), 90); // the smaller one, not 270
  });

  test('every word to rearrange has a letter twice or is long enough', () {
    for (final w in arrangementWords) {
      expect(arrangements(w), inInclusiveRange(60, 1e9), reason: w);
    }
  });

  test('the word problems are new topics, half basic, some further on', () {
    const keys = ['hareket', 'havuz', 'saat', 'dizilim', 'fizik', 'beklenen'];
    for (final k in keys) {
      expect(MathTopic.byKey(k), isNotNull, reason: k);
    }
    expect(MathTopic.physics.tier, MathTier.advanced);
    expect(MathTopic.motion.tier, MathTier.basic);
    expect(mathTopicsVersion, 2);
  });

  group('terms under a question', () {
    List<String> termsOf(MathTopic topic, int level, int seed) => [
      for (final t in mathTermsOf(generateMath(topic, level, seed).text))
        t.term,
    ];

    test('half-life and compound interest are explained', () {
      expect(termsOf(MathTopic.exponential, 2, 1), ['Yarı ömür']);
      expect(termsOf(MathTopic.compound, 1, 1), ['Bileşik faiz']);
      expect(termsOf(MathTopic.compound, 3, 1), ['Bileşik faiz']);
    });

    test('other jargon too, plain questions get nothing', () {
      expect(termsOf(MathTopic.matrix, 1, 1), ['Determinant']);
      expect(termsOf(MathTopic.numberTheory, 1, 1), ['EKOK']);
      expect(termsOf(MathTopic.numberTheory, 3, 1), ['Aralarında asal']);
      expect(termsOf(MathTopic.primes, 1, 1), ['Asal sayı']);
      expect(termsOf(MathTopic.complex, 1, 1), ['|z|']);
      expect(termsOf(MathTopic.statistics, 3, 1), [
        'Standart sapma',
        'Normal dağılım',
      ]);
      expect(termsOf(MathTopic.physics, 2, 1), ['Kinetik enerji']);
      expect(termsOf(MathTopic.physics, 3, 1), ['Sarkaç', 'g']);
      expect(termsOf(MathTopic.expected, 3, 1), ['Ortalama (beklenen değer)']);
      expect(termsOf(MathTopic.multiply, 2, 1), isEmpty);
      expect(termsOf(MathTopic.motion, 3, 1), isEmpty);
      expect(termsOf(MathTopic.statistics, 1, 1), isEmpty);
    });
  });
}
