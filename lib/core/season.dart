/// The seasons the whole app dresses up for (pure).
library;

import 'daily.dart';

enum Season {
  /// The everyday look.
  none,

  /// Ramazan: the first to the last fast.
  ramadan,

  /// The three days of the Ramazan Bayramı.
  eid,
}

/// One run of days (day indexes, see daily.dart; both ends included).
typedef SeasonSpan = ({Season season, int from, int to});

/// Which days belong to which season. The dates ship with the app, so the
/// look turns on and off by the phone's calendar alone: no app update, no
/// server and no network. The content manifest may replace them
/// (`"seasons"`), to correct a date, switch the looks off or add a later
/// year.
class SeasonCalendar {
  const SeasonCalendar(this.spans);

  final List<SeasonSpan> spans;

  /// 2027 by the Diyanet calendar: first fast 8 February, last fast
  /// 8 March, bayram 9 to 11 March.
  static const bundled = SeasonCalendar([
    (season: Season.ramadan, from: 99, to: 127),
    (season: Season.eid, from: 128, to: 130),
  ]);

  /// The manifest's `"seasons"`: `[{"season": "ramadan", "from": 99,
  /// "to": 127}, …]`. An empty list means no seasons at all. Null when it
  /// is missing or malformed, so the caller keeps [bundled]; seasons this
  /// build does not know are skipped.
  static SeasonCalendar? tryParse(Object? json) {
    if (json is! List) return null;
    final spans = <SeasonSpan>[];
    for (final entry in json) {
      if (entry
          case {
            'season': final String name,
            'from': final int from,
            'to': final int to,
          }
          when from <= to) {
        final season = Season.values.asNameMap()[name];
        if (season == null || season == Season.none) continue;
        spans.add((season: season, from: from, to: to));
      } else {
        return null;
      }
    }
    return SeasonCalendar(List.unmodifiable(spans));
  }

  /// The season of [dayIndex] and its day within it, from 1.
  SeasonDay on(int dayIndex) {
    for (final span in spans) {
      if (dayIndex >= span.from && dayIndex <= span.to) {
        return SeasonDay(span.season, dayIndex - span.from + 1);
      }
    }
    return SeasonDay.none;
  }

  /// The season at [now], by the local date like the daily set.
  SeasonDay at(DateTime now) => on(dayIndexFor(now));
}

/// "Ramazan's 12th day".
class SeasonDay {
  const SeasonDay(this.season, this.day);

  static const none = SeasonDay(Season.none, 0);

  final Season season;

  /// From 1; 0 outside the seasons.
  final int day;

  @override
  bool operator ==(Object other) =>
      other is SeasonDay && other.season == season && other.day == day;

  @override
  int get hashCode => Object.hash(season, day);
}
