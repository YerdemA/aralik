// Draws the home screen in each seasonal look, light and dark, before and
// after the daily set, into build/season/:
//
//   flutter test tools/season/render_season_test.dart
import 'dart:io';

import 'package:aralik/core/daily.dart';
import 'package:aralik/core/season.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/season_clock.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../store/phone_frame.dart';

void main() {
  final out = Directory('build/season')..createSync(recursive: true);

  testWidgets('render the seasons', (tester) async {
    phoneView(tester);
    await tester.runAsync(loadPhoneFonts);
    // ignore: invalid_use_of_visible_for_testing_member
    HomeScreen.updateOffered = true;
    final repository = QuestionRepository();
    final bank = (await tester.runAsync(repository.load))!;
    for (final (name, look, date) in [
      ('ramazan-gece', SeasonLook.ramadanNight, DateTime(2027, 2, 19)),
      ('ramazan-cini', SeasonLook.ramadanTile, DateTime(2027, 2, 19)),
      ('bayram-seker', SeasonLook.eidCandy, DateTime(2027, 3, 9)),
      ('bayram-sabah', SeasonLook.eidMorning, DateTime(2027, 3, 9)),
      ('normal', SeasonLook.classic, DateTime(2027, 3, 12)),
    ]) {
      final day = dayIndexFor(date);
      for (final (suffix, brightness, done) in [
        ('', Brightness.light, false),
        ('-koyu', Brightness.dark, false),
        ('-bitti', Brightness.light, true),
      ]) {
        final stats = await seededStats(bank, done ? day + 1 : day);
        final prefs = await SharedPreferences.getInstance();
        final season = SeasonClock(
          calendar: () => SeasonCalendar.bundled,
          clock: () => date,
        );
        await tester.pumpWidget(
          phoneApp(
            HomeScreen(
              key: UniqueKey(),
              repository: repository,
              stats: stats,
              settings: SettingsStore(prefs),
              season: season,
              now: () => date,
              leaderboard: LeaderboardStore(
                prefs,
                serviceUri: () => Uri.parse('https://lb.example/'),
                deviceKey: () async => null,
              ),
            ),
            look: look,
            dark: brightness == Brightness.dark,
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        await snapPhone(tester, out, '$name$suffix');
        season.dispose();
      }
    }
  });
}
