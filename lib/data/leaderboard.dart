import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/archive.dart';
import '../core/community.dart';
import '../core/daily.dart';
import '../core/player_profile.dart';
import '../core/year_awards.dart';
import 'device_key.dart' as device;
import 'net.dart';

/// Optional daily leaderboard (server/leaderboard, a Cloudflare Worker).
///
/// Nothing is sent until the player joins with a nickname: a new player by
/// choosing their name (the name sheet says so), others from the board.
/// After that the
/// five locked intervals of each finished daily set are sent; the server
/// computes the score itself. The badges and statistics of the profile
/// others can open are sent too, unless the player hides it. Each day has its own board, so it starts
/// empty when the day's questions change.
///
/// Joining and sending also carry the device key (data/device_key.dart):
/// the server keeps one account per device, so reinstalling the app gives
/// the same account back and a day cannot be sent twice.

/// Reply of one JSON request: HTTP status and decoded body.
typedef JsonReply = ({int status, Object? body});

/// Sends one JSON request; throws on network failure.
typedef JsonRequest = Future<JsonReply> Function(
  String method,
  Uri uri, [
  Map<String, Object?>? body,
]);

typedef LeaderboardAccount = ({String id, String token, String nickname});

/// One locked daily interval as sent to the server; [low] and [high] are
/// null when time ran out before a guess.
typedef DailyInterval = ({String questionId, int? low, int? high});

/// A row of the board.
@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.points,
    required this.hits,
    this.nickname,
    this.isMe = false,
  });

  final int rank;
  final int points;
  final int hits;

  /// Null for the player's own row outside the top (the app knows it).
  final String? nickname;
  final bool isMe;
}

/// One day's board.
@immutable
class LeaderboardBoard {
  const LeaderboardBoard({
    required this.day,
    required this.players,
    required this.top,
    this.me,
  });

  final int day;

  /// Players who sent a score for [day].
  final int players;

  /// The best players, best first (top 10 until enough have joined).
  final List<LeaderboardEntry> top;

  /// The player's own row, or null without a score on [day].
  final LeaderboardEntry? me;

  /// Whether the player's row is already among [top].
  bool get meInTop => top.any((e) => e.isMe);

  factory LeaderboardBoard.fromJson(Map<String, dynamic> json) {
    final me = json['me'] as Map<String, dynamic>?;
    return LeaderboardBoard(
      day: json['day'] as int,
      players: json['players'] as int,
      top: [
        for (final e in (json['top'] as List).cast<Map<String, dynamic>>())
          LeaderboardEntry(
            rank: e['rank'] as int,
            nickname: e['nickname'] as String,
            points: e['points'] as int,
            hits: e['hits'] as int,
            isMe: e['me'] == true,
          ),
      ],
      me: me == null
          ? null
          : LeaderboardEntry(
              rank: me['rank'] as int,
              points: me['points'] as int,
              hits: me['hits'] as int,
              isMe: true,
            ),
    );
  }
}

enum LeaderboardFailure {
  /// No connection, timeout or the server is unreachable.
  offline,
  nicknameInvalid,
  nicknameBlocked,
  nicknameTaken,
  rateLimited,

  /// The nickname changed less than three days ago
  /// ([LeaderboardException.retryAt] says when it can change again).
  renameWait,

  /// The player whose profile was asked for is not on the server (left).
  playerGone,

  /// The account no longer exists on the server.
  unauthorized,

  /// The server refused the request for good (closed day, wrong set).
  rejected,

  /// Anything else; worth trying again later.
  server,
}

class LeaderboardException implements Exception {
  const LeaderboardException(this.failure, {this.retryAt});

  final LeaderboardFailure failure;

  /// For [LeaderboardFailure.renameWait]: when the nickname may change.
  final DateTime? retryAt;

  @override
  String toString() => 'LeaderboardException($failure)';
}

/// The player's leaderboard account, the intervals of recent daily sets
/// and which of them were sent (shared_preferences).
class LeaderboardStore extends ChangeNotifier {
  LeaderboardStore(
    this._prefs, {
    required this._serviceUri,
    JsonRequest? request,
    Future<String?> Function()? deviceKey,
    String? Function()? look,
    this._ownProfile,
  }) : _look = look ?? _noLook,
       _request = request ?? defaultJsonRequest,
       _deviceKey = deviceKey ?? device.deviceKey;

  /// For development: `--dart-define=LEADERBOARD_URL=https://…/` when the
  /// manifest does not name a server yet.
  static const _definedUrl = String.fromEnvironment('LEADERBOARD_URL');

  static const _idKey = 'lb_id';
  static const _tokenKey = 'lb_token';
  static const _nicknameKey = 'lb_nickname';
  static const _joinLaterKey = 'lb_join_later';
  static const _joinRefusedKey = 'lb_join_refused';
  static const _daysKey = 'lb_days';
  static String _answersKey(int day) => 'lb_answers_$day';
  static const _awardsKey = 'lb_awards';
  static const _firstsKey = 'lb_firsts';
  static const _awardsSeenKey = 'lb_awards_seen';
  static const _profileHiddenKey = 'lb_profile_hidden';
  static const _profileNoticeKey = 'lb_profile_notice';
  static const _profileSentKey = 'lb_profile_sent';
  static const _devicePlayedKey = 'lb_device_played';
  static const _deviceCheckedKey = 'lb_device_checked';
  static String _sentKey(int day) => 'lb_sent_$day';

  /// Days whose intervals are kept, counting back from the newest.
  static const _keepDays = 3;

  final SharedPreferences _prefs;
  final Uri? Function() _serviceUri;
  final JsonRequest _request;
  final Future<String?> Function() _deviceKey;

  /// The player's mascot code, sent with each day's score for the
  /// archive (who led which day, with their mascot).
  final String? Function() _look;
  static String? _noLook() => null;
  final Set<int> _sending = {};

  /// The player's badges and statistics; null (in tests) sends no profile.
  final ({List<String> badges, ProfileStats stats}) Function()? _ownProfile;

  /// The server, or null while the leaderboard is not available.
  Uri? get serviceUri {
    final uri =
        _serviceUri() ??
        (_definedUrl.isEmpty ? null : Uri.tryParse(_definedUrl));
    if (uri == null) return null;
    // Resolve endpoints below the given path, not beside it.
    return uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
  }

  bool get isAvailable => serviceUri != null;

  late bool _wasAvailable = isAvailable;

  /// Call when the server address may have changed (a content sync): tells
  /// listeners when the leaderboard, duels and tournaments appear or go.
  /// On a first launch the address only arrives with the first manifest,
  /// after the home screen is already up.
  void serviceChanged() {
    final available = isAvailable;
    if (available == _wasAvailable) return;
    _wasAvailable = available;
    notifyListeners();
  }

  LeaderboardAccount? get account {
    final id = _prefs.getString(_idKey);
    final token = _prefs.getString(_tokenKey);
    final nickname = _prefs.getString(_nicknameKey);
    if (id == null || token == null || nickname == null) return null;
    return (id: id, token: token, nickname: nickname);
  }

  bool get joined => account != null;

  /// Keeps a locked daily interval, joined or not, so a player who joins
  /// after finishing the set can still send it. Stays on the device.
  Future<void> recordDailyInterval(int day, DailyInterval interval) async {
    final list = [...dailyIntervals(day), interval];
    final days = {..._days, day};
    final newest = days.reduce((a, b) => a > b ? a : b);
    for (final old in days.where((d) => d <= newest - _keepDays).toList()) {
      days.remove(old);
      await _prefs.remove(_answersKey(old));
      await _prefs.remove(_sentKey(old));
    }
    await _prefs.setString(
      _answersKey(day),
      jsonEncode([
        for (final i in list) [i.questionId, i.low, i.high],
      ]),
    );
    await _prefs.setStringList(_daysKey, [for (final d in days) '$d']);
  }

  Set<int> get _days => {
    for (final d in _prefs.getStringList(_daysKey) ?? const <String>[])
      ?int.tryParse(d),
  };

  /// Intervals kept for [day], in order.
  List<DailyInterval> dailyIntervals(int day) {
    final raw = _prefs.getString(_answersKey(day));
    if (raw == null) return const [];
    try {
      return [
        for (final e in (jsonDecode(raw) as List).cast<List<dynamic>>())
          (questionId: e[0] as String, low: e[1] as int?, high: e[2] as int?),
      ];
    } on Object {
      return const [];
    }
  }

  /// Whether this device sent [day]'s set to the server before, by the
  /// server's word (see [checkDevice]): its data was cleared since, so the
  /// set must not be played again.
  bool playedOnDevice(int day) =>
      (_prefs.getStringList(_devicePlayedKey) ?? const []).contains('$day');

  /// After the app's data was cleared there is no account here, yet the
  /// server may know this device. Asks it once a day while not joined:
  /// gets the account back (returns true) and the days the device already
  /// sent. The server stores nothing for a device that never joined.
  /// Never throws; offline it tries again on the next launch.
  Future<bool> checkDevice(int today) =>
      _inAccountTurn(() => _checkDevice(today));

  /// Asking for this device's account, joining and leaving go one at a
  /// time: the server gives a new token each time, so two at once could
  /// leave the older one here.
  Future<void>? _accountTurn;

  Future<T> _inAccountTurn<T>(Future<T> Function() act) {
    final before = _accountTurn;
    final turn = before == null ? act() : before.then((_) => act());
    late final Future<void> done;
    done = turn.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_accountTurn, done)) _accountTurn = null;
    });
    _accountTurn = done;
    return turn;
  }

  /// Set while this phone may hold only a copy of progress that lives on
  /// another one (data/backup.dart): no score goes out and no account is
  /// asked for until the player said where to go on.
  bool paused = false;

  /// This device's key for the server, or null.
  Future<String?> get ownDeviceKey => _deviceKey();

  /// One request for data/backup.dart, with the server's own answer. Throws
  /// [LeaderboardException] only when nothing came back.
  Future<JsonReply> post(String path, Map<String, Object?> body) async {
    final base = serviceUri;
    if (base == null) {
      throw const LeaderboardException(LeaderboardFailure.offline);
    }
    try {
      return await _request('POST', base.resolve(path), body);
    } on Object {
      throw const LeaderboardException(LeaderboardFailure.offline);
    }
  }

  /// Runs [act] while no one joins, leaves or asks for the device's
  /// account.
  Future<T> withAccount<T>(Future<T> Function() act) => _inAccountTurn(act);

  /// Takes over the account that came with the progress from another
  /// phone, in place of this phone's own. Call it in [withAccount].
  Future<void> adoptAccount(LeaderboardAccount account) async {
    await _clearAccount();
    await _prefs.setString(_idKey, account.id);
    await _prefs.setString(_tokenKey, account.token);
    await _prefs.setString(_nicknameKey, account.nickname);
    notifyListeners();
  }

  /// The account went on to another phone, or this phone starts over:
  /// forgets it here, nothing is deleted on the server.
  Future<void> dropAccount() async {
    await _clearAccount();
    await _prefs.remove(_devicePlayedKey);
    await _prefs.remove(_deviceCheckedKey);
    notifyListeners();
  }

  Future<bool> _checkDevice(int today) async {
    if (joined || paused || !isAvailable) return false;
    if (_prefs.getInt(_deviceCheckedKey) == today) return false;
    final key = await _deviceKey();
    if (key == null) return false;
    final Map<String, dynamic> body;
    try {
      body = await _call('POST', 'v1/device', {
        'device': key,
      }) as Map<String, dynamic>;
    } on Object {
      return false;
    }
    await _prefs.setInt(_deviceCheckedKey, today);
    await _prefs.setStringList(_devicePlayedKey, [
      for (final d in (body['days'] as List? ?? const [])) '$d',
    ]);
    final account = body['account'];
    if (account is Map<String, dynamic>) {
      await _prefs.setString(_idKey, account['id'] as String);
      await _prefs.setString(_tokenKey, account['token'] as String);
      await _prefs.setString(_nicknameKey, account['nickname'] as String);
    }
    notifyListeners();
    return account is Map;
  }

  /// Whether [day]'s score reached the server (or was refused for good).
  bool isSent(int day) => _prefs.getBool(_sentKey(day)) ?? false;

  /// Joins with [nickname]. Returns true when the server gave back this
  /// device's earlier account (with its own nickname) instead of making a
  /// new one. Throws [LeaderboardException].
  Future<bool> join(String nickname) {
    final before = joined;
    return _inAccountTurn(() async {
      // The device's account came back while this waited for its turn.
      final own = account;
      if (!before && own != null) return own.nickname != nickname;
      return _join(nickname);
    });
  }

  Future<bool> _join(String nickname) async {
    final reply = await _call('POST', 'v1/register', {
      'nickname': nickname,
      'device': await _deviceKey(),
    });
    final body = reply as Map<String, dynamic>;
    await _prefs.setString(_idKey, body['id'] as String);
    await _prefs.setString(_tokenKey, body['token'] as String);
    await _prefs.setString(_nicknameKey, body['nickname'] as String);
    await _prefs.remove(_joinLaterKey);
    await _prefs.remove(_joinRefusedKey);
    // The join and name sheets say that others can open the profile.
    await _prefs.setBool(_profileNoticeKey, true);
    notifyListeners();
    syncProfile().ignore();
    return body['restored'] == true;
  }

  /// A new player chose a name but could not join then (offline, or the
  /// server's address had not arrived yet): the home screen joins with it
  /// later. Ends when they join or leave.
  bool get joinPending => !joined && (_prefs.getBool(_joinLaterKey) ?? false);

  /// The name the server refused (taken or blocked) while joining later;
  /// it is not tried again, another one is.
  String? get refusedName => _prefs.getString(_joinRefusedKey);

  /// Keeps joining for later, see [joinPending].
  Future<void> joinLater({String? refused}) async {
    if (joined) return;
    await _prefs.setBool(_joinLaterKey, true);
    if (refused != null) await _prefs.setString(_joinRefusedKey, refused);
  }

  /// Changes the nickname. Throws [LeaderboardException].
  Future<void> rename(String nickname) async {
    final reply = await _authed('v1/rename', {'nickname': nickname});
    await _prefs.setString(
      _nicknameKey,
      (reply as Map<String, dynamic>)['nickname'] as String,
    );
    notifyListeners();
  }

  /// Deletes the account and its scores on the server, then forgets it
  /// here. Also calls off [joinPending]. Throws [LeaderboardException]
  /// (except when it is already gone).
  Future<void> leave() => _inAccountTurn(_leave);

  Future<void> _leave() async {
    try {
      await _authed('v1/delete', const {});
    } on LeaderboardException catch (e) {
      if (e.failure != LeaderboardFailure.unauthorized) rethrow;
    }
    await _forgetAccount();
  }

  /// Sends [day]'s five intervals if joined, finished and not sent yet.
  /// Returns whether the score is on the server now. Network failures
  /// leave it for a later try; a refusal is final.
  Future<bool> submit(int day) async {
    if (isSent(day)) return true;
    final intervals = dailyIntervals(day);
    if (!joined ||
        paused ||
        !isAvailable ||
        intervals.length != questionsPerDay ||
        !_sending.add(day)) {
      return false;
    }
    try {
      await _authed('v1/submit', {
        'device': await _deviceKey(),
        'day': day,
        'look': ?_look(),
        'answers': [
          for (final i in intervals)
            {'q': i.questionId, 'low': i.low, 'high': i.high},
        ],
      });
      await _prefs.setBool(_sentKey(day), true);
      notifyListeners();
      return true;
    } on LeaderboardException catch (e) {
      if (e.failure == LeaderboardFailure.rejected) {
        await _prefs.setBool(_sentKey(day), true); // never accepted: stop
      }
      return false;
    } finally {
      _sending.remove(day);
    }
  }

  /// Sends every finished, unsent set of [today] and yesterday (the server
  /// accepts no older days). Never throws.
  Future<void> submitPending(int today) async {
    for (final day in [today - 1, today]) {
      try {
        await submit(day);
      } on Object {
        // try again on the next launch
      }
    }
  }

  /// Reports [name], seen at [place] (`board`, `duel`, `tournament`), to
  /// the server; no account needed. True once the server took it.
  Future<bool> report(String name, String place) async {
    try {
      await _call('POST', 'v1/report', {'name': name, 'place': place});
      return true;
    } on LeaderboardException {
      return false;
    }
  }

  /// Reports a question ([reason]: answer, unclear, outdated or typo); no
  /// account needed. True once the server took it.
  Future<bool> reportQuestion(String questionId, String reason) async {
    try {
      await _call('POST', 'v1/question-report', {
        'question': questionId,
        'reason': reason,
      });
      return true;
    } on LeaderboardException {
      return false;
    }
  }

  /// How everyone did on [day], or null: offline, too few players, or an
  /// older server. Nothing about the player is sent.
  Future<DayCommunity?> fetchCommunity(int day) async {
    try {
      return DayCommunity.fromJson(await _call('GET', 'v1/day/$day/stats'));
    } on LeaderboardException {
      return null;
    }
  }

  /// [day]'s board. Throws [LeaderboardException].
  Future<LeaderboardBoard> fetchBoard(int day) async {
    final id = account?.id;
    final reply = await _call(
      'GET',
      'v1/day/$day${id == null ? '' : '?player=${Uri.encodeQueryComponent(id)}'}',
    );
    try {
      return LeaderboardBoard.fromJson(reply as Map<String, dynamic>);
    } on Object {
      throw const LeaderboardException(LeaderboardFailure.server);
    }
  }

  /// Last week's day leaders and last month's duel podiums. Throws
  /// [LeaderboardException].
  Future<LeaderboardArchive> fetchArchive() async {
    final archive = LeaderboardArchive.fromJson(
      await _call('GET', 'v1/archive'),
    );
    if (archive == null) {
      throw const LeaderboardException(LeaderboardFailure.server);
    }
    return archive;
  }

  /// The player's "Yılın Enleri" medals as last heard from the server, so
  /// they show offline too.
  List<OwnAward> get ownAwards {
    final raw = _prefs.getString(_awardsKey);
    if (raw == null) return const [];
    try {
      return OwnAward.listFrom(jsonDecode(raw));
    } on FormatException {
      return const [];
    }
  }

  /// How many days the player finished first, as last heard from the
  /// server ([refreshFirsts]).
  int get dayFirsts => _prefs.getInt(_firstsKey) ?? 0;

  /// Asks the server for [dayFirsts]. Never throws.
  Future<void> refreshFirsts() async {
    final id = account?.id;
    if (id == null || !isAvailable) return;
    try {
      final reply = await _call(
        'GET',
        'v1/firsts?player=${Uri.encodeQueryComponent(id)}',
      );
      final firsts = (reply as Map)['firsts'] as int;
      // Not if the player left or joined meanwhile.
      if (account?.id != id || firsts == dayFirsts) return;
      await _prefs.setInt(_firstsKey, firsts);
      notifyListeners();
    } on Object {
      // Offline or an older server: the last count stays.
    }
  }

  /// The winners of [year], by default of the last settled one; also
  /// refreshes [ownAwards]. Throws [LeaderboardException].
  Future<YearAwards> fetchAwards({int? year}) async {
    final id = account?.id;
    final query = Uri(
      queryParameters: {'year': ?year?.toString(), 'player': ?id},
    ).query;
    final reply = await _call(
      'GET',
      query.isEmpty ? 'v1/awards' : 'v1/awards?$query',
    );
    final awards = YearAwards.fromJson(reply);
    if (awards == null) {
      throw const LeaderboardException(LeaderboardFailure.server);
    }
    // Not if the player left or joined meanwhile.
    if (id != null && account?.id == id) {
      final mine = jsonEncode((reply as Map)['mine'] ?? const []);
      if (mine != (_prefs.getString(_awardsKey) ?? '[]')) {
        await _prefs.setString(_awardsKey, mine);
        notifyListeners();
      }
    }
    return awards;
  }

  /// The winners to announce at [now], joined or not: those of the year
  /// that just ended, until [markAwardsSeen]. Null when there is nothing
  /// new, also in the first hours of the year, before the server settled
  /// it. Never throws.
  Future<YearAwards?> newAwards(DateTime now) async {
    final year = announcedYear(now);
    if (year == null || !isAvailable) return null;
    if ((_prefs.getInt(_awardsSeenKey) ?? 0) >= year) return null;
    try {
      final awards = await fetchAwards();
      return awards.year == year && awards.winners.isNotEmpty ? awards : null;
    } on Object {
      return null;
    }
  }

  /// The announcement of [year] was shown.
  Future<void> markAwardsSeen(int year) => _prefs.setInt(_awardsSeenKey, year);

  /// What others see of the player called [name]. Throws
  /// [LeaderboardException].
  Future<PlayerProfile> fetchProfile(String name) async {
    final profile = PlayerProfile.fromJson(
      await _call('GET', 'v1/profile?name=${Uri.encodeQueryComponent(name)}'),
    );
    if (profile == null) {
      throw const LeaderboardException(LeaderboardFailure.server);
    }
    return profile;
  }

  /// "Profilimi gizle": others see only the name and the mascot. Stays when
  /// the player leaves, for the next time they join.
  bool get profileHidden => _prefs.getBool(_profileHiddenKey) ?? false;

  /// Whether to tell the player, once, that others can now open their
  /// profile: they joined with a version that sent only the scores.
  bool get profileNoticeDue =>
      joined && isAvailable && !(_prefs.getBool(_profileNoticeKey) ?? false);

  /// The notice was answered; nothing of the profile was sent before.
  Future<void> answerProfileNotice({required bool hide}) async {
    if (hide) await _prefs.setBool(_profileHiddenKey, true);
    await _prefs.setBool(_profileNoticeKey, true);
    notifyListeners();
    await syncProfile();
  }

  /// One profile request at a time, so that an earlier one's answer cannot
  /// undo a later choice.
  Future<void> _profileTurn = Future.value();

  Future<void> _inProfileTurn(Future<void> Function() send) {
    final turn = _profileTurn.then((_) => send());
    _profileTurn = turn.then((_) {}, onError: (_) {});
    return turn;
  }

  /// The profile as it is sent. A hidden one leaves the phone without the
  /// badges and the statistics.
  Map<String, Object?> _profileBody() {
    final own = profileHidden ? null : _ownProfile!();
    return {
      'look': ?_look(),
      if (own == null) 'hidden': true,
      if (own != null) ...{'badges': own.badges, 'stats': own.stats.toJson()},
    };
  }

  /// Sends the profile when it changed since the last time. Never throws;
  /// what could not be sent goes on the next call.
  Future<void> syncProfile() async {
    if (_ownProfile == null) return;
    try {
      await _inProfileTurn(() async {
        if (!joined || paused || !isAvailable || profileNoticeDue) return;
        final body = _profileBody();
        if (_prefs.getString(_profileSentKey) == jsonEncode(body)) return;
        await _sendProfile(body);
      });
    } on Object {
      // Offline or an older server.
    }
  }

  /// Changes "Profilimi gizle". Throws [LeaderboardException] when the
  /// server could not be told; the setting then stays as it was.
  Future<void> setProfileHidden(bool hidden) => _inProfileTurn(() async {
    final before = profileHidden;
    await _prefs.setBool(_profileHiddenKey, hidden);
    try {
      // Showing it again has to be said: without a word the server keeps
      // a profile hidden.
      await _sendProfile({..._profileBody(), 'hidden': hidden});
      await _prefs.setBool(_profileNoticeKey, true); // they know
    } on Object {
      await _prefs.setBool(_profileHiddenKey, before);
      rethrow;
    } finally {
      notifyListeners();
    }
  });

  Future<void> _sendProfile(Map<String, Object?> body) async {
    final reply = await _authed('v1/profile', body);
    // The server remembers a hidden profile after a reinstall.
    final hidden = (reply as Map)['hidden'] == true;
    if (hidden != profileHidden) {
      await _prefs.setBool(_profileHiddenKey, hidden);
      notifyListeners();
    }
    if (joined) {
      await _prefs.setString(_profileSentKey, jsonEncode(_profileBody()));
    }
  }

  Future<Object?> _authed(String path, Map<String, Object?> body) async {
    final a = account;
    if (a == null) {
      throw const LeaderboardException(LeaderboardFailure.unauthorized);
    }
    try {
      return await _call('POST', path, {...body, 'id': a.id, 'token': a.token});
    } on LeaderboardException catch (e) {
      // Deleted on the server (or the database was reset): join again.
      if (e.failure == LeaderboardFailure.unauthorized) await _forgetAccount();
      rethrow;
    }
  }

  Future<void> _forgetAccount() async {
    await _clearAccount();
    notifyListeners();
  }

  Future<void> _clearAccount() async {
    await _prefs.remove(_idKey);
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_nicknameKey);
    await _prefs.remove(_joinLaterKey);
    await _prefs.remove(_joinRefusedKey);
    await _prefs.remove(_awardsKey);
    await _prefs.remove(_firstsKey);
    await _prefs.remove(_profileSentKey);
    for (final d in _days) {
      await _prefs.remove(_sentKey(d));
    }
  }

  Future<Object?> _call(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    final base = serviceUri;
    if (base == null) {
      throw const LeaderboardException(LeaderboardFailure.offline);
    }
    final JsonReply reply;
    try {
      reply = await _request(method, base.resolve(path), body);
    } on Object {
      throw const LeaderboardException(LeaderboardFailure.offline);
    }
    if (reply.status >= 200 && reply.status < 300) return reply.body;
    final error = reply.body is Map ? (reply.body as Map)['error'] : null;
    if (error == 'rename_wait') {
      final at = (reply.body as Map)['retry_at'];
      throw LeaderboardException(
        LeaderboardFailure.renameWait,
        retryAt: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
      );
    }
    throw LeaderboardException(switch ((reply.status, error)) {
      (_, 'invalid_nickname') => LeaderboardFailure.nicknameInvalid,
      (_, 'blocked_nickname') => LeaderboardFailure.nicknameBlocked,
      (_, 'no_player') => LeaderboardFailure.playerGone,
      (_, 'nickname_taken') => LeaderboardFailure.nicknameTaken,
      (429, _) => LeaderboardFailure.rateLimited,
      (401, _) => LeaderboardFailure.unauthorized,
      (400 || 422, _) => LeaderboardFailure.rejected,
      _ => LeaderboardFailure.server,
    });
  }
}

/// JSON over [HttpClient] with short timeouts, through Android's proxy
/// ([newHttpClient]). No package needed.
Future<JsonReply> defaultJsonRequest(
  String method,
  Uri uri, [
  Map<String, Object?>? body,
]) async {
  final client = await newHttpClient();
  try {
    final request = await client.openUrl(method, uri);
    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      request.headers.contentType = ContentType.json;
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close().timeout(const Duration(seconds: 15));
    final text = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 15));
    Object? json;
    try {
      json = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      json = null;
    }
    return (status: response.statusCode, body: json);
  } finally {
    client.close(force: true);
  }
}
