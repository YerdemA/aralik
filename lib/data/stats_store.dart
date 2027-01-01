import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/achievements.dart';
import '../core/daily.dart';
import '../core/mascot_parts.dart';
import '../core/rewards.dart' as rewards;
import '../core/player_profile.dart';
import '../core/scoring.dart';
import '../core/stats.dart';
import 'answer_history.dart';
import 'question.dart';

/// On-device player history (shared_preferences). Only the totals of the
/// profile leave the device, for a player on the leaderboard who does not
/// hide it (LeaderboardStore.syncProfile).
class StatsStore extends ChangeNotifier {
  StatsStore(this._prefs) {
    _read();
  }

  void _read() {
    _seenIds = {...?_prefs.getStringList(_seenKey)};
    _answered = _prefs.getInt(_answeredKey) ?? 0;
    _hits = _prefs.getInt(_hitsKey) ?? 0;
    _completedDays = _daySet(_completedKey);
    _log = [
      for (final entry in _prefs.getStringList(_logKey) ?? const [])
        ?_decodeRecord(entry),
    ];
    _history = [
      for (final entry in _prefs.getStringList(_historyKey) ?? const [])
        ?HistoryEntry.decode(entry),
    ];
  }

  /// Reads everything again: another phone's progress was written
  /// underneath (data/backup.dart).
  void reload() {
    _read();
    notifyListeners();
  }

  static Future<StatsStore> open() async =>
      StatsStore(await SharedPreferences.getInstance());

  static const _seenKey = 'seen_ids';
  static const _answeredKey = 'answered';
  static const _hitsKey = 'hits';
  static const _completedKey = 'completed_days';
  static const _logKey = 'answer_log';
  static const _mathAnsweredKey = 'math_answered';
  static const _mathHitsKey = 'math_hits';
  static const _savedKey = 'saved_days';
  static const _hintDayKey = 'hint_day';
  static const _hintQuestionKey = 'hint_question';
  static const _shieldedKey = 'shielded_days';
  static const _historyKey = 'answer_history';
  static const _badgesKey = 'badges';
  static const _partsKey = 'mascot_parts';
  static const _reviewAskedKey = 'review_asked_day';
  static const _freeRoundsKey = 'free_rounds';
  static const _duelsPlayedKey = 'duels_played';
  static const _duelsWonKey = 'duels_won';
  static const _mathDuelsWonKey = 'math_duels_won';
  static const _tournamentsPlayedKey = 'tournaments_played';
  static const _tournamentsWonKey = 'tournaments_won';
  static const _eventDaysKey = 'ramadan_days';
  static const _eidVisitKey = 'eid_visited';
  static const _eidDaysKey = 'eid_days';
  static const _kadirKey = 'ramadan_kadir';
  static String _eventKey(int day) => 'ramadan_results_$day';
  static String _eventStartedKey(int day) => 'ramadan_started_$day';
  static String _pastKey(int day) => 'past_results_$day';
  static String _pastStartedKey(int day) => 'past_started_$day';
  static String _dailyKey(int day) => 'daily_results_$day';
  static String _startedKey(int day) => 'daily_started_$day';

  final SharedPreferences _prefs;
  late Set<String> _seenIds;
  late Set<int> _completedDays;
  late List<AnswerRecord> _log;
  late List<HistoryEntry> _history;
  late int _answered;
  late int _hits;

  /// Every question id the player has locked an answer for, in any mode.
  /// Free play never repeats these.
  Set<String> get seenIds => UnmodifiableSetView(_seenIds);

  /// All-time locked intervals, for calibration.
  int get answered => _answered;

  /// All-time intervals that contained the answer.
  int get hits => _hits;

  /// Math mode's own calibration: kept apart from [answered] and [hits]
  /// (estimating a computation is another skill), and its questions are
  /// never added to [seenIds] (they may come again).
  int get mathAnswered => _prefs.getInt(_mathAnsweredKey) ?? 0;
  int get mathHits => _prefs.getInt(_mathHitsKey) ?? 0;

  Future<void> recordMathAnswer({required bool hit}) async {
    await Future.wait([
      _prefs.setInt(_mathAnsweredKey, mathAnswered + 1),
      if (hit) _prefs.setInt(_mathHitsKey, mathHits + 1),
    ]);
    notifyListeners();
  }

  /// Every locked interval since the log was added, oldest first. Older
  /// answers only count in [answered] and [hits].
  List<AnswerRecord> get answerLog => UnmodifiableListView(_log);

  /// Day indices whose daily set was finished.
  Set<int> get completedDays => UnmodifiableSetView(_completedDays);

  /// Results of the daily questions locked so far on [day], in order.
  /// Stored as `"85:1"` (points:hit).
  List<QuestionResult> dailyResults(int day) => _readResults(_dailyKey(day));

  List<QuestionResult> _readResults(String key) => List.unmodifiable([
    for (final entry in _prefs.getStringList(key) ?? const [])
      (points: int.parse(entry.split(':').first), hit: entry.endsWith(':1')),
  ]);

  Future<bool> _writeResults(String key, List<QuestionResult> results) =>
      _prefs.setStringList(key, [
        for (final r in results) '${r.points}:${r.hit ? 1 : 0}',
      ]);

  /// Results of Ramazan's own questions locked so far on [day], in order,
  /// stored like [dailyResults]. They open the event's mascot parts, and
  /// are not in the day's score, the streak or the leaderboard.
  List<QuestionResult> ramadanResults(int day) => _readResults(_eventKey(day));

  /// Every finished Ramazan set by day index, of any year.
  Map<int, List<QuestionResult>> get ramadanSets => {
    for (final d in _daySet(_eventDaysKey)) d: ramadanResults(d),
  };

  /// Adds a locked answer to [day]'s Ramazan set; [recordAnswer] counts it
  /// in calibration like any other. [ramadanDay] is the day within Ramazan,
  /// from 1, for the badge of Kadir Gecesi.
  Future<void> recordRamadanAnswer(
    int day, {
    int? ramadanDay,
    required int points,
    required bool hit,
  }) async {
    final results = [...ramadanResults(day), (points: points, hit: hit)];
    if (results.length > questionsPerDay) return;
    final writes = [_writeResults(_eventKey(day), results)];
    if (results.length == questionsPerDay) {
      if (ramadanDay == kadirDay) writes.add(_prefs.setBool(_kadirKey, true));
      writes.add(
        _prefs.setStringList(_eventDaysKey, [
          for (final d in {..._daySet(_eventDaysKey), day}) '$d',
        ]),
      );
    }
    notifyListeners();
    await Future.wait(writes);
  }

  /// Results of [day]'s set played after its day, in order, stored like
  /// [dailyResults]. A set left unfinished on its own day goes on from
  /// there. They are in no score, streak, badge of finished sets or
  /// leaderboard; [recordAnswer] counts the answers themselves.
  List<QuestionResult> pastResults(int day) {
    final late = _readResults(_pastKey(day));
    return late.isEmpty ? dailyResults(day) : late;
  }

  /// Whether any question of [day]'s set was answered after its day.
  bool playedLate(int day) => _prefs.containsKey(_pastKey(day));

  /// Adds a locked answer to [day]'s late set.
  Future<void> recordPastAnswer(
    int day, {
    required int points,
    required bool hit,
  }) async {
    final results = [...pastResults(day), (points: points, hit: hit)];
    if (isDayComplete(day) || results.length > questionsPerDay) return;
    final write = _writeResults(_pastKey(day), results);
    notifyListeners();
    await write;
  }

  /// Days before [today] whose set is not finished, neither on its day nor
  /// later, newest first.
  List<int> unplayedDays(int today) => [
    for (var d = today - 1; d >= 0; d--)
      if (pastResults(d).length < questionsPerDay) d,
  ];

  /// Whether the app was ever opened during a bayram.
  bool get eidVisited => _prefs.getBool(_eidVisitKey) ?? false;

  /// The app is open on [day] of a bayram.
  Future<void> markEidVisited(int day) async {
    final days = _daySet(_eidDaysKey);
    if (eidVisited && days.contains(day)) return;
    await Future.wait([
      _prefs.setBool(_eidVisitKey, true),
      _prefs.setStringList(_eidDaysKey, [
        for (final d in {...days, day}) '$d',
      ]),
    ]);
    notifyListeners();
  }

  bool isDayComplete(int day) => _completedDays.contains(day);

  int streak(int today) => currentStreak(streakDays, today);

  /// Missed days a rewarded ad saved (core/rewards.dart).
  Set<int> get savedDays => _daySet(_savedKey);

  /// Missed days a streak's own shield covered (core/rewards.dart).
  Set<int> get shieldedDays => _daySet(_shieldedKey);

  Set<int> _daySet(String key) => {
    for (final d in _prefs.getStringList(key) ?? const []) int.parse(d),
  };

  /// Days that keep a streak going: finished sets, saved and shielded days.
  Set<int> get streakDays => {..._completedDays, ...savedDays, ...shieldedDays};

  /// The running streak's shield on [today].
  rewards.StreakShield streakShield(int today) => rewards.streakShield(
    completed: _completedDays,
    saved: savedDays,
    shielded: shieldedDays,
    last: streakDays.contains(today) ? today : today - 1,
  );

  /// Spends the shield when yesterday was missed and the streak has one.
  /// Returns whether it did.
  Future<bool> useStreakShield(int today) async {
    final shielded = shieldedDays;
    final day = rewards.shieldDay(
      completed: _completedDays,
      saved: savedDays,
      shielded: shielded,
      today: today,
    );
    if (day == null) return false;
    await _prefs.setStringList(_shieldedKey, [
      for (final d in {...shielded, day}) '$d',
    ]);
    notifyListeners();
    return true;
  }

  /// The missed day an ad may save now, or null.
  int? streakSaveDay(int today) => rewards.streakSaveDay(
    completed: {..._completedDays, ...shieldedDays},
    saved: savedDays,
    today: today,
  );

  /// A rewarded ad was watched: [day] keeps the streak.
  Future<void> saveStreakDay(int day) async {
    await _prefs.setStringList(_savedKey, [
      for (final d in {...savedDays, day}) '$d',
    ]);
    notifyListeners();
  }

  /// Whether [day]'s set has an unused hint (one per day, from an ad).
  bool hintAvailable(int day) =>
      _prefs.getInt(_hintDayKey) == day &&
      (_prefs.getString(_hintQuestionKey) ?? '').isEmpty;

  /// The question of [day]'s set the hint was used on, or null.
  String? hintedQuestion(int day) {
    if (_prefs.getInt(_hintDayKey) != day) return null;
    final id = _prefs.getString(_hintQuestionKey) ?? '';
    return id.isEmpty ? null : id;
  }

  /// A rewarded ad was watched before [day]'s set: one hint.
  Future<void> grantHint(int day) async {
    await _prefs.setInt(_hintDayKey, day);
    await _prefs.setString(_hintQuestionKey, '');
    notifyListeners();
  }

  /// Spends [day]'s hint on [questionId].
  Future<void> useHint(int day, String questionId) async {
    await _prefs.setString(_hintQuestionKey, questionId);
    notifyListeners();
  }

  /// The most recent finished day before or on [today], or null.
  int? lastCompletedDay(int today) {
    final past = _completedDays.where((d) => d <= today);
    return past.isEmpty ? null : past.reduce((a, b) => a > b ? a : b);
  }

  /// When the daily question at [position] (0-based) of [day] was first
  /// shown. The first call stores [now]; later calls return that moment,
  /// so leaving and coming back does not restart the countdown.
  DateTime startDailyQuestion(int day, int position, DateTime now) =>
      _start(_startedKey(day), position, now);

  /// [startDailyQuestion] for [day]'s Ramazan set.
  DateTime startRamadanQuestion(int day, int position, DateTime now) =>
      _start(_eventStartedKey(day), position, now);

  /// [startDailyQuestion] for [day]'s set played late.
  DateTime startPastQuestion(int day, int position, DateTime now) =>
      _start(_pastStartedKey(day), position, now);

  DateTime _start(String key, int position, DateTime now) {
    final stored = _prefs.getString(key)?.split(':');
    if (stored != null && stored.length == 2 && stored[0] == '$position') {
      final millis = int.tryParse(stored[1]);
      if (millis != null) return DateTime.fromMillisecondsSinceEpoch(millis);
    }
    // One entry per day is enough: only the current question can be open.
    _prefs.setString(key, '$position:${now.millisecondsSinceEpoch}');
    return now;
  }

  /// Records a locked interval. Pass [dailyDay] for daily-set questions so
  /// the set can be resumed and the streak counted.
  ///
  /// [calibrated] false (a question answered with a hint) keeps it out of
  /// calibration and the answer log.
  ///
  /// A null [outcome] is a daily question whose time ran out before a guess
  /// was typed: it counts in the daily score, but not in calibration (there
  /// was no interval to be calibrated).
  Future<void> recordAnswer({
    required String questionId,
    required QuestionCategory category,
    required Outcome? outcome,
    int? dailyDay,
    int points = 0,
    bool calibrated = true,
  }) async {
    final hit = outcome == Outcome.hit;
    _seenIds.add(questionId);
    final writes = <Future<bool>>[
      _prefs.setStringList(_seenKey, _seenIds.toList()),
    ];
    // A hinted daily answer (core/rewards.dart) counts in the score only.
    if (outcome != null && calibrated) {
      _answered++;
      if (hit) _hits++;
      _log.add((category: category, points: points, outcome: outcome));
      writes.addAll([
        _prefs.setInt(_answeredKey, _answered),
        _prefs.setInt(_hitsKey, _hits),
        _prefs.setStringList(_logKey, [for (final r in _log) _encodeRecord(r)]),
      ]);
    }
    if (dailyDay != null) {
      final daily = [...dailyResults(dailyDay), (points: points, hit: hit)];
      writes.add(_writeResults(_dailyKey(dailyDay), daily));
      if (daily.length >= questionsPerDay && _completedDays.add(dailyDay)) {
        writes.add(
          _prefs.setStringList(_completedKey, [
            for (final d in _completedDays) '$d',
          ]),
        );
      }
    }
    notifyListeners();
    await Future.wait(writes);
  }

  /// The last [answerHistoryLimit] answers of every mode, oldest first.
  List<HistoryEntry> get history => UnmodifiableListView(_history);

  /// Keeps an answer for "Cevapların".
  Future<void> addHistory(HistoryEntry entry) async {
    _history.add(entry);
    if (_history.length > answerHistoryLimit) {
      _history.removeRange(0, _history.length - answerHistoryLimit);
    }
    await _prefs.setStringList(_historyKey, [
      for (final e in _history) e.encode(),
    ]);
    notifyListeners();
  }

  Future<void> _count(String key) =>
      _prefs.setInt(key, (_prefs.getInt(key) ?? 0) + 1);

  Future<void> recordFreeRound() => _count(_freeRoundsKey);

  /// A duel ended (rematches count on their own).
  Future<void> recordDuel({required bool won, required bool math}) async {
    await _count(_duelsPlayedKey);
    if (won) await _count(_duelsWonKey);
    if (won && math) await _count(_mathDuelsWonKey);
  }

  Future<void> recordTournament({required bool won}) async {
    await _count(_tournamentsPlayedKey);
    if (won) await _count(_tournamentsWonKey);
  }

  /// What the badges look at (core/achievements.dart).
  PlayerRecord playerRecord({required bool mascotDesigned}) {
    int count(String key) => _prefs.getInt(key) ?? 0;
    return PlayerRecord(
      completedDays: _completedDays,
      longestStreak: longestStreak(streakDays),
      dayResults: {for (final d in _completedDays) d: dailyResults(d)},
      dayFinishHours: {for (final d in _completedDays) d: ?_finishHour(d)},
      hits: _hits,
      log: _log,
      mathHits: mathHits,
      freeRounds: count(_freeRoundsKey),
      duelsPlayed: count(_duelsPlayedKey),
      duelsWon: count(_duelsWonKey),
      mathDuelsWon: count(_mathDuelsWonKey),
      tournamentsPlayed: count(_tournamentsPlayedKey),
      tournamentsWon: count(_tournamentsWonKey),
      mascotDesigned: mascotDesigned,
      ramadanSets: ramadanSets,
      kadirSet: _prefs.getBool(_kadirKey) ?? false,
      eidDays: _daySet(_eidDaysKey),
    );
  }

  /// The hour the last question of [day]'s set was opened.
  int? _finishHour(int day) {
    final millis = int.tryParse(
      _prefs.getString(_startedKey(day))?.split(':').last ?? '',
    );
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis).hour;
  }

  /// What the profile shows others (LeaderboardStore.syncProfile).
  ({List<String> badges, ProfileStats stats}) ownProfile() => (
    badges: [...earnedBadges],
    stats: ProfileStats.of(
      // Whether the mascot was designed only matters for its badge.
      playerRecord(mascotDesigned: false),
      answered: answered,
    ),
  );

  /// Ids of the badges earned so far.
  Set<String> get earnedBadges => {...?_prefs.getStringList(_badgesKey)};

  /// Keeps every badge [record] reached; returns the new ones.
  Future<List<Achievement>> earnBadges(PlayerRecord record) async {
    final earned = earnedBadges;
    final fresh = newlyReached(record, earned);
    if (fresh.isEmpty) return const [];
    await _prefs.setStringList(_badgesKey, [
      ...earned,
      for (final a in fresh) a.id,
    ]);
    notifyListeners();
    return fresh;
  }

  /// Ids of the mascot parts opened so far (core/mascot_parts.dart).
  Set<String> get unlockedParts => {...?_prefs.getStringList(_partsKey)};

  /// Keeps every mascot part [record] opens; returns the new ones.
  Future<List<MascotPart>> unlockParts(PartsRecord record) async {
    final open = unlockedParts;
    final fresh = newlyUnlocked(record, open);
    if (fresh.isEmpty) return const [];
    await _prefs.setStringList(_partsKey, [
      ...open,
      for (final p in fresh) p.id,
    ]);
    notifyListeners();
    return fresh;
  }

  /// The day a store rating was last asked for (core/review_policy.dart).
  int? get reviewAskedDay => _prefs.getInt(_reviewAskedKey);

  Future<void> markReviewAsked(int day) => _prefs.setInt(_reviewAskedKey, day);

  static const _outcomeCodes = {
    Outcome.hit: 'h',
    Outcome.tooHigh: 'o',
    Outcome.tooLow: 'u',
  };

  /// `"geography:85:h"` (category:points:outcome).
  static String _encodeRecord(AnswerRecord r) =>
      '${r.category.name}:${r.points}:${_outcomeCodes[r.outcome]}';

  /// Null for an entry this version cannot read.
  static AnswerRecord? _decodeRecord(String entry) {
    final parts = entry.split(':');
    if (parts.length != 3) return null;
    final category = QuestionCategory.values.asNameMap()[parts[0]];
    final points = int.tryParse(parts[1]);
    final outcome = _outcomeCodes.entries
        .where((e) => e.value == parts[2])
        .map((e) => e.key)
        .firstOrNull;
    if (category == null || points == null || outcome == null) return null;
    return (category: category, points: points, outcome: outcome);
  }
}
