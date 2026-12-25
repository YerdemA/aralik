import '../data/question.dart';
import 'daily.dart';

/// Rewards a player earns by watching a rewarded ad (Android only, see
/// data/ads.dart), and the streak shield earned by playing (every phone).
/// Pure rules; the state lives in StatsStore.

/// Missed days a player may save in one calendar month.
const streakSavesPerMonth = 2;

/// The shortest streak worth saving: a one-day streak is not offered.
const minStreakToSave = 2;

/// Saved days that fall in the same calendar month as [today].
int savesInMonth(Set<int> savedDays, int today) {
  final now = dateOfDay(today);
  return savedDays.where((d) {
    final date = dateOfDay(d);
    return date.year == now.year && date.month == now.month;
  }).length;
}

/// The day an ad may save, or null when there is nothing to save.
///
/// Only yesterday can be saved: it was missed, the day before it is part
/// of a streak of at least [minStreakToSave] days, and fewer than
/// [streakSavesPerMonth] days were saved this month. Saving it keeps the
/// streak alive until today's set is played.
int? streakSaveDay({
  required Set<int> completed,
  required Set<int> saved,
  required int today,
}) {
  final yesterday = today - 1;
  final kept = {...completed, ...saved};
  if (kept.contains(yesterday)) return null;
  var run = 0;
  while (kept.contains(yesterday - 1 - run)) {
    run++;
  }
  if (run < minStreakToSave) return null;
  if (savesInMonth(saved, today) >= streakSavesPerMonth) return null;
  return yesterday;
}

/// The day of a streak on which its one shield is earned (Erdem,
/// 2026-12-25: only on the seventh day).
const shieldStreakDays = 7;

/// Where the running streak's shield stands: [earned] once the streak has
/// [shieldStreakDays] played sets, [used] once it saved a day. One per
/// streak; a new streak earns its own. [played] counts the streak's
/// finished sets (saved days do not count).
typedef StreakShield = ({int played, bool earned, bool used});

/// The shield of the streak that ends on [last] (or has nothing there).
StreakShield streakShield({
  required Set<int> completed,
  required Set<int> saved,
  required Set<int> shielded,
  required int last,
}) {
  var played = 0;
  var used = false;
  for (var day = last; ; day--) {
    if (completed.contains(day)) {
      played++;
    } else if (shielded.contains(day)) {
      used = true;
    } else if (!saved.contains(day)) {
      break;
    }
  }
  return (played: played, earned: played >= shieldStreakDays, used: used);
}

/// The missed day the shield covers now, or null: yesterday, when the
/// streak before it earned a shield that is still there.
int? shieldDay({
  required Set<int> completed,
  required Set<int> saved,
  required Set<int> shielded,
  required int today,
}) {
  final yesterday = today - 1;
  if ({...completed, ...saved, ...shielded}.contains(yesterday)) return null;
  final shield = streakShield(
    completed: completed,
    saved: saved,
    shielded: shielded,
    last: yesterday - 1,
  );
  return shield.earned && !shield.used ? yesterday : null;
}

/// The daily-set hint: how many digits the answer has, or which hundred
/// years it falls in. It narrows the guess without giving the answer away.
String answerHint(Question q) {
  final answer = q.answer;
  if (q.kind == QuestionKind.year) {
    final year = answer.floor();
    if (year < 100) return 'Cevap 100 yılından önce.';
    final from = year ~/ 100 * 100;
    return 'Cevap $from ile ${from + 99} arasında bir yıl.';
  }
  if (answer < 1) return "Cevap 1'den küçük.";
  final digits = answer.floor().toString().length;
  final whole = answer == answer.floor();
  return whole
      ? 'Cevap $digits basamaklı bir sayı.'
      : 'Cevabın tam kısmı $digits basamaklı.';
}
