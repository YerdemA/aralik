/// The player's progress as one piece: what the phone keeps in
/// shared_preferences, packed for the backup on the server
/// (data/backup.dart), and how two of them become one.
///
/// Every stored key is named here, carried or not; progress_test.dart
/// fails for a new one that is missing, so a new feature cannot be
/// forgotten in the backup.
library;

import 'dart:convert';
import 'dart:io' show gzip;

import '../data/answer_history.dart' show answerHistoryLimit;

/// Raise it when an older app could not read the new data.
const int progressFormat = 1;

/// The server's limit for a packed backup (src/backup.js, MAX_DATA).
const int maxPackedLength = 200000;

/// What a phone has stored: key → bool, int, String or `List<String>`.
typedef Progress = Map<String, Object>;

/// How the values of one key on two phones become one. Nothing is added
/// up: the two may share a past, and that must not count twice.
enum _Rule {
  /// Everything either has.
  union,

  /// Day indices either has; days still to come are left out.
  days,

  /// True when either is.
  either,

  /// The larger one.
  larger,

  /// The one that is moved here, if it has one.
  moved,

  /// Exactly as where the account comes from, also when it has none.
  account,
}

const _rules = <String, _Rule>{
  'seen_ids': _Rule.union,
  'badges': _Rule.union,
  'mascot_parts': _Rule.union,
  'blocked_names': _Rule.union,
  'completed_days': _Rule.days,
  'saved_days': _Rule.days,
  'shielded_days': _Rule.days,
  'ramadan_days': _Rule.days,
  'eid_days': _Rule.days,
  'lb_days': _Rule.days,
  'eid_visited': _Rule.either,
  'ramadan_kadir': _Rule.either,
  'name_asked': _Rule.either,
  'tour_home_seen': _Rule.either,
  'tour_guess_seen': _Rule.either,
  'tour_range_seen': _Rule.either,
  // The more private of the two.
  'lb_profile_hidden': _Rule.either,
  'lb_profile_notice': _Rule.account,
  'free_rounds': _Rule.larger,
  'review_asked_day': _Rule.larger,
  'ranked_recap_month': _Rule.larger,
  'lb_awards_seen': _Rule.larger,
  // The waits go on: moving is no way around them.
  'name_changed_at': _Rule.larger,
  'mascot_changed_at': _Rule.larger,
  'duel_name': _Rule.moved,
  'mascot_look': _Rule.moved,
  'theme_mode': _Rule.moved,
  'sound_on': _Rule.moved,
  'math_look': _Rule.moved,
  'reminder_on': _Rule.moved,
  'reminder_minutes': _Rule.moved,
};

/// Numbers that only mean something together, the deciding one first: all
/// come from the phone where it is larger.
const _groups = [
  ['answered', 'hits', 'answer_log'],
  ['math_answered', 'math_hits'],
  ['duels_played', 'duels_won', 'math_duels_won'],
  ['tournaments_played', 'tournaments_won'],
  ['hint_day', 'hint_question'],
];

/// One day's answers and when its open question was first shown, by the
/// start of their keys; the day index follows.
const _dayPairs = [
  ('daily_results_', 'daily_started_'),
  ('ramadan_results_', 'ramadan_started_'),
  ('past_results_', 'past_started_'),
];
const _intervals = 'lb_answers_';
const _history = 'answer_history';

/// Keys that stay on their phone: what it downloads again, its account
/// (the server hands that over), its ads, permissions and open match, and
/// the backup's own.
const stayingKeys = {
  'content_version',
  'content_checked_at',
  'content_questions',
  'content_places',
  'content_schedule',
  'leaderboard_url',
  'latest_app_build',
  'latest_ios_build',
  'app_store_id',
  'seasons',
  'scoring_v2_day',
  'scoring_v3_day',
  'ads_first_seen',
  'ads_rounds_since',
  'ads_last_shown',
  'ads_day',
  'ads_day_count',
  'pending_match',
  'reminder_asked',
  'lb_id',
  'lb_token',
  'lb_nickname',
  'lb_join_later',
  'lb_join_refused',
  'lb_awards',
  'lb_firsts',
  'lb_profile_sent',
  'lb_device_played',
  'lb_device_checked',
  'lb_sent_',
  'bk_id',
  'bk_key',
  'bk_code',
  'bk_saved_at',
  'bk_saved',
  'bk_asked',
  'bk_offer_declined',
  'bk_state',
  'bk_phone',
  'bk_next',
  'bk_restore',
};

/// The settings that stay when a phone starts over.
const _settingKeys = {
  'theme_mode',
  'sound_on',
  'math_look',
  'reminder_on',
  'reminder_minutes',
  'blocked_names',
  'name_asked',
  'tour_home_seen',
  'tour_guess_seen',
  'tour_range_seen',
  'review_asked_day',
  'lb_awards_seen',
};

final _dayKey = RegExp(
  '^(${[
    for (final (a, b) in _dayPairs) ...[a, b],
    _intervals,
  ].join('|')})'
  r'-?\d{1,6}$',
);

/// Whether [key] goes along to the next phone.
bool isCarried(String key) =>
    _rules.containsKey(key) ||
    key == _history ||
    _groups.any((g) => g.contains(key)) ||
    _dayKey.hasMatch(key);

/// Whether [key] is the player's own progress, gone when a phone starts
/// over (its settings stay).
bool isErasedOnFreshStart(String key) =>
    isCarried(key) && !_settingKeys.contains(key);

final _result = RegExp(r'^-?\d{1,4}:[01]$');
final _number = RegExp(r'^-?\d{1,6}$');
const _integers = {
  'free_rounds',
  'review_asked_day',
  'ranked_recap_month',
  'lb_awards_seen',
  'name_changed_at',
  'mascot_changed_at',
  'reminder_minutes',
  'answered',
  'hits',
  'math_answered',
  'math_hits',
  'duels_played',
  'duels_won',
  'math_duels_won',
  'tournaments_played',
  'tournaments_won',
  'hint_day',
};

/// [value] when the stores can read it under [key], else null. A damaged
/// backup must not keep the app from opening.
Object? _sound(String key, Object? value) {
  final day = _dayKey.firstMatch(key)?.group(1);
  if (day == _intervals) return value is String ? value : null;
  if (day != null && _dayPairs.any((p) => p.$2 == day)) {
    return value is String ? value : null;
  }
  if (_integers.contains(key)) return value is int ? value : null;
  final rule = _rules[key];
  if (rule == _Rule.either ||
      rule == _Rule.account ||
      key == 'sound_on' ||
      key == 'reminder_on') {
    return value is bool ? value : null;
  }
  if (rule == _Rule.union ||
      rule == _Rule.days ||
      key == 'answer_log' ||
      key == _history ||
      day != null) {
    if (value is! List || value.any((e) => e is! String)) return null;
    final list = value.cast<String>();
    return switch (day) {
      _? => list.every(_result.hasMatch) ? list : null,
      null when rule == _Rule.days => [...list.where(_number.hasMatch)],
      null => list,
    };
  }
  return value is String ? value : null;
}

/// [progress] packed for the server, oldest answers left out if it would
/// be too long.
String packProgress(Progress progress) {
  String pack(Progress p) =>
      base64Encode(gzip.encode(utf8.encode(progressJson(p))));
  var packed = pack(progress);
  for (final trim in <Progress Function(Progress)>[
    (p) => {...p}..remove(_history),
    (p) => {...p, 'answer_log': _last(p['answer_log'], 10000)},
  ]) {
    if (packed.length <= maxPackedLength) break;
    packed = pack(progress = trim(progress));
  }
  return packed;
}

List<String> _last(Object? list, int count) {
  final all = list is List<String> ? list : const <String>[];
  return all.length <= count ? all : all.sublist(all.length - count);
}

/// The same text for the same progress, whatever order it was read in.
String progressJson(Progress progress) => jsonEncode({
  for (final key in progress.keys.toList()..sort()) key: progress[key],
});

/// Reads a packed backup. [damaged] when some of it could not be read;
/// null when nothing could.
({Progress progress, bool damaged})? unpackProgress(String packed) {
  try {
    final json = jsonDecode(utf8.decode(gzip.decode(base64Decode(packed))));
    final progress = <String, Object>{};
    var damaged = false;
    for (final MapEntry(:key, :value) in (json as Map).entries) {
      // A newer app's key: this one has no use for it.
      if (key is! String || !isCarried(key)) continue;
      final sound = _sound(key, value);
      if (sound == null) {
        damaged = true;
      } else {
        progress[key] = sound;
      }
    }
    return (progress: progress, damaged: damaged);
  } on Object {
    return null;
  }
}

/// [moved] taken to a phone that has [own]. A day played on both keeps the
/// fuller set of answers, [moved]'s when they are equal; a set once played
/// never opens again. [today] is the day index.
Progress mergeProgress({
  required Progress moved,
  required Progress own,
  required int today,
}) {
  final result = <String, Object>{};
  void put(String key, Object? value) {
    if (value != null) result[key] = value;
  }

  List<String> list(Progress p, String key) =>
      (p[key] as List?)?.cast<String>() ?? const [];

  for (final MapEntry(:key, value: rule) in _rules.entries) {
    final a = moved[key], b = own[key];
    if (a == null && b == null) continue;
    put(key, switch (rule) {
      _Rule.union => {...list(moved, key), ...list(own, key)}.toList(),
      _Rule.days => [
        for (final d in {...list(moved, key), ...list(own, key)})
          // A day ahead: the phones may be in different time zones.
          if (int.parse(d) <= today + 1) d,
      ],
      _Rule.either => a == true || b == true,
      _Rule.larger =>
        a == null || (b != null && (b as int) > (a as int)) ? b : a,
      _Rule.moved => a ?? b,
      _Rule.account => a,
    });
  }
  for (final group in _groups) {
    final a = moved[group.first] as int? ?? -1;
    final b = own[group.first] as int? ?? -1;
    // A hint spent on either phone is spent.
    final spent = group.first == 'hint_day' && a == b && moved[group[1]] == '';
    final from = b > a || spent ? own : moved;
    for (final key in group) {
      put(key, from[key]);
    }
  }
  final days = {
    for (final key in moved.keys.followedBy(own.keys))
      if (_dayKey.hasMatch(key)) key.substring(key.lastIndexOf('_') + 1),
  };
  for (final day in days) {
    for (final (results, started) in _dayPairs) {
      final a = list(moved, '$results$day').length;
      final b = list(own, '$results$day').length;
      // Only looked at, not answered: the clock runs on from either phone.
      final opened = a == 0 && b == 0 && !moved.containsKey('$started$day');
      final from = b > a || opened ? own : moved;
      put('$results$day', from['$results$day']);
      put('$started$day', from['$started$day']);
    }
    // The guesses that go with the day's results.
    final guesses = '$_intervals$day';
    final fuller =
        list(own, 'daily_results_$day').length >
        list(moved, 'daily_results_$day').length;
    put(guesses, fuller ? own[guesses] : moved[guesses] ?? own[guesses]);
  }
  final history = {...list(moved, _history), ...list(own, _history)}.toList();
  if (history.isNotEmpty) {
    int at(String entry) =>
        int.tryParse(_time.firstMatch(entry)?.group(1) ?? '') ?? 0;
    final order = {for (final e in history) e: at(e)};
    history.sort((a, b) => order[a]!.compareTo(order[b]!));
    put(_history, _last(history, answerHistoryLimit));
  }
  return result;
}

final _time = RegExp(r'"t":(\d+)');

/// The letters of a transfer code: no 0/O and no 1/I.
const String codeLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const int codeLength = 12;

/// A typed or pasted code without spaces and dashes, or null when it
/// cannot be one. Turkish keyboards write İ and ı; neither is in a code.
String? normalizeTransferCode(String typed) {
  final code = typed.toUpperCase().replaceAll(RegExp(r'[\s\-–—]'), '');
  final ok =
      code.length == codeLength && code.split('').every(codeLetters.contains);
  return ok ? code : null;
}

/// "K7PM-3XQD-R9TB".
String showTransferCode(String code) => [
  for (var i = 0; i < code.length; i += 4)
    code.substring(i, i + 4 > code.length ? code.length : i + 4),
].join('-');
