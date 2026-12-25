import 'daily.dart';
import 'scoring.dart';
import 'strings.dart';

/// The result as text alone, Wordle style, with the link to the game:
///
/// ```
/// Kabaca · 4 Kasım · 380/500
/// 🟩🟩🟨⬛🟩
/// https://kabaca.app
/// ```
///
/// Without [dayIndex] it is a free-play round:
/// "Kabaca · Serbest tur · 320/500" (out of its own questions' maximum).
/// With the image, [shareCaption] is sent instead.
String shareText({
  int? dayIndex,
  String? label,
  required List<QuestionResult> results,
}) {
  final title = '${AppStrings.appName} · ${shareLabel(dayIndex, label: label)}';
  final total = totalPoints(results);
  final max = dayIndex == null
      ? results.length * maxPointsPerQuestion
      : maxDailyPoints;
  final squares = results.map((r) => r.tier.emoji).join();
  return ['$title · $total/$max', squares, AppStrings.siteUrl].join('\n');
}

/// What goes with the share image: an invitation and the link. The image
/// shows the score, the squares and the day, so none of them is repeated.
String shareCaption({int? dayIndex, bool math = false}) => withLink(
  dayIndex != null
      ? AppStrings.captionDay
      : math
      ? AppStrings.captionMath
      : AppStrings.captionRound,
);

/// [text] with the link to the game below it.
String withLink(String text) => '$text\n${AppStrings.siteUrl}';

/// What the share text and card call the set: "4 Kasım", "Serbest tur",
/// or a round's own [label] ("Matematik turu").
String shareLabel(int? dayIndex, {String? label}) => dayIndex == null
    ? label ?? AppStrings.freeRoundLabel
    : dayLabel(dateOfDay(dayIndex));
