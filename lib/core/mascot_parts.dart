import 'package:flutter/foundation.dart';

import '../data/question.dart';
import 'achievements.dart';
import 'daily.dart';
import 'mascot_look.dart';
import 'scoring.dart';
import 'season.dart';
import 'strings.dart';
import 'year_awards.dart';

/// Mascot parts that open once a goal is reached: the look of a loyal or a
/// winning player. Pure rules; which ones are open is kept in StatsStore,
/// and an open part stays open. Every other option is free.

/// Everything the goals look at.
@immutable
class PartsRecord {
  const PartsRecord({
    this.player = const PlayerRecord(),
    this.dayFirsts = 0,
    this.awards = const {},
    this.ramadanSets = const {},
    this.eidVisited = false,
  });

  /// The player's own history, on the device.
  final PlayerRecord player;

  /// Days finished first on the leaderboard, by the server's count.
  final int dayFirsts;

  /// "Yılın Enleri" won, in any year.
  final Set<AwardKind> awards;

  /// Results of each finished Ramazan set by day index, of any year.
  final Map<int, List<QuestionResult>> ramadanSets;

  /// The app was opened during a bayram.
  final bool eidVisited;
}

@immutable
class MascotPart {
  MascotPart(
    this.feature,
    Enum option,
    this.condition,
    this.goal,
    this.valueOf, {
    this.season = Season.none,
  }) : option = option.index,
       id = '${feature.name}_${option.name}';

  final MascotFeature feature;

  /// The index among [MascotFeature.options].
  final int option;

  /// Stored once open: never rename the enum value.
  final String id;

  /// What opens it, for the player.
  final String condition;
  final int goal;

  /// How far [PartsRecord] is; [goal] or more opens it.
  final int Function(PartsRecord r) valueOf;

  /// The event it can be earned in; [Season.none] for any time.
  final Season season;

  String get name => AppStrings.mascotOptionNames(feature)[option];

  /// [look] with this part on; a beard needs a man, as a woman's is hidden.
  MascotLook wornBy(MascotLook look) {
    final worn = look.wearing(feature, option);
    return feature == MascotFeature.beard || feature == MascotFeature.moustache
        ? worn.copyWith(gender: MascotGender.man)
        : worn;
  }

  bool reached(PartsRecord r) => valueOf(r) >= goal;
}

MascotPart _streak(MascotFeature f, Enum o, int days) => MascotPart(
  f,
  o,
  '$days günlük seri yap.',
  days,
  (r) => r.player.longestStreak,
);

MascotPart _sets(MascotFeature f, Enum o, int days) => MascotPart(
  f,
  o,
  '$days günlük set bitir.',
  days,
  (r) => r.player.completedDays.length,
);

MascotPart _firsts(MascotFeature f, Enum o, int days) => MascotPart(
  f,
  o,
  days == 1 ? 'Günü bir kez birinci bitir.' : 'Günü $days kez birinci bitir.',
  days,
  (r) => r.dayFirsts,
);

MascotPart _duels(MascotFeature f, Enum o, int wins) =>
    MascotPart(f, o, '$wins düello kazan.', wins, (r) => r.player.duelsWon);

MascotPart _hits(MascotFeature f, Enum o, QuestionCategory c, int goal) =>
    MascotPart(
      f,
      o,
      '${categoryName(c)} sorularında $goal isabet yap.',
      goal,
      (r) => hitsIn(r.player, c),
    );

MascotPart _free(MascotFeature f, Enum o, int rounds) => MascotPart(
  f,
  o,
  '$rounds serbest tur bitir.',
  rounds,
  (r) => r.player.freeRounds,
);

MascotPart _award(MascotFeature f, Enum o, AwardKind kind) => MascotPart(
  f,
  o,
  'Bir kez ${kind.title} ol.',
  1,
  (r) => r.awards.contains(kind) ? 1 : 0,
);

MascotPart _ramadan(
  MascotFeature f,
  Enum o,
  String condition,
  int goal,
  int Function(Map<int, List<QuestionResult>> sets) valueOf,
) => MascotPart(
  f,
  o,
  condition,
  goal,
  (r) => valueOf(r.ramadanSets),
  season: Season.ramadan,
);

MascotPart _ramadanSets(MascotFeature f, Enum o, int sets) =>
    _ramadan(f, o, '$sets Ramazan seti bitir.', sets, (s) => s.length);

MascotPart _eid(MascotFeature f, Enum o) => MascotPart(
  f,
  o,
  'Ramazan Bayramı’nda uygulamaya gir.',
  1,
  (r) => r.eidVisited ? 1 : 0,
  season: Season.eid,
);

/// Every part that has to be earned, by feature, the easier first.
final List<MascotPart> mascotParts = List.unmodifiable([
  _streak(MascotFeature.hair, MascotHair.spiky, 7),
  _duels(MascotFeature.hair, MascotHair.pompadour, 10),
  _sets(MascotFeature.hair, MascotHair.braids, 30),
  _firsts(MascotFeature.hair, MascotHair.mohawk, 50),

  _streak(MascotFeature.hairColor, MascotHairColor.blue, 14),
  _free(MascotFeature.hairColor, MascotHairColor.pink, 25),
  MascotPart(
    MascotFeature.hairColor,
    MascotHairColor.green,
    'Matematikte 100 isabet yap.',
    100,
    (r) => r.player.mathHits,
  ),
  _sets(MascotFeature.hairColor, MascotHairColor.purple, 60),

  _duels(MascotFeature.beard, MascotBeard.braided, 25),
  _sets(MascotFeature.beard, MascotBeard.curled, 100),

  _duels(MascotFeature.moustache, MascotMoustache.crescent, 5),
  _hits(
    MascotFeature.moustache,
    MascotMoustache.surreal,
    QuestionCategory.art,
    10,
  ),

  MascotPart(
    MascotFeature.eyes,
    MascotEyes.fierce,
    'Üst üste 10 soruda isabet et.',
    10,
    (r) => longestHitRun(r.player),
  ),
  MascotPart(
    MascotFeature.eyes,
    MascotEyes.stars,
    '5 günün setinde 5’te 5 isabet et.',
    5,
    (r) => perfectDays(r.player),
  ),

  _streak(MascotFeature.glasses, MascotGlasses.heart, 3),
  _hits(
    MascotFeature.glasses,
    MascotGlasses.eyepatch,
    QuestionCategory.transport,
    10,
  ),
  MascotPart(
    MascotFeature.glasses,
    MascotGlasses.star,
    'Bir günlük sette 400 puana ulaş.',
    400,
    (r) => bestDay(r.player),
  ),
  MascotPart(
    MascotFeature.glasses,
    MascotGlasses.pixel,
    '5 matematik düellosu kazan.',
    5,
    (r) => r.player.mathDuelsWon,
  ),
  MascotPart(
    MascotFeature.glasses,
    MascotGlasses.threeD,
    '25 soruda en az $bullseyePoints puan al.',
    25,
    (r) => bullseyes(r.player),
  ),
  _award(MascotFeature.glasses, MascotGlasses.gladiator, AwardKind.gladiator),
  _award(MascotFeature.glasses, MascotGlasses.scope, AwardKind.sniper),
  _ramadan(
    MascotFeature.glasses,
    MascotGlasses.crescent,
    'Bir Ramazan setinde 5’te 5 isabet et.',
    1,
    (sets) => sets.values.where((s) => s.every((q) => q.hit)).length,
  ),
  _eid(MascotFeature.glasses, MascotGlasses.candy),

  _sets(MascotFeature.hat, MascotHat.cap, 7),
  _firsts(MascotFeature.hat, MascotHat.cowboy, 1),
  _hits(MascotFeature.hat, MascotHat.chef, QuestionCategory.food, 10),
  _hits(
    MascotFeature.hat,
    MascotHat.hardHat,
    QuestionCategory.architecture,
    10,
  ),
  MascotPart(
    MascotFeature.hat,
    MascotHat.party,
    'Bir turnuvayı birinci bitir.',
    1,
    (r) => r.player.tournamentsWon,
  ),
  _duels(MascotFeature.hat, MascotHat.pirate, 50),
  _streak(MascotFeature.hat, MascotHat.laurel, 60),
  _firsts(MascotFeature.hat, MascotHat.crown, 10),
  _award(MascotFeature.hat, MascotHat.wolf, AwardKind.wolf),
  _award(MascotFeature.hat, MascotHat.headband, AwardKind.marathon),
  _ramadanSets(MascotFeature.hat, MascotHat.takke, 3),
  _ramadan(
    MascotFeature.hat,
    MascotHat.crescentCrown,
    'Ramazan setlerinden toplam 5.000 puan topla.',
    5000,
    (sets) => sets.values.fold(0, (sum, s) => sum + totalPoints(s)),
  ),

  _sets(MascotFeature.outfit, MascotOutfit.striped, 3),
  _hits(MascotFeature.outfit, MascotOutfit.starry, QuestionCategory.space, 10),
  _hits(MascotFeature.outfit, MascotOutfit.jersey, QuestionCategory.sports, 15),
  MascotPart(
    MascotFeature.outfit,
    MascotOutfit.tuxedo,
    '10 turnuva oyna.',
    10,
    (r) => r.player.tournamentsPlayed,
  ),
  _hits(
    MascotFeature.outfit,
    MascotOutfit.kaftan,
    QuestionCategory.ottoman,
    25,
  ),
  _duels(MascotFeature.outfit, MascotOutfit.armor, 100),
  _sets(MascotFeature.outfit, MascotOutfit.gold, 365),
  _award(MascotFeature.outfit, MascotOutfit.formula, AwardKind.mathematician),
  _ramadanSets(MascotFeature.outfit, MascotOutfit.mahya, 20),
  _eid(MascotFeature.outfit, MascotOutfit.festive),

  MascotPart(
    MascotFeature.extra,
    MascotExtra.bowTie,
    '3 turnuva oyna.',
    3,
    (r) => r.player.tournamentsPlayed,
  ),
  _firsts(MascotFeature.extra, MascotExtra.medal, 5),
  _streak(MascotFeature.extra, MascotExtra.scarf, 30),
  _free(MascotFeature.extra, MascotExtra.parrot, 100),
  _streak(MascotFeature.extra, MascotExtra.owl, 100),
  _award(MascotFeature.extra, MascotExtra.chain, AwardKind.treasurer),
  _award(MascotFeature.extra, MascotExtra.knight, AwardKind.strategist),
  _award(MascotFeature.extra, MascotExtra.comet, AwardKind.record),
  _ramadan(
    MascotFeature.extra,
    MascotExtra.drum,
    '7 gün üst üste Ramazan seti bitir.',
    7,
    (sets) => longestStreak(sets.keys.toSet()),
  ),
  _ramadanSets(MascotFeature.extra, MascotExtra.lantern, 10),
  _eid(MascotFeature.extra, MascotExtra.rooster),
  _eid(MascotFeature.extra, MascotExtra.balloons),
]);

/// The part that option [i] of [f] is, or null when it is free.
MascotPart? mascotPartOf(MascotFeature f, int i) {
  for (final p in mascotParts) {
    if (p.feature == f && p.option == i) return p;
  }
  return null;
}

/// Those [record] opens that are not in [open] yet, in order.
List<MascotPart> newlyUnlocked(PartsRecord record, Set<String> open) => [
  for (final p in mascotParts)
    if (!open.contains(p.id) && p.reached(record)) p,
];
