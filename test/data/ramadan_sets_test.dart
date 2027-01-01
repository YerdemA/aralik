import 'dart:io';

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
    final ids = <String>{};
    for (final q in sets.expand((s) => s)) {
      expect(q.category, QuestionCategory.islam);
      expect(q.id, startsWith('ram:'));
      expect(ids.add(q.id), isTrue, reason: q.id);
      expect(bank, isNot(contains(q.text)));
    }
  });

  test('a day short of five questions is refused', () {
    expect(() => parseRamadanSets('{"days": [[]]}'), throwsFormatException);
    expect(() => parseRamadanSets('[]'), throwsFormatException);
  });
}
