import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/widgets/coach_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final a = GlobalKey();
  final b = GlobalKey();
  final gone = GlobalKey(); // never on screen

  Future<Future<CoachOutcome>> start(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            ctx = context;
            return Scaffold(
              body: Column(
                children: [
                  SizedBox(key: a, height: 80, child: const Text('A')),
                  const Spacer(),
                  SizedBox(key: b, height: 80, child: const Text('B')),
                ],
              ),
            );
          },
        ),
      ),
    );
    final done = showCoachTour(ctx, [
      const CoachStep(title: 'Merhaba', body: 'Hoş geldin'),
      CoachStep(target: a, title: 'Bir', body: 'A burada'),
      CoachStep(target: gone, title: 'Yok', body: 'Görünmez'),
      CoachStep(target: b, title: 'İki', body: 'B burada'),
    ]);
    await tester.pumpAndSettle();
    return done;
  }

  testWidgets('steps one by one; a widget not on screen is left out', (
    tester,
  ) async {
    final done = await start(tester);
    expect(find.text('Merhaba'), findsOneWidget);
    expect(find.text(AppStrings.tourCounter(1, 3)), findsOneWidget);
    await tester.tap(find.text(AppStrings.tourNext));
    await tester.pumpAndSettle();
    expect(find.text('Bir'), findsOneWidget);
    await tester.tap(find.text(AppStrings.tourNext));
    await tester.pumpAndSettle();
    expect(find.text('Yok'), findsNothing);
    expect(find.text('İki'), findsOneWidget);
    expect(find.text(AppStrings.tourCounter(3, 3)), findsOneWidget);
    await tester.tap(find.text(AppStrings.tourDone));
    await tester.pumpAndSettle();
    expect(await done, CoachOutcome.finished);
    expect(find.text('İki'), findsNothing);
  });

  testWidgets('"Tanıtımdan çık" ends it at once', (tester) async {
    final done = await start(tester);
    await tester.tap(find.text(AppStrings.tourSkip));
    await tester.pumpAndSettle();
    expect(await done, CoachOutcome.skipped);
    expect(find.text('Merhaba'), findsNothing);
  });

  testWidgets('waits for the screen to slide in before measuring', (
    tester,
  ) async {
    final target = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
        pageBuilder: (context, _, _) => Scaffold(
          body: _AfterFirstFrame(
            run: (context) => showCoachTour(context, [
              CoachStep(target: target, title: 'Bir', body: 'Burada'),
            ]),
            child: SizedBox(key: target, width: 200, height: 80),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bir'), findsOneWidget);
    final holes = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .where((p) => '${p.runtimeType}' == '_DimPainter')
        .map((p) => (p as dynamic).hole as Rect);
    expect(holes.single, tester.getRect(find.byKey(target)).inflate(8));
  });

  testWidgets('a short phone with large text: the buttons stay in reach', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final far = GlobalKey();
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(key: a, height: 300, width: 300),
                const SizedBox(height: 700),
                Builder(
                  builder: (context) {
                    ctx = context;
                    return SizedBox(key: far, height: 80, width: 300);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final done = showCoachTour(ctx, [
      const CoachStep(
        title: AppStrings.tourWelcomeTitle,
        body: AppStrings.tourWelcome,
      ),
      CoachStep(
        target: a,
        title: AppStrings.tourBoardTitle,
        body: AppStrings.tourBoard,
      ),
      // Below the fold: scrolled into view for its step.
      CoachStep(
        target: far,
        title: AppStrings.tourCupTitle,
        body: AppStrings.tourCup,
      ),
    ]);
    await tester.pumpAndSettle();
    const screen = Rect.fromLTWH(0, 0, 320, 568);
    for (final label in [
      AppStrings.tourNext,
      AppStrings.tourNext,
      AppStrings.tourDone,
    ]) {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(screen.contains(tester.getCenter(button)), isTrue);
      if (label == AppStrings.tourDone) {
        expect(screen.contains(tester.getCenter(find.byKey(far))), isTrue);
      }
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    expect(await done, CoachOutcome.finished);
    expect(tester.takeException(), isNull);
  });
}

class _AfterFirstFrame extends StatefulWidget {
  const _AfterFirstFrame({required this.run, required this.child});

  final void Function(BuildContext context) run;
  final Widget child;

  @override
  State<_AfterFirstFrame> createState() => _AfterFirstFrameState();
}

class _AfterFirstFrameState extends State<_AfterFirstFrame> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.run(context));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
