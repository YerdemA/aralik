import '../data/question.dart';
import 'daily.dart';

/// Rewards a player earns by watching a rewarded ad (Android only, see
/// data/ads.dart). Pure rules; the state lives in StatsStore.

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
