import 'dart:math' as math;

import 'package:aralik/core/free_play.dart';
import 'package:aralik/data/question.dart';
import 'package:flutter_test/flutter_test.dart';

Question question(String id) => Question(
  id: id,
  text: '$id?',
  answer: 1,
  unit: 'km',
  kind: QuestionKind.magnitude,
  category: QuestionCategory.geography,
  source: 'https://example.org/$id',
  dataYear: 2026,
);

/// A generator with endless questions `<prefix>0`, `<prefix>1`, …
QuestionGenerator endless(String prefix) {
  var n = 0;
  return (rng, accept) {
    for (var tries = 0; tries < 100; tries++) {
      final q = question('$prefix${n++}');
      if (accept(q)) return q;
    }
    return null;
  };
}

QuestionGenerator empty() =>
    (rng, accept) => null;

List<Question> bank(int n) => [for (var i = 0; i < n; i++) question('q$i')];

void main() {
  int generatedIn(List<Question> round) =>
      round.where((q) => !q.id.startsWith('q')).length;

  test('a full round without repeats or seen questions', () {
    final seen = {'q0', 'q1', 'q2', 'dist:0'};
    for (var seed = 0; seed < 30; seed++) {
      final round = buildFreeRound(
        bankPool: bank(10),
        generators: [endless('dist:')],
        seen: seen,
        rng: math.Random(seed),
      );
      final ids = round.map((q) => q.id).toList();
      expect(ids, hasLength(5));
      expect(ids.toSet(), hasLength(5));
      expect(ids.where(seen.contains), isEmpty);
    }
  });

  test('at most one question per generator', () {
    for (var seed = 0; seed < 30; seed++) {
      final round = buildFreeRound(
        bankPool: bank(50),
        generators: [endless('dist:')],
        seen: const {},
        rng: math.Random(seed),
      );
      expect(round.where((q) => q.id.startsWith('dist:')), hasLength(1));
      expect(round, hasLength(5));
    }
  });

  test('one or two generated questions in total, each kind in turn', () {
    const rounds = 600;
    final counts = <int, int>{}, kinds = <String, int>{};
    for (var seed = 0; seed < rounds; seed++) {
      final round = buildFreeRound(
        bankPool: bank(50),
        generators: [endless('a:'), endless('b:'), endless('c:')],
        seen: const {},
        rng: math.Random(seed),
      );
      expect(round, hasLength(5));
      final n = generatedIn(round);
      counts[n] = (counts[n] ?? 0) + 1;
      for (final q in round.where((q) => !q.id.startsWith('q'))) {
        final kind = q.id.split(':').first;
        kinds[kind] = (kinds[kind] ?? 0) + 1;
      }
    }
    expect(counts.keys.toSet(), {1, maxGeneratedPerRound});
    expect(counts[2]! / rounds, closeTo(secondGeneratedChance, 0.08));
    for (final kind in ['a', 'b', 'c']) {
      expect(kinds[kind]! / rounds, closeTo(0.5, 0.08));
    }
  });

  test('a bank generator keeps to its family and stops when it is used up', () {
    Question of(String id, String dataset) => Question(
      id: id,
      text: '$id?',
      answer: 1,
      unit: 'yıl',
      kind: QuestionKind.magnitude,
      category: QuestionCategory.history,
      source: 'https://example.org/$id',
      dataYear: 2026,
      dataset: dataset,
    );
    final generate = bankGenerator([
      of('q1', 'gap_modern'),
      of('q2', 'gap_history'),
      of('q3', 'ratio_area'),
    ], 'gap');
    final rng = math.Random(1);
    expect(
      {for (var i = 0; i < 40; i++) generate(rng, (_) => true)!.id},
      {'q1', 'q2'},
    );
    expect(generate(rng, (q) => q.id != 'q1')!.id, 'q2');
    expect(generate(rng, (_) => false), isNull);
  });

  test('a short bank pool makes a short round, not more generated', () {
    final round = buildFreeRound(
      bankPool: bank(2),
      generators: [endless('dist:')],
      seen: const {},
      rng: math.Random(0),
    );
    expect(round, hasLength(3));
    expect(generatedIn(round), 1);
  });

  test('works without generators and is empty when nothing is left', () {
    final round = buildFreeRound(
      bankPool: bank(3),
      generators: [empty()],
      seen: const {},
      rng: math.Random(0),
    );
    expect(round.map((q) => q.id).toSet(), {'q0', 'q1', 'q2'});
    expect(
      buildFreeRound(
        bankPool: bank(3),
        generators: [empty()],
        seen: {'q0', 'q1', 'q2'},
        rng: math.Random(0),
      ),
      isEmpty,
    );
  });

  test('generated questions do not always come last', () {
    final positions = <int>{
      for (var seed = 0; seed < 30; seed++)
        buildFreeRound(
          bankPool: bank(20),
          generators: [endless('dist:')],
          seen: const {},
          rng: math.Random(seed),
        ).indexWhere((q) => q.id.startsWith('dist:')),
    };
    expect(positions.length, greaterThan(2));
  });

  group('variety', () {
    Question typed(String id, QuestionKind kind, QuestionCategory category) =>
        Question(
          id: id,
          text: '$id?',
          answer: 1500,
          unit: kind == QuestionKind.year ? '' : 'km',
          kind: kind,
          category: category,
          source: 'https://example.org/$id',
          dataYear: 2026,
        );

    final pool = [
      for (var i = 0; i < 20; i++) ...[
        typed('t$i', QuestionKind.year, QuestionCategory.history),
        typed('o$i', QuestionKind.year, QuestionCategory.ottoman),
        typed('a$i', QuestionKind.year, QuestionCategory.art),
      ],
      for (var i = 0; i < 10; i++)
        typed('g$i', QuestionKind.magnitude, QuestionCategory.geography),
    ];

    test('at most one history and two year questions in five', () {
      for (var seed = 0; seed < 50; seed++) {
        final round = buildFreeRound(
          bankPool: pool,
          generators: const [],
          seen: const {},
          rng: math.Random(seed),
        );
        expect(round, hasLength(5));
        expect(
          round.where((q) => historyCategories.contains(q.category)).length,
          lessThanOrEqualTo(1),
        );
        expect(
          round.where((q) => q.kind == QuestionKind.year).length,
          lessThanOrEqualTo(2),
        );
      }
    });

    test('a pool of only history still fills the round', () {
      final round = buildFreeRound(
        bankPool: [
          for (final q in pool)
            if (q.id.startsWith('t')) q,
        ],
        generators: const [],
        seen: const {},
        rng: math.Random(1),
      );
      expect(round, hasLength(5));
    });

    test('limits scale with the round', () {
      expect(RoundLimits.of(5).history, 1);
      expect(RoundLimits.of(5).years, 2);
      expect(RoundLimits.of(5).perFamily, 1);
      expect(RoundLimits.of(10).history, 2);
      expect(RoundLimits.of(10).years, 4);
      expect(RoundLimits.of(10).perFamily, 2);
    });

    test('a data set family is its name up to the first underscore', () {
      expect(datasetFamily('foods_sugars'), 'foods');
      expect(datasetFamily('es_cars'), 'es');
      expect(datasetFamily('chemistry'), 'chemistry');
      expect(datasetFamily(null), isNull);
      expect(datasetFamily(''), isNull);
    });

    test('at most one question of a data set family in five', () {
      Question food(String id, String dataset) => Question(
        id: id,
        text: '$id?',
        answer: 10,
        unit: 'g',
        kind: QuestionKind.magnitude,
        category: QuestionCategory.everyday,
        source: 'https://example.org/$id',
        dataYear: 2018,
        dataset: dataset,
      );
      final foods = [
        for (var i = 0; i < 20; i++) ...[
          food('s$i', 'foods_sugars'),
          food('f$i', 'foods_fat'),
        ],
        for (var i = 0; i < 4; i++) food('c$i', 'es_cars'),
        for (var i = 0; i < 4; i++) question('g$i'),
      ];
      for (var seed = 0; seed < 50; seed++) {
        final round = buildFreeRound(
          bankPool: foods,
          generators: const [],
          seen: const {},
          rng: math.Random(seed),
        );
        expect(round, hasLength(5));
        expect(
          round.where((q) => datasetFamily(q.dataset) == 'foods').length,
          1,
        );
      }
    });
  });
}
