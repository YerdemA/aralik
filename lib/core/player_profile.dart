/// A player as others see them: after a tap on their name on a board
/// (server/leaderboard/src/profiles.js, features/profile/player_screen.dart).
library;

import 'package:flutter/foundation.dart';

import 'achievements.dart';
import 'mascot_look.dart';
import 'scoring.dart';
import 'stats.dart';
import 'year_awards.dart';

/// The numbers on a profile. They are kept on the player's own phone, which
/// sends them for the others to see.
@immutable
class ProfileStats {
  const ProfileStats({
    required this.days,
    required this.longestStreak,
    required this.average,
    required this.best,
    required this.answered,
    required this.hits,
    required this.duels,
    required this.duelsWon,
    required this.tournamentsWon,
  });

  /// From this phone's own history.
  factory ProfileStats.of(PlayerRecord record, {required int answered}) {
    final daily = dailyScoreSummary([
      for (final results in record.dayResults.values) totalPoints(results),
    ]);
    return ProfileStats(
      days: daily.days,
      longestStreak: record.longestStreak,
      average: daily.average ?? 0,
      best: daily.best ?? 0,
      answered: answered,
      hits: record.hits,
      duels: record.duelsPlayed,
      duelsWon: record.duelsWon,
      tournamentsWon: record.tournamentsWon,
    );
  }

  static ProfileStats? fromJson(Object? json) {
    if (json is! Map) return null;
    final n = [for (final key in _keys) json[key]];
    if (n.any((v) => v is! int)) return null;
    final v = n.cast<int>();
    return ProfileStats(
      days: v[0],
      longestStreak: v[1],
      average: v[2],
      best: v[3],
      answered: v[4],
      hits: v[5],
      duels: v[6],
      duelsWon: v[7],
      tournamentsWon: v[8],
    );
  }

  static const _keys = [
    'days',
    'longest_streak',
    'average',
    'best',
    'answered',
    'hits',
    'duels',
    'duels_won',
    'tournaments_won',
  ];

  /// Finished daily sets; without one, [average] and [best] say nothing.
  final int days;
  final int longestStreak;
  final int average;
  final int best;
  final int answered;
  final int hits;
  final int duels;
  final int duelsWon;
  final int tournamentsWon;

  /// Hits in a hundred answers, or null without an answer.
  int? get hitRate => answered == 0 ? null : (100 * hits / answered).round();

  Map<String, Object?> toJson() => Map.fromIterables(_keys, [
    days,
    longestStreak,
    average,
    best,
    answered,
    hits,
    duels,
    duelsWon,
    tournamentsWon,
  ]);
}

@immutable
class PlayerProfile {
  const PlayerProfile({
    required this.nickname,
    this.look = MascotLook.philosopher,
    this.hidden = false,
    this.medals = const [],
    this.dayFirsts = 0,
    this.badges,
    this.stats,
  });

  static PlayerProfile? fromJson(Object? json) {
    if (json is! Map || json['nickname'] is! String) return null;
    final firsts = json['firsts'], badges = json['badges'];
    final byId = {for (final a in achievements) a.id: a};
    return PlayerProfile(
      nickname: json['nickname'] as String,
      look: MascotLook.parse(MascotLook.codeIn(json)),
      hidden: json['hidden'] == true,
      medals: OwnAward.listFrom(json['medals']),
      dayFirsts: firsts is int ? firsts : 0,
      badges: badges is List ? [for (final id in badges) ?byId[id]] : null,
      stats: ProfileStats.fromJson(json['stats']),
    );
  }

  final String nickname;
  final MascotLook look;

  /// "Profilimi gizle": the name and the mascot are all there is.
  final bool hidden;
  final List<OwnAward> medals;

  /// Days finished first.
  final int dayFirsts;

  /// In the order they were earned. Null, like [stats], until the player's
  /// app sent them: an older version never does.
  final List<Achievement>? badges;
  final ProfileStats? stats;
}
