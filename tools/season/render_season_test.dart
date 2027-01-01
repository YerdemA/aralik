// Draws the home screen and a few others in the seasonal looks into
// build/season/:
//
//   flutter test tools/season/render_season_test.dart
import 'dart:io';

import 'package:aralik/core/achievements.dart';
import 'package:aralik/features/achievements/achievements_screen.dart';
import 'package:aralik/core/daily.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/core/scoring.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/data/duel_client.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/season_clock.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/duel/duel_lobby_screen.dart';
import 'package:aralik/features/game/game_screen.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/features/result/summary_screen.dart';
import 'package:aralik/features/settings/mascot_screen.dart';
import 'package:aralik/features/stats/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../store/phone_frame.dart';

/// The app's assets with every Ramazan question, approved or not:
///
///   python tools/build_ramadan.py --draft build/ramadan_draft.json
class _DraftBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      key == QuestionRepository.ramadanAssetPath
      ? Future.value(File('build/ramadan_draft.json').readAsStringSync())
      : rootBundle.loadString(key, cache: cache);
}

void main() {
  final out = Directory('build/season')..createSync(recursive: true);

  testWidgets('render the seasons', (tester) async {
    phoneView(tester);
    await tester.runAsync(loadPhoneFonts);
    // ignore: invalid_use_of_visible_for_testing_member
    HomeScreen.updateOffered = true;
    final repository = QuestionRepository(bundle: _DraftBundle());
    final bank = (await tester.runAsync(repository.load))!;
    const played = [88, 74, 95, 61, 92];
    List<QuestionResult> event(int n) => [
      for (final p in played.take(n)) (points: p, hit: true),
    ];

    Future<void> home(
      String name,
      DateTime date, {
      bool dark = false,
      bool done = false,
      int? eventDone,
    }) async {
      final day = dayIndexFor(date);
      final stats = await seededStats(bank, done ? day + 1 : day);
      for (final r in event(eventDone ?? 0)) {
        await stats.recordRamadanAnswer(day, points: r.points, hit: r.hit);
      }
      final prefs = await SharedPreferences.getInstance();
      final season = SeasonClock(clock: () => date);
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
          look: SeasonLook.of(season.value.season),
          dark: dark,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await snapPhone(tester, out, name);
      season.dispose();
    }

    for (final (i, day) in [9, 14, 22, 28].indexed) {
      await home('mahya-$i', DateTime(2027, 2, day), eventDone: 0);
    }
    await home('mahya-4', DateTime(2027, 3, 5), eventDone: 0);
    await home('mahya-5', DateTime(2027, 3, 7), eventDone: 0);
    final r = DateTime(2027, 2, 9);
    await home('r-koyu', r, eventDone: 0, dark: true);
    await home('r-set', r, eventDone: 0, done: true);
    await home('r-iki', r, eventDone: 5, done: true);
    final b = DateTime(2027, 3, 9);
    await home('b-acik', b);
    await home('b-koyu', b, dark: true);
    await home('b-set', b, done: true);
    await home('normal', DateTime(2027, 3, 12));

    final stats = await seededStats(bank, 101);
    // The mascot screen: a locked part of Ramazan, and what bayram gave.
    for (final day in [99, 100, 101, 102]) {
      for (var i = 0; i < 5; i++) {
        await stats.recordRamadanAnswer(day, points: 70, hit: i != 2);
      }
    }
    Future<void> mascot(String name, SeasonLook look, String label) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        phoneApp(
          MascotScreen(
            key: UniqueKey(),
            settings: SettingsStore(prefs),
            stats: stats,
            leaderboard: null,
          ),
          look: look,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      // To the last row, then to its end.
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.byType(ListView).last, const Offset(-3000, 0));
      await tester.pump(const Duration(milliseconds: 300));
      final option = find.text(label);
      await tester.tap(option);
      // The tap, then the end of the mascot's change.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await snapPhone(tester, out, name);
    }

    await mascot('r-maskot', SeasonLook.ramadan, 'Fener');
    await stats.markEidVisited(128);
    await mascot('b-maskot', SeasonLook.eid, 'Balonlar');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('duel_name', 'Ayşe');
    for (final (p, look) in [
      ('r', SeasonLook.ramadan),
      ('b', SeasonLook.eid),
    ]) {
      final shown = DateTime(2027, 2, 9, 9);
      await tester.pumpWidget(
        phoneApp(
          GameScreen(
            questions: [questionStarting(bank, 'Ağrı Dağı'), bank[1], bank[2]],
            alreadyAnswered: 2,
            startQuestion: (_) => shown,
            now: () => shown.add(const Duration(seconds: 4)),
          ),
          look: look,
        ),
      );
      await tester.pump();
      for (final key in ['4', '5', '0', '0']) {
        await tester.tap(find.text(key).last);
        await tester.pump();
      }
      await tester.tap(find.text(AppStrings.next));
      await tester.pump(const Duration(milliseconds: 500));
      await snapPhone(tester, out, '$p-soru');
      await tester.pumpWidget(
        phoneApp(
          DuelLobbyScreen(
            service: DuelService(
              serviceUri: () => Uri.parse('https://lb.example/'),
            ),
            repository: repository,
            stats: stats,
            settings: SettingsStore(prefs),
          ),
          look: look,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await snapPhone(tester, out, '$p-duello');
      if (look == SeasonLook.ramadan) {
        final set = (await repository.ramadanSets()).first;
        await tester.pumpWidget(
          phoneApp(
            GameScreen(
              key: UniqueKey(),
              questions: set.skip(1).toList(),
              alreadyAnswered: 1,
              startQuestion: (_) => shown,
              now: () => shown.add(const Duration(seconds: 4)),
            ),
            look: look,
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await snapPhone(tester, out, 'r-set-soru');
        // How far the slider opens: a year, a small count, a large number.
        final sets = await repository.ramadanSets();
        for (final (name, text, guess) in [
          ('yil', 'Hz. Ömer hangi yıl', '632'),
          ('az', 'Cenaze namazında', '4'),
          ('cok', 'Büyük Çamlıca Camii\'nde', '50000'),
        ]) {
          final q = sets
              .expand((s) => s)
              .firstWhere((q) => q.text.contains(text));
          await tester.pumpWidget(
            phoneApp(
              GameScreen(
                key: UniqueKey(),
                questions: [q],
                startQuestion: (_) => shown,
                now: () => shown.add(const Duration(seconds: 4)),
              ),
              look: look,
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          for (final digit in guess.split('')) {
            await tester.tap(find.widgetWithText(InkWell, digit).first);
            await tester.pump();
          }
          await tester.tap(find.text(AppStrings.next));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.drag(find.byType(Slider), const Offset(900, 0));
          await tester.pump(const Duration(milliseconds: 500));
          await snapPhone(tester, out, 'r-aralik-$name');
        }
        await tester.pumpWidget(
          phoneApp(
            SummaryScreen(
              results: event(5),
              hits: 64,
              answered: 70,
              ramadanDay: 2,
              tomorrow: AppStrings.ramadanTomorrow,
            ),
            look: look,
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 2));
        await snapPhone(tester, out, 'r-ozet');
      }
      await tester.pumpWidget(
        phoneApp(StatsScreen(stats: stats, today: 101), look: look),
      );
      await tester.pump(const Duration(seconds: 1));
      await snapPhone(tester, out, '$p-istatistik');
      await tester.pumpWidget(
        phoneApp(
          AchievementsScreen(
            record: PlayerRecord(
              completedDays: {for (var d = 99; d < 116; d++) d},
              ramadanSets: {for (var d = 99; d < 116; d++) d: event(5)},
              eidDays: const {115},
            ),
            earned: const {
              'ramadan_1',
              'ramadan_15',
              'ramadan_both_10',
              'ramadan_hits_75',
            },
          ),
          look: look,
        ),
      );
      await tester.pump();
      await snapPhone(tester, out, '$p-rozetler');
    }
  });
}
