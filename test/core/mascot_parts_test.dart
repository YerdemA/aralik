import 'package:aralik/core/season.dart';
import 'package:aralik/core/scoring.dart';

import 'dart:io';

import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/mascot_look.dart';
import 'package:aralik/core/mascot_parts.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/year_awards.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> _ids(PartsRecord r) => {
  for (final p in newlyUnlocked(r, const {})) p.id,
};

void main() {
  test('every option has a name, every part its own id', () {
    for (final f in MascotFeature.values) {
      expect(AppStrings.mascotOptionNames(f), hasLength(f.options.length));
    }
    expect(mascotParts.map((p) => p.id).toSet(), hasLength(mascotParts.length));
  });

  test('nothing of 1.2.0 was locked', () {
    const before = [2, 3, 5, 5, 4, 4, 4, 6, 5];
    for (final p in mascotParts) {
      if (p.feature.index < before.length) {
        expect(p.option, greaterThanOrEqualTo(before[p.feature.index]));
      }
    }
  });

  test('a new player has none, an open one is not given again', () {
    expect(_ids(const PartsRecord()), isEmpty);
    const r = PartsRecord(player: PlayerRecord(longestStreak: 7));
    expect(_ids(r), {'hair_spiky', 'glasses_heart'});
    expect(newlyUnlocked(r, {'hair_spiky'}).single.id, 'glasses_heart');
  });

  test('fifty days finished first open the mohawk', () {
    expect(_ids(const PartsRecord(dayFirsts: 49)), {
      'hat_cowboy',
      'extra_medal',
      'hat_crown',
    });
    expect(_ids(const PartsRecord(dayFirsts: 50)), contains('hair_mohawk'));
  });

  test('each of the year’s awards opens one part', () {
    for (final kind in AwardKind.values) {
      expect(_ids(PartsRecord(awards: {kind})), hasLength(1), reason: '$kind');
    }
    expect(_ids(const PartsRecord(awards: {AwardKind.gladiator})), {
      'glasses_gladiator',
    });
  });

  List<QuestionResult> set(int points, {bool hit = true}) => [
    for (var i = 0; i < 5; i++) (points: points, hit: hit),
  ];

  test('Ramazan’s parts open by its own sets', () {
    Set<String> ids(Map<int, List<QuestionResult>> sets) =>
        _ids(PartsRecord(ramadanSets: sets));
    Map<int, List<QuestionResult>> every(int n, {int step = 1}) => {
      for (var i = 0; i < n; i++) 99 + i * step: set(10, hit: false),
    };
    expect(ids(every(2)), isEmpty);
    expect(ids(every(3)), {'hat_takke'});
    expect(ids(every(7)), {'hat_takke', 'extra_drum'});
    expect(ids(every(7, step: 2)), {'hat_takke'}, reason: 'not in a row');
    expect(ids(every(10, step: 2)), {'hat_takke', 'extra_lantern'});
    expect(ids(every(19, step: 2)), isNot(contains('outfit_mahya')));
    expect(ids(every(20)), contains('outfit_mahya'));
    expect(ids({99: set(80)}), {'glasses_crescent'});
    expect(
      ids({
        99: [...set(80).take(4), (points: 80, hit: false)],
      }),
      isEmpty,
    );
    final ten = {for (var d = 0; d < 10; d++) 99 + d: set(100)};
    expect(ids(ten), contains('hat_crescentCrown'));
    ten[99] = [...set(100).take(4), (points: 99, hit: true)];
    expect(ids(ten), isNot(contains('hat_crescentCrown')));
  });

  test('opening the app in bayram gives its four parts', () {
    final eid = [
      for (final p in mascotParts)
        if (p.season == Season.eid) p.id,
    ];
    expect(eid, hasLength(4));
    expect(_ids(const PartsRecord(eidVisited: true)), eid.toSet());
  });

  test('the server knows every option', () {
    final sizes = RegExp(r'FULL_SIZES = \[([^\]]*)\]')
        .firstMatch(File('server/leaderboard/src/look.js').readAsStringSync())!
        .group(1)!;
    expect(sizes.split(',').map((s) => int.parse(s.trim())), [
      for (final f in MascotFeature.values) f.options.length,
    ]);
  });
}
