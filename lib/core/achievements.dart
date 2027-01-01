import 'package:flutter/material.dart';

import '../data/question.dart';
import 'daily.dart';
import 'scoring.dart';
import 'season.dart';
import 'stats.dart';
import 'strings.dart';
import 'theme.dart';

/// Badges ("Rozetler"): goals over the player's own history. Pure rules;
/// which ones were earned, and when, is kept in StatsStore. A badge once
/// earned stays, also when its number later falls (calibration).

/// Everything the goals look at.
@immutable
class PlayerRecord {
  const PlayerRecord({
    this.completedDays = const {},
    this.longestStreak = 0,
    this.dayResults = const {},
    this.dayFinishHours = const {},
    this.hits = 0,
    this.log = const [],
    this.mathHits = 0,
    this.freeRounds = 0,
    this.duelsPlayed = 0,
    this.duelsWon = 0,
    this.mathDuelsWon = 0,
    this.tournamentsPlayed = 0,
    this.tournamentsWon = 0,
    this.mascotDesigned = false,
    this.ramadanSets = const {},
    this.kadirSet = false,
    this.eidDays = const {},
  });

  final Set<int> completedDays;
  final int longestStreak;

  /// Results of each finished daily set.
  final Map<int, List<QuestionResult>> dayResults;

  /// Local hour in which each set's last question was opened, where known.
  final Map<int, int> dayFinishHours;

  final int hits;
  final List<AnswerRecord> log;
  final int mathHits;
  final int freeRounds;
  final int duelsPlayed;
  final int duelsWon;
  final int mathDuelsWon;
  final int tournamentsPlayed;
  final int tournamentsWon;
  final bool mascotDesigned;

  /// Results of each finished Ramazan set, of any year, by day index.
  final Map<int, List<QuestionResult>> ramadanSets;

  /// Whether a Ramazan set was finished on the day of Kadir Gecesi.
  final bool kadirSet;

  /// Days of a bayram on which the app was opened.
  final Set<int> eidDays;
}

enum AchievementGroup {
  streak('Seri'),
  daily('Günün seti'),
  aim('İsabet'),
  category('Kategoriler'),
  versus('Düello ve turnuva'),
  explore('Keşif'),
  event('Ramazan ve bayram');

  const AchievementGroup(this.title);
  final String title;
}

@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.group,
    required this.title,
    required this.description,
    required this.icon,
    required this.goal,
    required this.valueOf,
    this.season = Season.none,
  });

  /// Stored once earned: never change or reuse one.
  final String id;
  final AchievementGroup group;
  final String title;
  final String description;
  final IconData icon;
  final int goal;

  /// How far [PlayerRecord] is; [goal] or more is earned.
  final int Function(PlayerRecord r) valueOf;

  /// The event it can be earned in, or none for an everyday badge.
  final Season season;

  bool reached(PlayerRecord r) => valueOf(r) >= goal;
}

/// A hit with at least this many points is a bull's eye.
const bullseyePoints = 90;

/// Answers the calibration badges look back on.
const calibrationBadgeAnswers = 50;

int _total(List<QuestionResult> day) => totalPoints(day);

int _daysWhere(PlayerRecord r, bool Function(List<QuestionResult> day) test) =>
    r.dayResults.values.where(test).length;

/// The best daily set's points.
int bestDay(PlayerRecord r) =>
    r.dayResults.values.map(_total).fold(0, (a, b) => a > b ? a : b);

/// The most hits in a row.
int longestHitRun(PlayerRecord r) {
  var best = 0, run = 0;
  for (final a in r.log) {
    run = a.outcome == Outcome.hit ? run + 1 : 0;
    if (run > best) best = run;
  }
  return best;
}

/// The last [n] answers with [low]–[high] of them hits: [n] when so, else
/// the answers so far, at most one short.
int _calibrated(PlayerRecord r, int n, double low, double high) {
  final have = r.log.length;
  if (have < n) return have;
  final hits = r.log
      .skip(have - n)
      .where((a) => a.outcome == Outcome.hit)
      .length;
  final rate = hits / n;
  return rate >= low && rate <= high ? n : n - 1;
}

int _hoursIn(PlayerRecord r, int from, int to) =>
    r.dayFinishHours.values.where((h) => h >= from && h < to).length;

/// Weekends with both sets finished.
int _weekends(PlayerRecord r) => r.completedDays
    .where(
      (d) =>
          dateOfDay(d).weekday == DateTime.saturday &&
          r.completedDays.contains(d + 1),
    )
    .length;

/// Days of 350 points or more right after one below 200.
int _comebacks(PlayerRecord r) => r.dayResults.entries.where((e) {
  final before = r.dayResults[e.key - 1];
  return before != null && _total(before) < 200 && _total(e.value) >= 350;
}).length;

/// Daily sets with every question a hit.
int perfectDays(PlayerRecord r) =>
    _daysWhere(r, (d) => d.length == questionsPerDay && d.every((q) => q.hit));

/// Hits worth at least [bullseyePoints].
int bullseyes(PlayerRecord r) => r.log
    .where((a) => a.outcome == Outcome.hit && a.points >= bullseyePoints)
    .length;

/// Hits in category [c].
int hitsIn(PlayerRecord r, QuestionCategory c) =>
    r.log.where((a) => a.category == c && a.outcome == Outcome.hit).length;

/// Ramazan's day whose evening is Kadir Gecesi, the 27th night.
const kadirDay = 26;

/// Hits in Ramazan's own questions.
int ramadanHits(PlayerRecord r) =>
    r.ramadanSets.values.expand((day) => day).where((q) => q.hit).length;

/// The categories with a badge: every one of the bank.
const _categoryBadges = <(QuestionCategory, String, int)>[
  (QuestionCategory.geography, 'Pusula', 25),
  (QuestionCategory.history, 'Zaman yolcusu', 25),
  (QuestionCategory.turkey, 'Yurdun bilgesi', 25),
  (QuestionCategory.science, 'Laborant', 25),
  (QuestionCategory.sports, 'Formda', 25),
  (QuestionCategory.everyday, 'Hayat bilgisi', 25),
  (QuestionCategory.animals, 'Doğa dostu', 25),
  (QuestionCategory.companies, 'Yönetim kurulu', 25),
  (QuestionCategory.ottoman, 'Divan üyesi', 25),
  (QuestionCategory.architecture, 'Kalfa', 25),
  (QuestionCategory.art, 'Sanatsever', 25),
  (QuestionCategory.food, 'Gurme', 25),
  (QuestionCategory.transport, 'Kaptan', 25),
  // Their banks are small (about 30 questions each).
  (QuestionCategory.body, 'Anatomist', 10),
  (QuestionCategory.space, 'Astronot', 10),
];

/// Every badge, in the order shown.
final List<Achievement> achievements = List.unmodifiable([
  for (final (days, title) in const [
    (3, 'Isınma turu'),
    (7, 'Tam hafta'),
    (14, 'İki hafta'),
    (30, 'Bir ay aralıksız'),
    (60, 'Alışkanlık'),
    (100, 'Üç haneli'),
    (365, 'Bir yıl'),
  ])
    Achievement(
      id: 'streak_$days',
      group: AchievementGroup.streak,
      title: title,
      description: '$days günlük seri yap.',
      icon: Icons.local_fire_department_rounded,
      goal: days,
      valueOf: (r) => r.longestStreak,
    ),
  Achievement(
    id: 'weekend_1',
    group: AchievementGroup.streak,
    title: 'Hafta sonu mesaisi',
    description: 'Cumartesi ve pazarın setini aynı hafta sonu bitir.',
    icon: Icons.weekend_rounded,
    goal: 1,
    valueOf: _weekends,
  ),
  Achievement(
    id: 'weekend_10',
    group: AchievementGroup.streak,
    title: 'Hafta sonu klasiği',
    description: '10 hafta sonunun iki setini de bitir.',
    icon: Icons.weekend_rounded,
    goal: 10,
    valueOf: _weekends,
  ),

  for (final (days, title) in const [
    (1, 'İlk adım'),
    (10, 'Müdavim'),
    (50, 'Demirbaş'),
    (100, 'Yüzler kulübü'),
    (250, 'Efsane kadro'),
  ])
    Achievement(
      id: 'days_$days',
      group: AchievementGroup.daily,
      title: title,
      description: days == 1
          ? 'İlk günlük setini bitir.'
          : '$days günlük set bitir.',
      icon: Icons.calendar_month_rounded,
      goal: days,
      valueOf: (r) => r.completedDays.length,
    ),
  for (final (points, title) in const [
    (300, 'İyi gün'),
    (400, 'Harika gün'),
    (450, 'Rüya gibi'),
  ])
    Achievement(
      id: 'best_$points',
      group: AchievementGroup.daily,
      title: title,
      description: 'Bir günlük sette $points puana ulaş.',
      icon: Icons.emoji_events_rounded,
      goal: points,
      valueOf: bestDay,
    ),
  for (final (days, title) in const [
    (1, 'Beşte beş'),
    (5, 'Beş kez beşte beş'),
    (25, 'Kusursuzluk alışkanlığı'),
  ])
    Achievement(
      id: 'perfect_$days',
      group: AchievementGroup.daily,
      title: title,
      description: days == 1
          ? 'Günün setinde 5 sorunun 5’inde isabet et.'
          : '$days günün setinde 5’te 5 isabet et.',
      icon: Icons.stars_rounded,
      goal: days,
      valueOf: perfectDays,
    ),
  Achievement(
    id: 'comeback',
    group: AchievementGroup.daily,
    title: 'Küllerinden doğan',
    description: '200 puanın altında kaldığın günün ertesinde 350’yi geç.',
    icon: Icons.trending_up_rounded,
    goal: 1,
    valueOf: _comebacks,
  ),
  Achievement(
    id: 'early_5',
    group: AchievementGroup.daily,
    title: 'Erkenci kuş',
    description: '5 seti sabah 5 ile 8 arasında bitir.',
    icon: Icons.wb_twilight_rounded,
    goal: 5,
    valueOf: (r) => _hoursIn(r, 5, 8),
  ),
  Achievement(
    id: 'night_5',
    group: AchievementGroup.daily,
    title: 'Gece kuşu',
    description: '5 seti gece yarısı ile 4 arasında bitir.',
    icon: Icons.nightlight_round,
    goal: 5,
    valueOf: (r) => _hoursIn(r, 0, 4),
  ),

  for (final (hits, title) in const [
    (10, 'Eli ısındı'),
    (100, 'Yüz isabet'),
    (500, 'Usta nişancı'),
    (1000, 'Bin isabet'),
    (2500, 'Yaşayan efsane'),
  ])
    Achievement(
      id: 'hits_$hits',
      group: AchievementGroup.aim,
      title: title,
      description: 'Toplam $hits isabete ulaş.',
      icon: Icons.track_changes_rounded,
      goal: hits,
      valueOf: (r) => r.hits,
    ),
  for (final (n, title) in const [
    (1, 'Tam on ikiden'),
    (25, 'Keskin göz'),
    (100, 'Lazer'),
  ])
    Achievement(
      id: 'bullseye_$n',
      group: AchievementGroup.aim,
      title: title,
      description: n == 1
          ? 'Bir soruda en az $bullseyePoints puan al.'
          : '$n soruda en az $bullseyePoints puan al.',
      icon: Icons.gps_fixed_rounded,
      goal: n,
      valueOf: bullseyes,
    ),
  for (final (n, title) in const [(10, 'Durdurulamaz'), (20, 'Kesintisiz')])
    Achievement(
      id: 'run_$n',
      group: AchievementGroup.aim,
      title: title,
      description: 'Üst üste $n soruda isabet et.',
      icon: Icons.bolt_rounded,
      goal: n,
      valueOf: longestHitRun,
    ),
  Achievement(
    id: 'calibrated',
    group: AchievementGroup.aim,
    title: 'Kendini bilen',
    description:
        'Son $calibrationBadgeAnswers sorunda isabetin %85 ile %95 '
        'arasında olsun.',
    icon: Icons.balance_rounded,
    goal: calibrationBadgeAnswers,
    valueOf: (r) => _calibrated(r, calibrationBadgeAnswers, .85, .95),
  ),
  Achievement(
    id: 'calibrated_exact',
    group: AchievementGroup.aim,
    title: 'Tam %90',
    description: 'Son 10 sorunun tam 9’unda isabet et.',
    icon: Icons.verified_rounded,
    goal: 10,
    valueOf: (r) => _calibrated(r, 10, .9, .9),
  ),

  for (final (category, title, goal) in _categoryBadges)
    Achievement(
      id: 'category_${category.name}',
      group: AchievementGroup.category,
      title: title,
      description: '${categoryName(category)} sorularında $goal isabet yap.',
      icon: category.icon,
      goal: goal,
      valueOf: (r) => hitsIn(r, category),
    ),
  Achievement(
    id: 'category_all',
    group: AchievementGroup.category,
    title: 'Her telden',
    description: '15 kategorinin hepsinde en az bir isabet yap.',
    icon: Icons.interests_rounded,
    goal: _categoryBadges.length,
    valueOf: (r) => _categoryBadges.where((b) => hitsIn(r, b.$1) > 0).length,
  ),

  Achievement(
    id: 'duel_first',
    group: AchievementGroup.versus,
    title: 'Meydan okuma',
    description: 'İlk düellonu oyna.',
    icon: Icons.sports_kabaddi_rounded,
    goal: 1,
    valueOf: (r) => r.duelsPlayed,
  ),
  for (final (wins, title) in const [
    (1, 'İlk zafer'),
    (10, 'Düellocu'),
    (50, 'Rakip tanımaz'),
    (100, 'Düello ustası'),
  ])
    Achievement(
      id: 'duel_won_$wins',
      group: AchievementGroup.versus,
      title: title,
      description: wins == 1 ? 'Bir düello kazan.' : '$wins düello kazan.',
      icon: Icons.military_tech_rounded,
      goal: wins,
      valueOf: (r) => r.duelsWon,
    ),
  Achievement(
    id: 'math_duel_won_5',
    group: AchievementGroup.versus,
    title: 'Hesap ortada',
    description: '5 matematik düellosu kazan.',
    icon: Icons.calculate_rounded,
    goal: 5,
    valueOf: (r) => r.mathDuelsWon,
  ),
  Achievement(
    id: 'cup_first',
    group: AchievementGroup.versus,
    title: 'Sahaya çıktın',
    description: 'İlk turnuvanı oyna.',
    icon: Icons.groups_rounded,
    goal: 1,
    valueOf: (r) => r.tournamentsPlayed,
  ),
  for (final (wins, title) in const [
    (1, 'Kupa senin'),
    (5, 'Kupa koleksiyoncusu'),
  ])
    Achievement(
      id: 'cup_won_$wins',
      group: AchievementGroup.versus,
      title: title,
      description: wins == 1
          ? 'Bir turnuvayı birinci bitir.'
          : '$wins turnuvayı birinci bitir.',
      icon: Icons.emoji_events_rounded,
      goal: wins,
      valueOf: (r) => r.tournamentsWon,
    ),

  for (final (n, title) in const [
    (1, 'Bir tur attın'),
    (25, 'Gezgin'),
    (100, 'Dünya turu'),
  ])
    Achievement(
      id: 'free_$n',
      group: AchievementGroup.explore,
      title: title,
      description: n == 1 ? 'Bir serbest tur bitir.' : '$n serbest tur bitir.',
      icon: Icons.explore_rounded,
      goal: n,
      valueOf: (r) => r.freeRounds,
    ),
  for (final (n, title) in const [
    (10, 'Kafadan hesap'),
    (100, 'Hesap makinesi'),
    (500, 'Matematikçi'),
  ])
    Achievement(
      id: 'math_$n',
      group: AchievementGroup.explore,
      title: title,
      description: 'Matematikte $n isabet yap.',
      icon: Icons.functions_rounded,
      goal: n,
      valueOf: (r) => r.mathHits,
    ),
  Achievement(
    id: 'mascot',
    group: AchievementGroup.explore,
    title: 'Kendi tarzın',
    description: 'Profilinden maskotunu tasarla.',
    icon: Icons.face_rounded,
    goal: 1,
    valueOf: (r) => r.mascotDesigned ? 1 : 0,
  ),

  for (final (sets, title, icon) in const [
    (1, 'İlk iftar', Icons.restaurant_rounded),
    (15, 'Yolun yarısı', Icons.nightlight_round),
    (29, 'On bir ayın sultanı', Icons.mosque_rounded),
  ])
    Achievement(
      id: 'ramadan_$sets',
      group: AchievementGroup.event,
      title: title,
      description: sets == 1
          ? 'İlk Ramazan setini bitir.'
          : '$sets Ramazan seti bitir.',
      icon: icon,
      goal: sets,
      valueOf: (r) => r.ramadanSets.length,
      season: Season.ramadan,
    ),
  Achievement(
    id: 'ramadan_both_10',
    group: AchievementGroup.event,
    title: 'Çifte sofra',
    description: '10 gün hem günün setini hem Ramazan setini bitir.',
    icon: Icons.soup_kitchen_rounded,
    goal: 10,
    valueOf: (r) => r.ramadanSets.keys.where(r.completedDays.contains).length,
    season: Season.ramadan,
  ),
  const Achievement(
    id: 'ramadan_hits_75',
    group: AchievementGroup.event,
    title: 'İlim meraklısı',
    description: 'Ramazan sorularında 75 isabet yap.',
    icon: Icons.menu_book_rounded,
    goal: 75,
    valueOf: ramadanHits,
    season: Season.ramadan,
  ),
  Achievement(
    id: 'ramadan_kadir',
    group: AchievementGroup.event,
    title: 'Kadir Gecesi',
    description:
        'Kadir Gecesi günü, Ramazan’ın $kadirDay. gününde Ramazan setini bitir.',
    icon: Icons.auto_awesome_rounded,
    goal: 1,
    valueOf: (r) => r.kadirSet ? 1 : 0,
    season: Season.ramadan,
  ),
  Achievement(
    id: 'eid_3',
    group: AchievementGroup.event,
    title: 'Bayramlaşma',
    description: 'Bayramın üç gününde de günün setini bitir.',
    icon: Icons.celebration_rounded,
    goal: 3,
    valueOf: (r) => r.eidDays.where(r.completedDays.contains).length,
    season: Season.eid,
  ),
]);

/// Those reached by [record] that are not in [earned] yet, in order.
List<Achievement> newlyReached(PlayerRecord record, Set<String> earned) => [
  for (final a in achievements)
    if (!earned.contains(a.id) && a.reached(record)) a,
];
