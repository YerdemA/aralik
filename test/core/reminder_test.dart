import 'package:aralik/core/daily.dart';
import 'package:aralik/core/reminder.dart';
import 'package:aralik/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 25, 12, 30);
  final today = dayIndexFor(now);

  List<Reminder> plan({
    DateTime? at,
    int minutes = defaultReminderMinutes,
    Set<int> done = const {},
    int answeredToday = 0,
    int streak = 0,
  }) => planReminders(
    now: at ?? now,
    minutes: minutes,
    isDone: done.contains,
    answeredToday: answeredToday,
    streak: streak,
  );

  test('one a day at the chosen time, from today on', () {
    final r = plan(minutes: 9 * 60 + 5, at: DateTime(2026, 12, 25, 8));
    expect(r, hasLength(reminderHorizonDays));
    expect(r.first.at, DateTime(2026, 12, 25, 9, 5));
    expect(r[1].at, DateTime(2026, 12, 26, 9, 5));
    expect(r.last.at, DateTime(2027, 1, 23, 9, 5));
    expect(r.first.title, AppStrings.reminderTitle);
    expect(r.first.body, AppStrings.reminderBody);
  });

  test('a finished day has none', () {
    final r = plan(done: {today});
    expect(r, hasLength(reminderHorizonDays - 1));
    expect(r.first.at, DateTime(2026, 12, 26, 20));
  });

  test('today is left out once the time has passed', () {
    expect(
      plan(at: DateTime(2026, 12, 25, 20)).first.at,
      DateTime(2026, 12, 26, 20),
    );
  });

  test('a half-played set says how many are left, only today', () {
    final r = plan(answeredToday: 2, streak: 4);
    expect(r.first.body, AppStrings.reminderLeft(3));
    expect(r[1].body, AppStrings.reminderBody);
  });

  test('the streak is named only while it can still be true', () {
    final open = plan(streak: 5);
    expect(open.first.body, AppStrings.reminderStreak(5));
    expect(open[1].body, AppStrings.reminderBody);

    final done = plan(streak: 6, done: {today});
    expect(done.first.at.day, 26);
    expect(done.first.body, AppStrings.reminderStreak(6));
    expect(done[1].body, AppStrings.reminderBody);

    expect(plan(streak: 1).first.body, AppStrings.reminderBody);
  });
}
