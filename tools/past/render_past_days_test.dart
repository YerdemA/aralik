// Draws the way to the earlier days' sets and their calendar into
// build/past/:
//
//   flutter test tools/past/render_past_days_test.dart
import 'dart:io';

import 'package:aralik/core/daily.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/features/past/past_days_screen.dart';
import 'package:aralik/features/result/summary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../store/phone_frame.dart';

void main() {
  final out = Directory('build/past')..createSync(recursive: true);

  testWidgets('render the past days', (tester) async {
    phoneView(tester);
    await tester.runAsync(loadPhoneFonts);
    // ignore: invalid_use_of_visible_for_testing_member
    HomeScreen.updateOffered = true;
    final repository = QuestionRepository();
    final bank = (await tester.runAsync(repository.load))!;
    final now = DateTime(2027, 1, 20);
    final today = dayIndexFor(now);
    final stats = await seededStats(bank, today + 1);
    final prefs = await SharedPreferences.getInstance();
    for (final (day, n) in [(today - 15, 5), (today - 17, 2)]) {
      for (var i = 0; i < n; i++) {
        await stats.recordPastAnswer(
          day,
          points: const [88, 74, 0, 61, 92][i],
          hit: i != 2,
        );
      }
    }
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        phoneApp(
          HomeScreen(
            key: UniqueKey(),
            repository: repository,
            stats: stats,
            settings: SettingsStore(prefs),
            now: () => now,
            leaderboard: LeaderboardStore(
              prefs,
              serviceUri: () => Uri.parse('https://lb.example/'),
              deviceKey: () async => null,
            ),
          ),
          look: SeasonLook.classic,
          dark: dark,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await snapPhone(tester, out, dark ? 'ana-koyu' : 'ana');
      await tester.pumpWidget(
        phoneApp(
          PastDaysScreen(
            key: UniqueKey(),
            stats: stats,
            today: today,
            open: stats.unplayedDays,
            onPlay: (_) {},
          ),
          look: SeasonLook.classic,
          dark: dark,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await snapPhone(tester, out, dark ? 'takvim-koyu' : 'takvim');
    }
    await tester.pumpWidget(
      phoneApp(
        SummaryScreen(
          results: stats.pastResults(today - 15),
          hits: stats.hits,
          answered: stats.answered,
          pastDay: today - 15,
          tomorrow: null,
        ),
        look: SeasonLook.classic,
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await snapPhone(tester, out, 'ozet');
    await tester.pumpWidget(const SizedBox());
  });
}
