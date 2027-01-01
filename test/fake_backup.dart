import 'dart:io';
import 'dart:math';

import 'package:aralik/data/backup.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The backup half of the server (server/leaderboard/src/backup.js), as
/// much of it as the app can notice.
class FakeBackupServer {
  bool offline = false;

  /// Does the work, but the answer never arrives.
  bool loseAnswer = false;
  final backups = <String, Map<String, Object?>>{};
  final posted = <String>[];
  int _tokens = 0;

  /// The leaderboard account that exists: id, token, device.
  Map<String, Object?>? account;
  int format = 1;

  Future<JsonReply> call(
    String method,
    Uri uri, [
    Map<String, Object?>? body,
  ]) async {
    if (offline) throw const SocketException('offline');
    final action = uri.pathSegments.last;
    if (!uri.path.contains('/v1/backup/')) return _ok({});
    posted.add(action);
    final reply = _answer(action, body!);
    if (loseAnswer) throw const SocketException('lost');
    return reply;
  }

  JsonReply _ok(Map<String, Object?> body) => (status: 200, body: body);
  JsonReply _no(String error, [Map<String, Object?> more = const {}]) =>
      (status: 400, body: {'error': error, ...more});

  JsonReply _answer(String action, Map<String, Object?> b) {
    final device = b['device'];
    switch (action) {
      case 'save':
        final row = backups[b['id']];
        if (row != null && row['key'] != b['key']) return _movedFor(row, b);
        if (backups.values.any(
          (r) => r['id'] != b['id'] && r['code'] == b['code'],
        )) {
          return _no('code_taken');
        }
        backups[b['id']! as String] = {
          ...?row,
          for (final k in ['id', 'key', 'code', 'data', 'summary', 'device'])
            k: b[k],
          'player': (b['player'] as Map?)?['id'],
        };
        return _ok({'saved_at': 1000});
      case 'status':
        final own = b['backup'] as Map?;
        var elsewhere =
            b['player'] != null &&
            account != null &&
            account!['device'] != device;
        if (own == null) return _ok({'backup': null, 'elsewhere': elsewhere});
        final row = backups[own['id']];
        if (row == null) return _ok({'backup': 'gone', 'elsewhere': elsewhere});
        if (row['key'] != own['key']) {
          return _ok({
            'backup': 'moved',
            'can_undo': row['old'] == own['key'],
            'elsewhere': false,
          });
        }
        elsewhere |= row['device'] != device;
        return _ok({'backup': 'ok', 'elsewhere': elsewhere});
      case 'peek' || 'claim':
        final done = backups.values.where(
          (r) => r['key'] == b['key'] && r['code'] == b['code'],
        );
        if (action == 'claim' && done.isNotEmpty) return _hand(done.first, b);
        final from = b['from']! as Map;
        final row = backups.values
            .where(
              (r) => from['code'] != null
                  ? r['code'] == from['code']
                  : from['backup'] != null
                  ? r['key'] == (from['backup'] as Map)['key']
                  : r['device'] == device,
            )
            .firstOrNull;
        if (row == null) {
          final used = backups.values.any((r) => r['oldCode'] == from['code']);
          return _no(from['code'] != null && used ? 'code_used' : 'no_backup');
        }
        if (action == 'peek') {
          return _ok({
            'format': format,
            'saved_at': 1000,
            'summary': row['summary'],
            'account': row['player'] == null ? null : account?['nickname'],
          });
        }
        return _move(row, b);
      case 'undo':
        final old = b['backup']! as Map;
        final row = backups[old['id']]!;
        if (row['key'] == b['key']) return _hand(row, b);
        if (row['old'] != old['key']) return _no('undo_over');
        return _move(row, b, undo: true);
      case 'account':
        return _ok({'account': _give(device)});
      case 'delete':
        backups.remove(b['id']);
        return _ok({'deleted': true});
    }
    return _no('not_found');
  }

  JsonReply _movedFor(Map<String, Object?> row, Map<String, Object?> b) =>
      _no('moved', {'can_undo': row['old'] == b['key']});

  JsonReply _move(
    Map<String, Object?> row,
    Map<String, Object?> b, {
    bool undo = false,
  }) {
    row
      ..['old'] = undo || row['device'] == b['device'] ? null : row['key']
      ..['oldCode'] = row['code']
      ..['key'] = b['key']
      ..['code'] = b['code']
      ..['device'] = b['device'];
    return _hand(row, b);
  }

  JsonReply _hand(Map<String, Object?> row, Map<String, Object?> b) {
    if (b['own'] case final Map own when own['id'] != row['id']) {
      backups.remove(own['id']);
    }
    return _ok({
      'id': row['id'],
      'format': format,
      'saved_at': 1000,
      'data': row['data'],
      'account': row['player'] == null ? null : _give(b['device']),
    });
  }

  Map<String, Object?>? _give(Object? device) {
    if (account == null) return null;
    account!
      ..['device'] = device
      ..['token'] = 'token${++_tokens}';
    return {
      for (final k in ['id', 'token', 'nickname']) k: account![k],
    };
  }
}

/// A phone: its own storage, and the app on it.
class FakePhone {
  FakePhone(this.server, this.device, [Map<String, Object> stored = const {}])
    : _stored = {...stored};

  final FakeBackupServer server;
  final String device;
  Map<String, Object> _stored;
  late SharedPreferences prefs;
  late LeaderboardStore leaderboard;
  late BackupStore backup;
  int reloads = 0;

  /// Opens the app. The mock keeps one storage for all, so each phone puts
  /// its own in first.
  Future<void> open({bool check = true}) async {
    SharedPreferences.setMockInitialValues(_stored);
    SharedPreferences.resetStatic();
    prefs = await SharedPreferences.getInstance();
    leaderboard = LeaderboardStore(
      prefs,
      serviceUri: () => Uri.parse('https://lb.example'),
      request: server.call,
      deviceKey: () async => device,
    );
    backup = BackupStore(
      prefs,
      leaderboard: leaderboard,
      summary: () => (name: 'Kaplan', streak: 7, days: 20, badges: 3),
      reload: () => reloads++,
      now: () => DateTime(2027, 1, 5),
      random: Random(device.hashCode),
    );
    await backup.start();
    if (check) await backup.check();
  }

  /// Leaves the app; what it stored stays.
  Map<String, Object> close() => _stored = {
    for (final key in prefs.getKeys())
      key: switch (prefs.get(key)!) {
        final List<Object?> list => list.cast<String>(),
        final value => value,
      },
  };
}
