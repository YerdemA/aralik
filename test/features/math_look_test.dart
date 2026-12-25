import 'package:aralik/core/answer_scale.dart';
import 'package:aralik/core/math/math_problem.dart';
import 'package:aralik/core/math/math_question.dart';
import 'package:aralik/core/math_look.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/game/game_screen.dart';
import 'package:aralik/features/math/math_mode_screen.dart';
import 'package:aralik/features/result/result_screen.dart';
import 'package:aralik/features/settings/settings_screen.dart';
import 'package:aralik/widgets/math_art.dart';
import 'package:aralik/widgets/math_skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _phone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _game(Question question, {MathLook? look}) {
  final game = GameScreen(
    questions: [question],
    scale: mathScaleOf,
    minPoints: mathMinPoints,
  );
  return MaterialApp(
    theme: AppTheme.light,
    home: look == null ? game : MathThemed(look: look, child: game),
  );
}

Future<void> _guess(WidgetTester tester, Question question) async {
  for (final digit in question.answer.round().toString().split('')) {
    await tester.tap(find.text(digit).last);
    await tester.pump();
  }
  await tester.tap(find.text(AppStrings.next));
  await tester.pumpAndSettle();
}

void main() {
  final short = mathQuestion(generateMath(MathTopic.combination, 0, 2026));
  final percent = mathQuestion(generateMath(MathTopic.probability, 0, 2026));

  test('the look is the chalkboard until chosen, then remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.open();
    expect(settings.mathLook, MathLook.chalkboard);
    await settings.setMathLook(MathLook.sand);
    expect((await SettingsStore.open()).mathLook, MathLook.sand);
  });

  test('an unknown stored look falls back to the chalkboard', () async {
    SharedPreferences.setMockInitialValues({'math_look': 'blueprint'});
    expect((await SettingsStore.open()).mathLook, MathLook.chalkboard);
  });

  test('texts stand out from what is behind them, in every look', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    for (final look in MathLook.values) {
      for (final brightness in Brightness.values) {
        final s = MathSkin.resolve(look, brightness);
        for (final (name, text, back) in [
          ('ink on page', s.ink, s.paper),
          ('ink on card', s.ink, s.panel),
          ('soft on page', s.soft, s.paper),
          ('soft on card', s.soft, s.panel),
          ('second on page', s.second, s.paper),
          ('second on card', s.second, s.panel),
          ('accent on page', s.accent, s.paper),
          ('button', s.onAccent, s.accent),
        ]) {
          expect(
            contrast(text, back),
            greaterThanOrEqualTo(4.5),
            reason: '$name, ${look.name}, ${brightness.name}',
          );
        }
      }
    }
  });

  testWidgets('settings: tapping a look chooses it', (tester) async {
    _phone(tester, const Size(400, 2400));
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.open();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SettingsScreen(settings: settings),
      ),
    );
    await tester.tap(find.text(AppStrings.mathThemeNotebook));
    await tester.pumpAndSettle();
    expect(settings.mathLook, MathLook.notebook);
  });

  for (final look in MathLook.values) {
    testWidgets('${look.name}: a round on a phone, to its result', (
      tester,
    ) async {
      // Tall: the test font is wider than the phone's, so texts wrap more.
      _phone(tester, const Size(400, 1000));
      for (final question in [short, percent]) {
        await tester.pumpWidget(_game(question, look: look));
        await _guess(tester, question);
        expect(find.byType(MathRuler), findsOneWidget);
        // The slider's ends, where the interval is a point or the line.
        await tester.drag(find.byType(Slider), const Offset(-400, 0));
        await tester.pump();
        await tester.drag(find.byType(Slider), const Offset(400, 0));
        await tester.pump();
        await tester.tap(find.text(AppStrings.lock));
        await tester.pumpAndSettle();
        final result = tester.element(find.byType(ResultScreen));
        expect(MathSkin.of(result)?.look, look);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('${look.name}: a small phone leaves the ruler out', (
      tester,
    ) async {
      _phone(tester, const Size(360, 690));
      await tester.pumpWidget(_game(short, look: look));
      await _guess(tester, short);
      expect(find.byType(MathRuler), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MathModeScreen(look: look),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(AppStrings.mathAdvanced), 100);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('outside math mode nothing changes', (tester) async {
    _phone(tester, const Size(400, 860));
    await tester.pumpWidget(_game(short));
    await _guess(tester, short);
    expect(MathSkin.of(tester.element(find.byType(Slider))), isNull);
    expect(find.byType(MathRuler), findsNothing);
  });
}
