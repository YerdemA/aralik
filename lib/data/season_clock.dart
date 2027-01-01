import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/season.dart';

/// Today's season. Notifies when it changes, also while the app is open:
/// just after midnight, and when [refresh] is called (the app comes back,
/// the manifest was read).
class SeasonClock extends ValueNotifier<SeasonDay> {
  SeasonClock({SeasonCalendar Function()? calendar, DateTime Function()? clock})
    : _calendar = calendar ?? _bundled,
      _now = clock ?? DateTime.now,
      super(SeasonDay.none) {
    refresh();
  }

  static SeasonCalendar _bundled() => SeasonCalendar.bundled;

  final SeasonCalendar Function() _calendar;
  final DateTime Function() _now;
  Timer? _midnight;

  void refresh() {
    final now = _now();
    value = _calendar().at(now);
    _midnight?.cancel();
    // A second late, so a timer that fires early still sees the new day.
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    _midnight = Timer(next.difference(now), refresh);
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }
}
