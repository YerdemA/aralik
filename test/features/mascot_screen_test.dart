import 'package:aralik/core/season.dart';
import 'package:aralik/core/mascot_look.dart';
import 'package:aralik/core/mascot_parts.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/settings/mascot_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SettingsStore> _settings([Map<String, Object> prefs = const {}]) {
  SharedPreferences.setMockInitialValues(prefs);
  return SettingsStore.open();
}

final _now = DateTime(2026, 11, 10, 12);

Widget _app(SettingsStore settings, StatsStore stats) => MaterialApp(
  theme: AppTheme.light,
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MascotScreen(
              settings: settings,
              stats: stats,
              leaderboard: null,
              now: () => _now,
            ),
          ),
        ),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, SettingsStore settings) async {
  // Room for every row and option (the list builds lazily).
  tester.view.physicalSize = const Size(4400, 6000);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(settings, await StatsStore.open()));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, String label) async {
  final option = find.bySemanticsLabel(label);
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the first mascot is saved at once, without a wait', (
    tester,
  ) async {
    final settings = await _settings();
    await _open(tester, settings);
    await _pick(tester, '${AppStrings.mascotHat}: Fes');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.mascot.hat, MascotHat.fez);
    expect(settings.nextMascotChange(_now), isNull);
    expect(find.text(AppStrings.mascotSaved), findsOneWidget);
  });

  testWidgets('a woman hides the beard and moustache rows', (tester) async {
    final settings = await _settings();
    await _open(tester, settings);
    expect(find.text(AppStrings.mascotBeard), findsOneWidget);
    await _pick(tester, '${AppStrings.mascotGender}: Kadın');
    expect(find.text(AppStrings.mascotBeard), findsNothing);
    expect(find.text(AppStrings.mascotMoustache), findsNothing);
  });

  testWidgets('each row says how many of its options are open', (tester) async {
    int hatsOpen(int parts) =>
        MascotHat.values.length -
        mascotParts.where((p) => p.feature == MascotFeature.hat).length +
        parts;
    Finder beside(String title, int open, int total) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(Wrap)),
      matching: find.text(AppStrings.optionsCount(open, total)),
    );

    await _open(tester, await _settings());
    expect(beside(AppStrings.mascotGender, 2, 2), findsOneWidget);
    expect(
      beside(AppStrings.mascotHat, hatsOpen(0), MascotHat.values.length),
      findsOneWidget,
    );

    // Seven sets open the cap.
    await tester.pumpWidget(const SizedBox());
    await _open(
      tester,
      await _settings({
        'completed_days': ['0', '2', '4', '6', '8', '10', '12'],
      }),
    );
    expect(
      beside(AppStrings.mascotHat, hatsOpen(1), MascotHat.values.length),
      findsOneWidget,
    );
  });

  testWidgets('a locked part is tried on, never chosen', (tester) async {
    final settings = await _settings({
      'completed_days': ['0', '1', '3', '5', '7'],
    });
    await _open(tester, settings);
    await _pick(tester, '${AppStrings.mascotHat}: Kasket, kilitli');
    expect(find.text('7 günlük set bitir.'), findsOneWidget);
    expect(find.text(AppStrings.badgeProgress(5, 7)), findsOneWidget);
    FilledButton save() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, AppStrings.save),
    );
    expect(save().onPressed, isNull);

    await tester.tap(find.byTooltip(AppStrings.partTryEnd));
    await tester.pumpAndSettle();
    expect(find.text('7 günlük set bitir.'), findsNothing);
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.mascot, MascotLook.philosopher);
  });

  testWidgets('an earned part is open, marked new, and can be saved', (
    tester,
  ) async {
    final settings = await _settings({
      'completed_days': ['0', '2', '4', '6', '8', '10', '12'],
    });
    await _open(tester, settings);
    // The striped clothes (3 sets) and the cap (7).
    expect(find.text(AppStrings.partNew), findsNWidgets(2));
    await _pick(tester, '${AppStrings.mascotHat}: Kasket');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.mascot.hat, MascotHat.cap);
    expect(settings.mascot, MascotLook.parse(settings.mascotCode));

    // New only once.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.partNew), findsNothing);
  });

  testWidgets('a change asks, then waits three days', (tester) async {
    final settings = await _settings({'mascot_look': '011100000'});
    await _open(tester, settings);
    await _pick(tester, '${AppStrings.mascotGlasses}: Kalın');
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.mascotConfirmTitle), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.save).last);
    await tester.pumpAndSettle();
    expect(settings.mascot.glasses, MascotGlasses.square);
    expect(settings.nextMascotChange(_now), DateTime(2026, 11, 13, 12));

    // Back in: locked till then.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      find.text(AppStrings.mascotLocked(DateTime(2026, 11, 13, 12))),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, AppStrings.save),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('an event’s part names the event and its condition', (
    tester,
  ) async {
    final settings = await _settings({'eid_visited': true});
    await _open(tester, settings);
    await _pick(
      tester,
      '${AppStrings.mascotHat}: Takke, kilitli, Ramazan etkinliğine özel',
    );
    expect(find.text('3 Ramazan seti bitir.'), findsOneWidget);
    expect(find.text(AppStrings.badgeProgress(0, 3)), findsOneWidget);
    expect(find.text(AppStrings.seasonOnly(Season.ramadan)), findsOneWidget);

    // Open ones too, and they can be worn.
    await _pick(
      tester,
      '${AppStrings.mascotExtra}: Balonlar, Ramazan Bayramı’na özel',
    );
    expect(find.text('Ramazan Bayramı’nda uygulamaya gir.'), findsOneWidget);
    expect(find.text(AppStrings.seasonOnly(Season.eid)), findsOneWidget);
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(settings.mascot.extra, MascotExtra.balloons);
  });
}
