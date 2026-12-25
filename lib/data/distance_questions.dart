import 'dart:math' as math;

import '../core/geo.dart';
import '../core/strings.dart';
import 'place.dart';
import 'question.dart';

/// On-device "kuş uçuşu" questions: Turkish province capitals among
/// themselves, world capitals among themselves, and major Turkish cities to
/// world capitals. Thousands of pairs from a few KB of sourced coordinates;
/// the answer is computed, never typed in.
class DistanceQuestions {
  DistanceQuestions(this.data)
    : _major = [
        for (final p in data.turkey)
          if (p.major) p,
      ],
      _abroad = [
        for (final p in data.world)
          if (!data.turkey.any((t) => t.id == p.id) && p.country != _turkeyName)
            p,
      ];

  static const _turkeyName = 'Türkiye';

  /// Pairs closer than this make trivial questions and are skipped.
  static const double minDistanceKm = 30;

  final PlaceData data;
  final List<Place> _major;
  final List<Place> _abroad;

  /// Data sets and slider scales of the same questions in the bank
  /// (tools/import_computed.py, tools/scales.json): one family, so a round
  /// never has a generated and a bank distance together.
  static const turkeyDataset = 'distance_tr';
  static const worldDataset = 'distance_world';
  static const turkeyScale = QuestionScale.log(1.8);
  static const worldScale = QuestionScale.log(2);

  static int _pairs(int n) => n * (n - 1) ~/ 2;

  int get _turkeyPairs => _pairs(data.turkey.length);
  int get _worldPairs => _pairs(data.world.length);
  int get _mixedPairs => _major.length * _abroad.length;

  int get pairCount => _turkeyPairs + _worldPairs + _mixedPairs;

  /// Stable id, independent of the order of the two places.
  static String idFor(Place a, Place b) => _idOf([a.id, b.id]);

  /// The pairs [bank] already asks, as [idFor] ids: free play leaves them
  /// to the bank, so nobody gets the same two cities twice.
  static Set<String> pairIdsIn(Iterable<Question> bank) => {
    for (final q in bank)
      if (q.dataset == turkeyDataset || q.dataset == worldDataset)
        _idOf([
          for (final m in RegExp(r'/wiki/(Q\d+)').allMatches(q.source))
            m.group(1)!,
        ]),
  };

  static String _idOf(List<String> placeIds) =>
      'dist:${(placeIds..sort()).join(':')}';

  Question build(Place from, Place to, {required QuestionCategory category}) {
    final km = greatCircleKm(from.lat, from.lon, to.lat, to.lon);
    final inTurkey = category == QuestionCategory.turkey;
    return Question(
      id: idFor(from, to),
      text: AppStrings.distanceQuestion(from.displayName, to.displayName),
      answer: km.round(),
      unit: AppStrings.kilometres,
      kind: QuestionKind.magnitude,
      category: category,
      source: '${from.source}, ${to.source}',
      dataYear: data.dataYear,
      funFact: AppStrings.distanceFunFact,
      dataset: inTurkey ? turkeyDataset : worldDataset,
      scale: inTurkey ? turkeyScale : worldScale,
    );
  }

  /// A random pair question that [accept] allows, or null when none was
  /// found in [maxAttempts] tries (practically only when almost every pair
  /// has been seen).
  Question? pick(
    math.Random rng, {
    bool Function(Question question, Place from, Place to)? accept,
    int maxAttempts = 200,
  }) {
    if (pairCount == 0) return null;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      // Weight the groups by their pair counts, so every pair is equally likely.
      final r = rng.nextInt(pairCount);
      final Place from, to;
      if (r < _turkeyPairs + _worldPairs) {
        final group = r < _turkeyPairs ? data.turkey : data.world;
        final i = rng.nextInt(group.length);
        final j = rng.nextInt(group.length - 1);
        from = group[i];
        to = group[j >= i ? j + 1 : j];
      } else {
        from = _major[rng.nextInt(_major.length)];
        to = _abroad[rng.nextInt(_abroad.length)];
      }
      if (greatCircleKm(from.lat, from.lon, to.lat, to.lon) < minDistanceKm) {
        continue;
      }
      final question = build(
        from,
        to,
        category: r < _turkeyPairs
            ? QuestionCategory.turkey
            : QuestionCategory.geography,
      );
      if (accept == null || accept(question, from, to)) return question;
    }
    return null;
  }
}
