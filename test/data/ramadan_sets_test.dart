import 'dart:io';

import 'package:aralik/core/answer_scale.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shipped Ramazan sets are valid and stay out of the bank', () {
    final sets = parseRamadanSets(
      File(QuestionRepository.ramadanAssetPath).readAsStringSync(),
    );
    final bank = parseQuestions(
      File(QuestionRepository.questionsAssetPath).readAsStringSync(),
    ).map((q) => q.text).toSet();
    expect(sets, hasLength(29));
    final ids = <String>{};
    for (final q in sets.expand((s) => s)) {
      expect(q.category, QuestionCategory.islam);
      expect(q.id, startsWith('ram:'));
      expect(ids.add(q.id), isTrue, reason: q.id);
      expect(bank, isNot(contains(q.text)));
      final scale = refinedScaleOf(q);
      if (q.scale!.half case final half?) {
        expect(
          q.kind == QuestionKind.year ? scale.maxYearHalf : scale.linearHalf,
          half,
        );
      } else {
        expect(scale.maxFactor, q.scale!.factor);
      }
    }
  });

  test('a day short of five questions is refused', () {
    expect(() => parseRamadanSets('{"days": [[]]}'), throwsFormatException);
    expect(() => parseRamadanSets('[]'), throwsFormatException);
  });
}
