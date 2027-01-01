import 'package:aralik/app.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/season_clock.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:aralik/core/mascot_look.dart';
import 'package:aralik/widgets/mascot.dart';
import 'package:aralik/widgets/season_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'tour_home_seen': true,
      'tour_guess_seen': true,
      'tour_range_seen': true,
    });
  });

  testWidgets('the running app puts the look on and takes it off', (
    tester,
  ) async {
    var now = DateTime(2027, 2, 8, 12);
    final season = SeasonClock(clock: () => now);
    await tester.pumpWidget(
      KabacaApp(
        repository: QuestionRepository(),
        stats: await StatsStore.open(),
        settings: await SettingsStore.open(),
        season: season,
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    SeasonLook look() =>
        SeasonLook.from(tester.element(find.byType(HomeScreen)));
    MascotLook worn() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(Mascot),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((p) => p.painter)
        .whereType<MascotPainter>()
        .first
        .look;
    expect(look(), SeasonLook.ramadan);
    expect(worn().hat, MascotHat.takke);
    expect(find.text(AppStrings.ramadanDay(1)), findsOneWidget);
    expect(find.byType(SeasonScene), findsOneWidget);

    now = DateTime(2027, 3, 10, 12);
    season.refresh();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(look(), SeasonLook.eid);
    expect(worn().outfit, MascotOutfit.festive);
    expect(find.text(AppStrings.eidDay(2)), findsOneWidget);

    now = DateTime(2027, 3, 12, 12);
    season.refresh();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(look(), SeasonLook.classic);
    expect(worn(), MascotLook.philosopher);
    expect(find.text(AppStrings.taglineHome), findsOneWidget);
    expect(find.byType(SeasonScene), findsNothing);
    season.dispose();
  });

  testWidgets('every look fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final look in const [SeasonLook.ramadan, SeasonLook.eid]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.light, look),
          home: HomeScreen(
            key: ValueKey(look),
            repository: QuestionRepository(),
            stats: await StatsStore.open(),
            settings: await SettingsStore.open(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(SeasonScene), findsOneWidget);
    }
  });
}
