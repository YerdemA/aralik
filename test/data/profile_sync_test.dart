import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/player_profile.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late List<Map<String, Object?>> sent; // bodies of v1/profile
  late JsonReply Function(Map<String, Object?> body) reply;
  late List<String> badges;

  const stats = ProfileStats(
    days: 3,
    longestStreak: 2,
    average: 210,
    best: 300,
    answered: 20,
    hits: 13,
    duels: 4,
    duelsWon: 1,
    tournamentsWon: 0,
  );

  /// A joined player; [noticed] is false for one who joined with 1.2.0.
  Future<LeaderboardStore> joined({bool noticed = true}) async {
    SharedPreferences.setMockInitialValues({
      'lb_id': 'p1',
      'lb_token': 'secret',
      'lb_nickname': 'Kaplan',
      if (noticed) 'lb_profile_notice': true,
    });
    prefs = await SharedPreferences.getInstance();
    return LeaderboardStore(
      prefs,
      serviceUri: () => Uri.parse('https://lb.example/'),
      request: (method, uri, [body]) async {
        if (uri.path == '/v1/register') {
          return (
            status: 201,
            body: {'id': 'p2', 'token': 's', 'nickname': 'Aslan'},
          );
        }
        if (uri.path != '/v1/profile') return (status: 200, body: {});
        sent.add({...?body});
        return reply(body!);
      },
      deviceKey: () async => null,
      look: () => '011100000',
      ownProfile: () => (badges: badges, stats: stats),
    );
  }

  setUp(() {
    sent = [];
    badges = ['days_1'];
    reply = (body) => (status: 200, body: {'hidden': body['hidden'] == true});
  });

  test('sends the profile once, and again when it changed', () async {
    final s = await joined();
    await s.syncProfile();
    await s.syncProfile();
    expect(sent, [
      {
        'look': '011100000',
        'badges': ['days_1'],
        'stats': stats.toJson(),
        'id': 'p1',
        'token': 'secret',
      },
    ]);
    badges = ['days_1', 'mascot'];
    await s.syncProfile();
    expect(sent, hasLength(2));
  });

  test('offline it goes on the next call', () async {
    final s = await joined();
    reply = (_) => throw Exception('offline');
    await s.syncProfile();
    reply = (_) => (status: 200, body: {'hidden': false});
    await s.syncProfile();
    await s.syncProfile();
    expect(sent, hasLength(2));
  });

  test('nothing is sent before the notice is answered', () async {
    final s = await joined(noticed: false);
    expect(s.profileNoticeDue, isTrue);
    await s.syncProfile();
    expect(sent, isEmpty);
    await s.answerProfileNotice(hide: true);
    expect(s.profileNoticeDue, isFalse);
    expect(sent.single, {
      'look': '011100000',
      'hidden': true,
      'id': 'p1',
      'token': 'secret',
    });
  });

  test('joining says it, so no notice; the profile goes at once', () async {
    final s = await joined(noticed: false);
    await s.leave();
    await s.join('Aslan');
    expect(s.profileNoticeDue, isFalse);
    await s.syncProfile();
    expect(sent.single['id'], 'p2');
  });

  test('hiding and showing', () async {
    final s = await joined();
    await s.setProfileHidden(true);
    expect(s.profileHidden, isTrue);
    expect(sent.last.keys, isNot(contains('stats')));
    await s.syncProfile(); // nothing new
    expect(sent, hasLength(1));
    await s.setProfileHidden(false);
    expect(s.profileHidden, isFalse);
    expect(sent.last['hidden'], isFalse);
    expect(sent.last['stats'], stats.toJson());
    await s.syncProfile();
    expect(sent, hasLength(2));
  });

  test('hiding that did not reach the server is taken back', () async {
    final s = await joined();
    reply = (_) => throw Exception('offline');
    await expectLater(
      s.setProfileHidden(true),
      throwsA(isA<LeaderboardException>()),
    );
    expect(s.profileHidden, isFalse);
  });

  test('a reinstalled app hears that the profile is hidden', () async {
    final s = await joined();
    reply = (_) => (status: 200, body: {'hidden': true});
    await s.syncProfile();
    expect(s.profileHidden, isTrue);
    await s.syncProfile();
    expect(sent, hasLength(1));
  });

  test('a choice made while the profile is on its way stands', () async {
    final s = await joined();
    final sync = s.syncProfile();
    await Future.wait([sync, s.setProfileHidden(true)]);
    expect(s.profileHidden, isTrue);
    expect(sent.last['hidden'], isTrue);
  });

  test('every badge id is one the server takes, and all of them fit', () {
    // cleanBadges in server/leaderboard/src/profiles.js.
    final id = RegExp(r'^[a-z0-9_]{1,40}$');
    expect([
      for (final a in achievements)
        if (!id.hasMatch(a.id)) a.id,
    ], isEmpty);
    // Its 4096 bytes a request, with room for the account and numbers.
    expect(achievements.map((a) => a.id).join('","').length, lessThan(3000));
  });
}
