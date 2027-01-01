import '../core/mascot_parts.dart';
import 'leaderboard.dart';
import 'stats_store.dart';

/// Opens the mascot parts the player earned by now and returns the new
/// ones: from the history on the device, and what the server last said.
Future<List<MascotPart>> unlockMascotParts(
  StatsStore stats,
  LeaderboardStore? leaderboard,
) => stats.unlockParts(partsRecordOf(stats, leaderboard));

PartsRecord partsRecordOf(StatsStore stats, LeaderboardStore? leaderboard) =>
    PartsRecord(
      // No part depends on the mascot itself.
      player: stats.playerRecord(mascotDesigned: false),
      dayFirsts: leaderboard?.dayFirsts ?? 0,
      ramadanSets: stats.ramadanSets,
      eidVisited: stats.eidVisited,
      awards: {for (final a in leaderboard?.ownAwards ?? const []) a.kind},
    );
