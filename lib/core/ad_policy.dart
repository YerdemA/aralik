/// When an interstitial ad may show: only between two free-play or math
/// rounds (the player pressed "Yeni tur"), never in the daily set, a duel
/// or a tournament. Kept rare so the game stays the point:
///
/// - none in the first day after the app was first opened;
/// - at most one every [interstitialEveryRounds] new rounds;
/// - at least [interstitialMinGap] apart;
/// - at most [interstitialsPerDay] a day.
library;

const interstitialEveryRounds = 3;
const interstitialMinGap = Duration(minutes: 5);
const interstitialGrace = Duration(days: 1);
const interstitialsPerDay = 6;

/// What the ad store remembers between rounds.
class InterstitialState {
  const InterstitialState({
    required this.firstSeen,
    this.roundsSince = 0,
    this.lastShown,
    this.shownOnDay = 0,
    this.day,
  });

  /// When the app first asked about ads (about the install time).
  final DateTime firstSeen;

  /// New rounds started since the last interstitial.
  final int roundsSince;

  final DateTime? lastShown;

  /// Interstitials shown on [day] (a local yyyymmdd).
  final int shownOnDay;
  final int? day;

  /// After the player starts a new round.
  InterstitialState afterRound() => InterstitialState(
    firstSeen: firstSeen,
    roundsSince: roundsSince + 1,
    lastShown: lastShown,
    shownOnDay: shownOnDay,
    day: day,
  );

  /// After an interstitial was shown at [now].
  InterstitialState afterShown(DateTime now) {
    final today = dayKey(now);
    return InterstitialState(
      firstSeen: firstSeen,
      roundsSince: 0,
      lastShown: now,
      shownOnDay: (day == today ? shownOnDay : 0) + 1,
      day: today,
    );
  }

  /// Whether one may show now, the new round already counted.
  bool due(DateTime now) {
    if (now.difference(firstSeen) < interstitialGrace) return false;
    if (roundsSince < interstitialEveryRounds) return false;
    final last = lastShown;
    if (last != null && now.difference(last) < interstitialMinGap) {
      return false;
    }
    return !(day == dayKey(now) && shownOnDay >= interstitialsPerDay);
  }
}

/// The local calendar day as yyyymmdd.
int dayKey(DateTime t) => t.year * 10000 + t.month * 100 + t.day;
