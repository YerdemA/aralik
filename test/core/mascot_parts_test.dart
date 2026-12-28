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
}
