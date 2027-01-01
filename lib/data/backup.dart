import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/daily.dart';
import '../core/progress.dart';
import 'leaderboard.dart';

/// Where the progress to bring here is found.
sealed class BackupSource {
  const BackupSource();
  Map<String, Object?> toJson();
}

/// The code typed from another phone.
class CodeSource extends BackupSource {
  const CodeSource(this.code);
  final String code;
  @override
  Map<String, Object?> toJson() => {'code': code};
}

/// This phone, before the app was deleted and installed again.
class DeviceSource extends BackupSource {
  const DeviceSource();
  @override
  Map<String, Object?> toJson() => {'device': true};
}

/// The copy the phone's own backup brought along from another phone.
class _CopySource extends BackupSource {
  const _CopySource(this.id, this.key);
  final String id;
  final String key;
  @override
  Map<String, Object?> toJson() => {
    'backup': {'id': id, 'key': key},
  };
}

/// What a code brings, shown before anything moves.
@immutable
class BackupPreview {
  const BackupPreview({
    required this.savedAt,
    required this.streak,
    required this.days,
    required this.badges,
    this.name,
    this.account,
  });

  final DateTime savedAt;
  final String? name;
  final int streak;
  final int days;
  final int badges;

  /// The leaderboard account that comes along, by its name.
  final String? account;
}

enum BackupFailure {
  offline,

  /// No backup has this code.
  noBackup,

  /// The code was used already.
  codeUsed,

  /// The backup is from a newer version of the app.
  updateApp,

  /// Moved too often lately.
  moveLimit,
  rateLimited,

  /// Too late to take it back.
  undoOver,
  server,
}

class BackupException implements Exception {
  const BackupException(this.failure);
  final BackupFailure failure;
  @override
  String toString() => 'BackupException($failure)';
}

/// Where this phone's progress stands.
enum BackupPlace {
  /// It lives here.
  here,

  /// It went on to another phone; this one is closed until the player
  /// takes it back or starts over.
  moved,

  /// The phone's own backup copied it from another phone, where it still
  /// lives.
  copied,
}

/// The backup of the player's progress and its way to another phone
/// (server/leaderboard/src/backup.js). Nothing is sent until the player
/// turns it on, except that a phone without progress asks once whether the
/// server has a backup of it, like [LeaderboardStore.checkDevice].
///
/// This phone makes the backup's id, key and transfer code; the server
/// keeps hashes of the last two. Progress lives on one phone: whoever
/// enters the code gets a new key, and this phone's stops working.
class BackupStore extends ChangeNotifier {
  BackupStore(
    this._prefs, {
    required this._leaderboard,
    required this._summary,
    required this._reload,
    DateTime Function()? now,
    Random? random,
  }) : _now = now ?? DateTime.now,
       _random = random ?? Random.secure();

  static const _idKey = 'bk_id';
  static const _keyKey = 'bk_key';
  static const _codeKey = 'bk_code';
  static const _savedAtKey = 'bk_saved_at';
  static const _savedKey = 'bk_saved';
  static const _askedKey = 'bk_asked';
  static const _offerKey = 'bk_offer_declined';
  static const _stateKey = 'bk_state';
  static const _phoneKey = 'bk_phone';
  static const _nextKey = 'bk_next';
  static const _restoreKey = 'bk_restore';

  final SharedPreferences _prefs;
  final LeaderboardStore _leaderboard;

  /// Name, streak, finished days and badges, for the preview.
  final ({String? name, int streak, int days, int badges}) Function() _summary;

  /// Makes the other stores read what was written under them.
  final void Function() _reload;
  final DateTime Function() _now;
  final Random _random;

  bool get isAvailable => _leaderboard.isAvailable;

  /// This phone's own leaderboard account, by its name.
  String? get accountName => _leaderboard.account?.nickname;

  /// Whether the player turned the backup on.
  bool get isOn => _prefs.containsKey(_idKey);

  /// The transfer code, once the server has the backup it opens.
  String? get code => savedAt == null ? null : _prefs.getString(_codeKey);

  DateTime? get savedAt => switch (_prefs.getInt(_savedAtKey)) {
    final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
    null => null,
  };

  /// Something changed since the last backup.
  bool get isBehind => isOn && _prefs.getString(_savedKey) != _mark(_own());

  BackupPlace get place => switch (_prefs.getString(_stateKey)) {
    'moved' || 'moved_undo' => BackupPlace.moved,
    'copied' => BackupPlace.copied,
    _ => BackupPlace.here,
  };

  /// Whether this phone may still take moved progress back.
  bool get canUndo => _prefs.getString(_stateKey) == 'moved_undo';

  /// A move whose answer had been lost came through in [check]: the home
  /// screen says so and clears it.
  bool arrivedLate = false;

  /// Whether the one question, to back up or not, was asked.
  bool get asked => _prefs.getBool(_askedKey) ?? false;
  Future<void> markAsked() => _prefs.setBool(_askedKey, true);

  bool get _offerDeclined => _prefs.getBool(_offerKey) ?? false;
  Future<void> declineOffer() => _prefs.setBool(_offerKey, true);

  Progress _own() => {
    for (final key in _prefs.getKeys())
      if (isCarried(key)) key: ?_value(key),
  };

  Object? _value(String key) {
    final value = _prefs.get(key);
    return value is List ? value.cast<String>() : value;
  }

  /// Tells one state of the progress from another (FNV-1a).
  static String _mark(Progress progress) => _hash(progressJson(progress));

  static String _hash(String text) {
    var a = 0x811c9dc5, b = 0x01000193;
    for (final unit in text.codeUnits) {
      a = ((a ^ unit) * 0x01000193) & 0xffffffff;
      b = ((b + unit) * 0x01000193 ^ a) & 0xffffffff;
    }
    return '${text.length}:$a:$b';
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  String _newCode() => [
    for (var i = 0; i < codeLength; i++)
      codeLetters[_random.nextInt(codeLetters.length)],
  ].join();

  /// One request at a time: a save must not cross a move.
  Future<void> _turn = Future.value();
  Future<T> _inTurn<T>(Future<T> Function() act) {
    final result = Completer<T>();
    _turn = _turn.then((_) async {
      try {
        result.complete(await act());
      } on Object catch (e, s) {
        result.completeError(e, s);
      }
    });
    return result.future;
  }

  Future<Map<String, dynamic>> _post(
    String action,
    Map<String, Object?> body,
  ) async {
    final account = _leaderboard.account;
    final JsonReply reply;
    try {
      reply = await _leaderboard.post('v1/backup/$action', {
        ...body,
        'device': ?await _leaderboard.ownDeviceKey,
        if (account != null)
          'player': {'id': account.id, 'token': account.token},
      });
    } on LeaderboardException {
      throw const BackupException(BackupFailure.offline);
    }
    final json = reply.body;
    if (reply.status == 200 && json is Map<String, dynamic>) return json;
    final error = json is Map ? json['error'] : null;
    if (error == 'moved') {
      throw _Moved(canUndo: (json as Map)['can_undo'] == true);
    }
    if (error == 'code_taken') throw const _CodeTaken();
    throw BackupException(switch (error) {
      'no_backup' => BackupFailure.noBackup,
      'code_used' => BackupFailure.codeUsed,
      'update_app' => BackupFailure.updateApp,
      'move_limit' => BackupFailure.moveLimit,
      'rate_limited' => BackupFailure.rateLimited,
      'undo_over' => BackupFailure.undoOver,
      _ => BackupFailure.server,
    });
  }

  // Keeping the backup

  /// Turns the backup on and sends the first one. Offline it stays on and
  /// goes later; [code] appears then.
  Future<void> turnOn() => _inTurn(() async {
    await markAsked();
    if (!isOn) {
      await _prefs.setString(_idKey, _hex(16));
      await _prefs.setString(_keyKey, _hex(32));
      await _prefs.setString(_codeKey, _newCode());
      notifyListeners();
    }
    await _save();
  });

  /// Sends the progress if it changed. Never throws.
  Future<void> save() => _inTurn(() async {
    try {
      await _save();
    } on BackupException {
      // The next call tries again.
    }
  });

  /// As [save], but tells why it could not. The code screen opens with it.
  Future<void> saveNow() => _inTurn(_save);

  Future<void> _save({String? newCode}) async {
    if (!isOn || !isAvailable || place != BackupPlace.here) return;
    if (_leaderboard.paused) return; // first find out where it lives
    final own = _own();
    final mark = _mark(own);
    if (newCode == null && _prefs.getString(_savedKey) == mark) return;
    final summary = _summary();
    var code = newCode ?? _prefs.getString(_codeKey)!;
    Map<String, Object?> body() => {
      'id': _prefs.getString(_idKey),
      'key': _prefs.getString(_keyKey),
      'code': code,
      'format': progressFormat,
      'data': packProgress(own),
      'summary': {
        'name': summary.name,
        'streak': summary.streak,
        'days': summary.days,
        'badges': summary.badges,
      },
    };
    try {
      Map<String, dynamic> reply;
      try {
        reply = await _post('save', body());
      } on _CodeTaken {
        code = _newCode();
        reply = await _post('save', body());
      }
      await _prefs.setString(_codeKey, code);
      await _prefs.setInt(_savedAtKey, reply['saved_at'] as int);
      await _prefs.setString(_savedKey, mark);
      notifyListeners();
    } on _Moved catch (e) {
      await _close(canUndo: e.canUndo);
    }
  }

  /// Ends the old code and makes another.
  Future<void> renewCode() => _inTurn(() => _save(newCode: _newCode()));

  /// "Yedeği sil": gone from the server, the code with it. The progress
  /// stays on the phone.
  Future<void> turnOff() => _inTurn(() async {
    if (!isOn) return;
    try {
      await _post('delete', {
        'id': _prefs.getString(_idKey),
        'key': _prefs.getString(_keyKey),
      });
    } on _Moved catch (e) {
      return _close(canUndo: e.canUndo);
    } on BackupException catch (e) {
      if (e.failure != BackupFailure.noBackup) rethrow;
    }
    await _forget();
    notifyListeners();
  });

  Future<void> _forget() async {
    for (final key in [_idKey, _keyKey, _codeKey, _savedAtKey, _savedKey]) {
      await _prefs.remove(key);
    }
  }

  // Where the progress lives

  /// Call before anything is sent: a copy on another phone is often known
  /// without asking. Finishes a move the app was closed in.
  Future<void> start() => _inTurn(() async {
    if (_prefs.getString(_restoreKey) != null) await _apply();
    final other = await _otherPhone();
    // A move begun on the phone this was copied from is not this one's.
    if (other) await _prefs.remove(_nextKey);
    _leaderboard.paused = place != BackupPlace.here || (_hasOwner && other);
  });

  bool get _hasOwner => isOn || _leaderboard.joined;

  /// Whether what is stored here was written on another phone.
  Future<bool> _otherPhone() async {
    final written = _prefs.getString(_phoneKey);
    if (written == null) return false;
    final key = await _leaderboard.ownDeviceKey;
    return key != null && _hash(key) != written;
  }

  /// Notes that the progress lives on this phone.
  Future<void> _settle() async {
    final key = await _leaderboard.ownDeviceKey;
    if (key != null) await _prefs.setString(_phoneKey, _hash(key));
    await _prefs.remove(_stateKey);
    _leaderboard.paused = false;
  }

  Future<void> _close({required bool canUndo}) async {
    await _prefs.setString(_stateKey, canUndo ? 'moved_undo' : 'moved');
    _leaderboard.paused = true;
    notifyListeners();
  }

  /// Asks the server whether the progress still lives here; sets [place].
  /// Also repeats a move whose answer got lost. Never throws.
  Future<void> check() => _inTurn(() async {
    if (!isAvailable) return;
    try {
      if (_prefs.getString(_nextKey) != null) {
        await _sendMove();
        arrivedLate = true;
        notifyListeners();
      }
    } on BackupException catch (e) {
      if (e.failure == BackupFailure.offline) return;
    }
    if (!_hasOwner) {
      if (place == BackupPlace.here) await _settle();
      return;
    }
    try {
      final reply = await _post('status', {
        if (isOn)
          'backup': {
            'id': _prefs.getString(_idKey),
            'key': _prefs.getString(_keyKey),
          },
      });
      switch (reply['backup']) {
        case 'moved':
          return await _close(canUndo: reply['can_undo'] == true);
        case 'gone' when savedAt != null:
          // Deleted after a long time unused: the player is asked again.
          await _forget();
          await _prefs.remove(_askedKey);
      }
      if (reply['elsewhere'] == true) {
        await _prefs.setString(_stateKey, 'copied');
        _leaderboard.paused = true;
      } else {
        await _settle();
      }
      notifyListeners();
    } on BackupException {
      // Offline, or an older server: as it was.
    }
  });

  // Moving

  /// What [source] would bring. Throws [BackupException].
  Future<BackupPreview> peek(BackupSource source) => _inTurn(() async {
    final reply = await _post('peek', {'from': source.toJson()});
    if ((reply['format'] as int) > progressFormat) {
      throw const BackupException(BackupFailure.updateApp);
    }
    final summary = reply['summary'] as Map;
    return BackupPreview(
      savedAt: DateTime.fromMillisecondsSinceEpoch(reply['saved_at'] as int),
      name: summary['name'] as String?,
      streak: summary['streak'] as int,
      days: summary['days'] as int,
      badges: summary['badges'] as int,
      account: reply['account'] as String?,
    );
  });

  /// The backup this phone had before the app was installed again, when
  /// there is nothing on it now and the player did not turn it down.
  /// Never throws.
  Future<BackupPreview?> offer() async {
    if (_offerDeclined) return null;
    return findOwn();
  }

  bool _noneOfOwn = false;

  /// As [offer], also after it was turned down: for the player who comes
  /// looking for their progress.
  Future<BackupPreview?> findOwn() async {
    if (_noneOfOwn || isOn || !isAvailable) return null;
    try {
      return await peek(const DeviceSource());
    } on BackupException catch (e) {
      _noneOfOwn = e.failure == BackupFailure.noBackup;
      return null;
    }
  }

  /// Brings the progress of [source] here. The phone it lived on closes its
  /// copy. Returns false when part of it could not be read. Throws
  /// [BackupException]; the progress then stays where it was, or comes with
  /// the next [check].
  Future<bool> take(BackupSource source) => _inTurn(() async {
    final from = source.toJson();
    if (_prefs.getString(_nextKey) case final plan?) {
      // The move before this one may have gone through without an answer.
      // Asking anew would lose it, so that one is asked again first.
      final same =
          jsonEncode((jsonDecode(plan) as Map)['from']) == jsonEncode(from);
      try {
        final whole = await _sendMove();
        if (same) return whole;
      } on BackupException catch (e) {
        if (same || e.failure == BackupFailure.offline) rethrow;
      }
    }
    await _planMove('claim', {'from': from});
    return _sendMove();
  });

  /// Finishes a move whose answer got lost, as [take] would. Null when there
  /// is none, or it did not go through after all. Throws when the server
  /// cannot be reached.
  Future<bool?> finish() => _inTurn(() async {
    if (_prefs.getString(_nextKey) == null) return null;
    try {
      return await _sendMove();
    } on BackupException catch (e) {
      if (e.failure == BackupFailure.offline) rethrow;
      return null;
    }
  });

  /// Makes this phone, which only has a copy, the one to go on with.
  Future<bool> takeCopy() => _inTurn(() async {
    if (isOn) {
      final copy = _CopySource(
        _prefs.getString(_idKey)!,
        _prefs.getString(_keyKey)!,
      );
      if (_prefs.getString(_nextKey) == null) {
        await _planMove('claim', {'from': copy.toJson()});
      }
      return _sendMove();
    }
    // No backup: only the account has to follow.
    final reply = await _post('account', const {});
    await _leaderboard.withAccount(() async {
      if (_account(reply['account']) case final account?) {
        await _leaderboard.adoptAccount(account);
      }
    });
    await _settle();
    notifyListeners();
    return true;
  });

  /// "Bunu ben yapmadım, geri al". Throws [BackupException].
  Future<bool> undo() => _inTurn(() async {
    final plan = _prefs.getString(_nextKey);
    if (plan != null && (jsonDecode(plan) as Map)['action'] == 'undo') {
      return _sendMove();
    }
    await _planMove('undo', {
      'backup': {
        'id': _prefs.getString(_idKey),
        'key': _prefs.getString(_keyKey),
      },
    });
    return _sendMove();
  });

  /// The move is written down with its new key and code before it is sent,
  /// so that asking again after a lost answer is the same request.
  Future<void> _planMove(String action, Map<String, Object?> body) =>
      _prefs.setString(
        _nextKey,
        jsonEncode({
          'action': action,
          'key': _hex(32),
          'code': _newCode(),
          ...body,
        }),
      );

  Future<bool> _sendMove() async {
    final plan =
        jsonDecode(_prefs.getString(_nextKey)!) as Map<String, dynamic>;
    final action = plan.remove('action') as String;
    try {
      final done = await _leaderboard.withAccount(() async {
        final reply = await _post(action, {
          ...plan,
          'format': progressFormat,
          if (isOn && action == 'claim')
            'own': {
              'id': _prefs.getString(_idKey),
              'key': _prefs.getString(_keyKey),
            },
        });
        // All of it first, in one piece: closing the app from here on only
        // puts the rest off to the next start.
        await _prefs.setString(
          _restoreKey,
          jsonEncode({...reply, 'key': plan['key'], 'code': plan['code']}),
        );
        return _apply();
      });
      notifyListeners();
      return done;
    } on _Moved {
      await _prefs.remove(_nextKey);
      throw const BackupException(BackupFailure.codeUsed);
    } on BackupException catch (e) {
      // Without an answer the server may have moved it: [check] asks again.
      if (e.failure != BackupFailure.offline &&
          e.failure != BackupFailure.server) {
        await _prefs.remove(_nextKey);
      }
      rethrow;
    }
  }

  static LeaderboardAccount? _account(Object? json) =>
      json is! Map || json['id'] is! String || json['token'] is! String
      ? null
      : (
          id: json['id'] as String,
          token: json['token'] as String,
          nickname: json['nickname'] as String,
        );

  /// Writes what a move brought; safe to repeat. False when part of it
  /// could not be read.
  Future<bool> _apply() async {
    final got =
        jsonDecode(_prefs.getString(_restoreKey)!) as Map<String, dynamic>;
    final unpacked = unpackProgress(got['data'] as String);
    if (_account(got['account']) case final account?) {
      await _leaderboard.adoptAccount(account);
    }
    if (unpacked != null) {
      final own = _own();
      final merged = mergeProgress(
        moved: unpacked.progress,
        own: own,
        today: dayIndexFor(_now()),
      );
      for (final key in own.keys) {
        if (!merged.containsKey(key)) await _prefs.remove(key);
      }
      for (final MapEntry(:key, :value) in merged.entries) {
        await switch (value) {
          final bool v => _prefs.setBool(key, v),
          final int v => _prefs.setInt(key, v),
          final String v => _prefs.setString(key, v),
          _ => _prefs.setStringList(key, (value as List).cast<String>()),
        };
      }
    }
    await _prefs.setString(_idKey, got['id'] as String);
    await _prefs.setString(_keyKey, got['key'] as String);
    await _prefs.setString(_codeKey, got['code'] as String);
    await _prefs.setInt(_savedAtKey, got['saved_at'] as int);
    await _prefs.remove(_savedKey); // joined with this phone's: send it
    await markAsked();
    await _settle();
    await _prefs.remove(_nextKey);
    await _prefs.remove(_restoreKey);
    _reload();
    return unpacked != null && !unpacked.damaged;
  }

  /// "Bu telefonda yeni başla": the closed or copied progress goes from
  /// this phone; the other one keeps it. Settings stay.
  Future<void> startOver() => _inTurn(() async {
    await _leaderboard.withAccount(_leaderboard.dropAccount);
    for (final key in _prefs.getKeys().toList()) {
      if (isErasedOnFreshStart(key)) await _prefs.remove(key);
    }
    await _forget();
    await _prefs.remove(_nextKey);
    await _prefs.remove(_askedKey);
    await _settle();
    _reload();
    notifyListeners();
  });
}

class _Moved implements Exception {
  const _Moved({required this.canUndo});
  final bool canUndo;
}

class _CodeTaken extends BackupException {
  const _CodeTaken() : super(BackupFailure.server);
}
