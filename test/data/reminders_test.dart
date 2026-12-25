import 'package:aralik/core/daily.dart';
import 'package:aralik/core/scoring.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/reminders.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.yerdema.kabaca/reminders');
  final now = DateTime(2026, 12, 25, 12);
  final today = dayIndexFor(now);

  late List<List<Map<Object?, Object?>>> plans;
  late List<String> calls;
  late bool allowed;
  late String answer;
  late SettingsStore settings;
  late StatsStore stats;
  late Reminders reminders;

  setUp(() async {
    plans = [];
    calls = [];
    allowed = true;
    answer = 'granted';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'allowed':
              return allowed;
            case 'request':
              return answer;
            case 'schedule':
              plans.add((call.arguments as List).cast());
          }
          return null;
        });
    SharedPreferences.setMockInitialValues({});
    settings = await SettingsStore.open();
    stats = await StatsStore.open();
    reminders = Reminders(settings: settings, stats: stats, now: () => now);
    await reminders.start();
  });

  tearDown(() {
    reminders.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> answerDaily(int n) async {
    for (var i = 0; i < n; i++) {
      await stats.recordAnswer(
        questionId: 'q${stats.seenIds.length}',
        category: QuestionCategory.values.first,
        outcome: Outcome.hit,
        dailyDay: today,
        points: 50,
      );
    }
    await pumpEventQueue();
  }

  test('today is planned at 20:00 as a local time', () {
    expect(plans.single.first['at'], '2026-12-25T20:00');
    expect(plans.single.first['title'], AppStrings.reminderTitle);
  });

  test("finishing today's set drops today's reminder", () async {
    await answerDaily(4);
    expect(plans.last.first['at'], '2026-12-25T20:00');
    expect(plans.last.first['body'], AppStrings.reminderLeft(1));
    await answerDaily(1);
    expect(plans.last.first['at'], '2026-12-26T20:00');
  });

  test('another time moves it, off empties the plan', () async {
    await settings.setReminderMinutes(8 * 60 + 15);
    await pumpEventQueue();
    expect(plans.last.first['at'], '2026-12-26T08:15');
    await settings.setReminderOn(false);
    await pumpEventQueue();
    expect(plans.last, isEmpty);
  });

  test('an unrelated change sends nothing, coming back does', () async {
    await settings.setSoundOn(false);
    await pumpEventQueue();
    expect(plans, hasLength(1));
    await reminders.refresh();
    expect(plans, hasLength(2));
  });

  test("the phone's settings open only when it asks no more", () async {
    allowed = false;
    answer = 'denied';
    await reminders.requestOrOpenSettings();
    expect(reminders.allowed, isFalse);
    expect(calls, isNot(contains('openSettings')));
    answer = 'blocked';
    await reminders.requestOrOpenSettings();
    expect(calls, contains('openSettings'));
  });
}
