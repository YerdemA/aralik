/// The daily reminder: "Günün sorularını çözdün mü?" once a day, only on
/// days whose set is not finished. The phone itself keeps the plan
/// (lib/data/reminders.dart); it is made again whenever the set, the time
/// or the setting changes, so finishing today's set drops today's reminder.
library;

import 'daily.dart';
import 'strings.dart';

/// 20:00, in minutes after midnight.
const int defaultReminderMinutes = 20 * 60;

/// How far ahead reminders are planned. A player who has not opened the
/// app for this long is left alone (iOS also keeps at most 64).
const int reminderHorizonDays = 30;

/// One notification at a local wall-clock time.
typedef Reminder = ({DateTime at, String title, String body});

/// The reminders of the next [reminderHorizonDays] days from [now], at
/// [minutes] after midnight, without the days that are [isDone].
///
/// [answeredToday] is how many of today's questions are locked. [streak]
/// is the running streak; it is only named in the first reminder it can
/// still be true for.
List<Reminder> planReminders({
  required DateTime now,
  required int minutes,
  required bool Function(int day) isDone,
  int answeredToday = 0,
  int streak = 0,
}) {
  final today = dayIndexFor(now);
  final streakDay = isDone(today) ? today + 1 : today;
  final plan = <Reminder>[];
  for (var day = today; day < today + reminderHorizonDays; day++) {
    if (isDone(day)) continue;
    final date = dateOfDay(day);
    final at = DateTime(
      date.year,
      date.month,
      date.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!at.isAfter(now)) continue;
    plan.add((
      at: at,
      title: AppStrings.reminderTitle,
      body: day == today && answeredToday > 0
          ? AppStrings.reminderLeft(questionsPerDay - answeredToday)
          : day == streakDay && streak >= 2
          ? AppStrings.reminderStreak(streak)
          : AppStrings.reminderBody,
    ));
  }
  return plan;
}
