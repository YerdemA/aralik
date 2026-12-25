import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/duel_client.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/data/tournament_client.dart';
import 'package:aralik/features/duel/duel_lobby_screen.dart';
import 'package:aralik/features/duel/duel_stage.dart';
import 'package:aralik/features/tournament/tournament_entry_screen.dart';
import 'package:aralik/features/tournament/tournament_table.dart';
import 'package:aralik/widgets/room_code_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The first screens of duels and tournaments: their own looks, and the
/// room code's cells they share.
void main() {
  Future<List<String>> open(
    WidgetTester tester, {
    required bool duel,
    Size size = const Size(360, 780),
    double textScale = 1,
    ThemeData? theme,
    Map<String, Object> prefs = const {'duel_name': 'Ayşe'},
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues(prefs);
    final settings = await SettingsStore.open();
    final stats = await StatsStore.open();
    final calls = <String>[];
    final uri = Uri.parse('https://lb.example/');
    // Refused: the screen stays, nothing else opens.
    Future<({int status, Object? body})> refuse(
      String method,
      Uri uri, [
      Map<String, Object?>? body,
    ]) async {
      calls.add('$method ${uri.path}');
      return (status: 503, body: null);
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: duel
            ? DuelLobbyScreen(
                service: DuelService(serviceUri: () => uri, request: refuse),
                repository: QuestionRepository(),
                stats: stats,
                settings: settings,
              )
            : TournamentEntryScreen(
                service: TournamentService(
                  serviceUri: () => uri,
                  request: refuse,
                ),
                repository: QuestionRepository(),
                stats: stats,
                settings: settings,
              ),
      ),
    );
    return calls;
  }

  for (final duel in [true, false]) {
    final what = duel ? 'duel' : 'tournament';

    testWidgets('$what: fits a small phone with large text, light and dark', (
      tester,
    ) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final prefs in [
          const <String, Object>{},
          const <String, Object>{'duel_name': 'Uzunisimlioyuncu'},
        ]) {
          await tester.pumpWidget(const SizedBox());
          await open(
            tester,
            duel: duel,
            size: const Size(320, 568),
            textScale: 1.6,
            theme: theme,
            prefs: prefs,
          );
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -2000),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(AppStrings.duelJoin).hitTestable(), findsOneWidget);
        }
      }
    });

    testWidgets('$what: the code stays above the keyboard, a cell a letter', (
      tester,
    ) async {
      await open(tester, duel: duel, size: const Size(360, 640));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280 * 3);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'k7m');
      await tester.pumpAndSettle();
      for (final letter in ['K', '7', 'M']) {
        expect(find.text(letter), findsOneWidget);
      }
      final field = tester.getRect(find.byType(RoomCodeField));
      expect(field.bottom, lessThanOrEqualTo(640 - 280));
      expect(field.top, greaterThanOrEqualTo(kToolbarHeight));
      // Three letters are not a code yet.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.duelBadCode), findsOneWidget);
    });
  }

  testWidgets('duel: the player faces a hidden opponent', (tester) async {
    await open(tester, duel: true);
    expect(find.byType(DuelStage), findsOneWidget);
    expect(find.text('Ayşe'), findsOneWidget);
    expect(find.text(AppStrings.duelYourOpponent), findsOneWidget);
  });

  testWidgets('tournament: an empty seat opens a room, like the button', (
    tester,
  ) async {
    final calls = await open(tester, duel: false);
    final seat = find.descendant(
      of: find.byType(TournamentTable),
      matching: find.byIcon(Icons.add_rounded),
    );
    expect(seat, findsNWidgets(5));
    await tester.tap(seat.first);
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
  });
}
