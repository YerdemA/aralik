import 'package:aralik/data/backup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_backup.dart';

void main() {
  late FakeBackupServer server;
  const played = <String, Object>{
    'answered': 50,
    'hits': 20,
    'completed_days': ['1', '2'],
    'badges': ['a'],
  };

  setUp(() => server = FakeBackupServer());

  FakePhone phone(String name, [Map<String, Object> stored = const {}]) =>
      FakePhone(server, name * 64, stored);

  Matcher fails(BackupFailure failure) => throwsA(
    isA<BackupException>().having((e) => e.failure, 'failure', failure),
  );

  /// An old phone with a backup; returns its code.
  Future<(FakePhone, String)> backedUp({bool joined = false}) async {
    if (joined) {
      server.account = {
        'id': 'p1',
        'token': 'token0',
        'nickname': 'Kaplan',
        'device': 'a' * 64,
      };
    }
    final old = phone('a', {
      ...played,
      if (joined) ...{
        'lb_id': 'p1',
        'lb_token': 'token0',
        'lb_nickname': 'Kaplan',
      },
    });
    await old.open();
    await old.backup.turnOn();
    final code = old.backup.code!;
    old.close();
    return (old, code);
  }

  test('nothing is sent until it is turned on', () async {
    final p = phone('a', played);
    await p.open();
    await p.backup.save();
    expect(server.posted, isEmpty);
    await p.backup.turnOn();
    expect(server.posted, ['save']);
    expect(p.backup.code, hasLength(12));
    await p.backup.save();
    expect(server.posted, ['save'], reason: 'nothing changed');
    await p.prefs.setInt('answered', 51);
    expect(p.backup.isBehind, isTrue);
    await p.backup.save();
    expect(p.backup.isBehind, isFalse);
  });

  test('turned on offline, the code appears with the first backup', () async {
    final p = phone('a', played);
    await p.open();
    server.offline = true;
    await expectLater(p.backup.turnOn(), fails(BackupFailure.offline));
    expect(p.backup.isOn, isTrue);
    expect(p.backup.code, isNull);
    server.offline = false;
    await p.backup.save();
    expect(p.backup.code, isNotNull);
  });

  test('the progress and the account move, the old phone closes', () async {
    final (old, code) = await backedUp(joined: true);
    final next = phone('b', {
      'answered': 5,
      'hits': 5,
      'completed_days': ['3'],
    });
    await next.open();
    final preview = await next.backup.peek(CodeSource(code));
    expect((preview.streak, preview.account), (7, 'Kaplan'));
    expect(await next.backup.take(CodeSource(code)), isTrue);
    expect(next.prefs.getInt('answered'), 50);
    expect(next.prefs.getStringList('completed_days'), ['1', '2', '3']);
    expect(next.leaderboard.account?.token, 'token1');
    expect(next.backup.code, isNot(code));
    expect(next.reloads, 1);
    await next.backup.save();
    next.close();

    await old.open();
    expect(old.backup.place, BackupPlace.moved);
    expect(old.backup.canUndo, isTrue);
    expect(old.leaderboard.paused, isTrue);
    old.close();

    final third = phone('c');
    await third.open();
    await expectLater(
      third.backup.peek(CodeSource(code)),
      fails(BackupFailure.codeUsed),
    );
  });

  test('a lost answer: the same move is finished, by hand or later', () async {
    for (final later in [false, true]) {
      server = FakeBackupServer();
      final (_, code) = await backedUp(joined: true);
      final next = phone('b');
      await next.open();
      server.loseAnswer = true;
      await expectLater(
        next.backup.take(CodeSource(code)),
        fails(BackupFailure.offline),
      );
      server.loseAnswer = false;
      if (later) {
        next.close();
        await next.open();
        expect(next.backup.arrivedLate, isTrue);
      } else {
        expect(await next.backup.take(CodeSource(code)), isTrue);
      }
      expect(next.prefs.getInt('answered'), 50);
      expect(next.backup.place, BackupPlace.here);
    }
  });

  test('another code after a lost answer does not lose the first', () async {
    final (_, code) = await backedUp();
    final next = phone('b');
    await next.open();
    server.loseAnswer = true;
    await expectLater(
      next.backup.take(CodeSource(code)),
      fails(BackupFailure.offline),
    );
    server.loseAnswer = false;
    await expectLater(
      next.backup.take(const CodeSource('AAAAAAAAAAAA')),
      fails(BackupFailure.noBackup),
    );
    expect(next.prefs.getInt('answered'), 50);
  });

  test('closed while writing: the next start finishes', () async {
    final (_, code) = await backedUp();
    final next = phone('b');
    await next.open();
    await next.backup.take(CodeSource(code));
    final row = server.backups.values.single;
    // As if only the answer had been stored.
    final half = phone('b', {
      'bk_restore':
          '{"id":"${row['id']}","key":"${row['key']}","code":"${row['code']}",'
          '"saved_at":1000,"format":1,"data":"${row['data']}","account":null}',
    });
    await half.open();
    expect(half.prefs.getInt('answered'), 50);
    expect(half.prefs.containsKey('bk_restore'), isFalse);
    expect(half.backup.code, row['code']);
  });

  test('the old phone takes it back', () async {
    final (old, code) = await backedUp(joined: true);
    final thief = phone('b');
    await thief.open();
    await thief.backup.take(CodeSource(code));
    thief.close();
    await old.open();
    await old.backup.undo();
    expect(old.backup.place, BackupPlace.here);
    expect(old.leaderboard.paused, isFalse);
    expect(old.leaderboard.account?.token, 'token2');
    old.close();
    await thief.open();
    expect(thief.backup.place, BackupPlace.moved);
    expect(thief.backup.canUndo, isFalse);
  });

  test('starting over on the closed phone keeps its settings', () async {
    final (old, code) = await backedUp(joined: true);
    final next = phone('b');
    await next.open();
    await next.backup.take(CodeSource(code));
    next.close();
    await old.open();
    await old.prefs.setString('theme_mode', 'dark');
    await old.backup.startOver();
    expect(old.prefs.containsKey('answered'), isFalse);
    expect(old.prefs.getString('theme_mode'), 'dark');
    expect(old.leaderboard.joined, isFalse);
    expect(old.backup.place, BackupPlace.here);
    expect(server.backups, hasLength(1), reason: 'the other phone keeps it');
  });

  test(
    'a copy by the phone maker\'s backup sends nothing until told',
    () async {
      for (final withBackup in [true, false]) {
        server = FakeBackupServer();
        final (old, _) = await backedUp(joined: true);
        await old.open();
        if (!withBackup) await old.backup.turnOff();
        final copy = phone('b', old.close());
        await copy.open(check: false);
        expect(copy.leaderboard.paused, isTrue, reason: 'known offline too');
        await copy.backup.check();
        expect(copy.backup.place, BackupPlace.copied);
        await copy.backup.takeCopy();
        expect(copy.backup.place, BackupPlace.here);
        expect(copy.leaderboard.paused, isFalse);
        expect(copy.prefs.getInt('answered'), 50);
        expect(server.account!['device'], 'b' * 64);
      }
    },
  );

  test('installed again on the same phone, its backup is offered', () async {
    await backedUp();
    final again = phone('a');
    await again.open();
    expect((await again.backup.offer())?.days, 20);
    await again.backup.declineOffer();
    expect(await again.backup.offer(), isNull);
    expect(await again.backup.findOwn(), isNotNull);
    await again.backup.take(const DeviceSource());
    expect(again.prefs.getInt('answered'), 50);
  });

  test('a newer app\'s backup is not taken', () async {
    final (_, code) = await backedUp();
    server.format = 2;
    final next = phone('b');
    await next.open();
    await expectLater(
      next.backup.peek(CodeSource(code)),
      fails(BackupFailure.updateApp),
    );
  });

  test('a new code ends the old; deleting leaves the phone as it is', () async {
    final (p, code) = await backedUp();
    await p.open();
    await p.backup.renewCode();
    expect(p.backup.code, isNot(code));
    expect(server.backups.values.single['code'], p.backup.code);
    await p.backup.turnOff();
    expect(server.backups, isEmpty);
    expect(p.backup.isOn, isFalse);
    expect(p.prefs.getInt('answered'), 50);
  });
}
