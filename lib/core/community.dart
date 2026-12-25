import 'package:flutter/foundation.dart';

/// How everyone on the leaderboard did on one day, without names
/// (`GET /v1/day/{n}/stats`).
@immutable
class DayCommunity {
  const DayCommunity({
    required this.players,
    required this.scores,
    this.questions,
  });

  final int players;

  /// Points → how many players had them.
  final Map<int, int> scores;

  /// Percent of players who hit each question, in the set's order; null
  /// while too few scores tell.
  final List<int>? questions;

  /// Null when the server gave no statistics (too few players) or the
  /// reply cannot be read.
  static DayCommunity? fromJson(Object? json) {
    if (json is! Map) return null;
    final players = json['players'], scores = json['scores'];
    final questions = json['questions'];
    if (players is! int || scores is! List) return null;
    try {
      return DayCommunity(
        players: players,
        scores: {
          for (final row in scores.cast<List<Object?>>())
            row[0]! as int: row[1]! as int,
        },
        questions: questions is List ? List<int>.from(questions) : null,
      );
    } on TypeError {
      return null;
    }
  }

  /// Percent of the other players with fewer points than [points]. With
  /// [counted] the player's own score is among [scores] and is left out.
  /// Null without other players.
  int? betterThan(int points, {required bool counted}) {
    var others = 0, below = 0;
    scores.forEach((p, n) {
      others += n;
      if (p < points) below += n;
    });
    if (counted && scores.containsKey(points)) others--;
    return others <= 0 ? null : (below * 100 / others).floor();
  }

  /// The question fewest players hit: its place in the set (0-based) and
  /// the percent; the first of equals. Null without question rates.
  ({int index, int percent})? get hardest {
    final rates = questions;
    if (rates == null || rates.isEmpty) return null;
    var k = 0;
    for (var i = 1; i < rates.length; i++) {
      if (rates[i] < rates[k]) k = i;
    }
    return (index: k, percent: rates[k]);
  }
}
