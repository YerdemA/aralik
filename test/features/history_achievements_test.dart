import 'package:aralik/core/achievements.dart';
import 'package:aralik/core/community.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/answer_history.dart';
import 'package:aralik/data/question.dart';
import 'package:aralik/data/question_reports.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/achievements/achievements_screen.dart';
import 'package:aralik/features/game/game_controller.dart';
import 'package:aralik/features/history/history_screen.dart';
import 'package:aralik/features/result/result_screen.dart';
import 'package:aralik/features/result/summary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Question _q(String id, num answer) => Question(
  id: id,
  text: '$id kaçtır?',
  answer: answer,
  unit: 'km',
  kind: QuestionKind.magnitude,
  category: QuestionCategory.geography,
  source: 'https://example.org/$id',
  dataYear: 2026,
);

class _Repository extends QuestionRepository {
  @override
  Future<List<Question>> load() async => [_q('q1', 100), _q('q2', 900)];
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(1080, 2340),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home));
  await tester.pumpAndSettle();
}

RoundAnswer _answer(Question q, int low, int high) => RoundAnswer(
  question: q,
  guess: low,
  low: low,
  high: high,
  points: low <= q.answer && q.answer <= high ? 60 : -20,
);

void main() {
  tearDown(() => QuestionReports.instance = QuestionReports());

  testWidgets('history: all, only misses, one question again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final stats = await StatsStore.open();
    await stats.addHistory(
      _answer(_q('q1', 100), 90, 110).toHistory(AnswerMode.daily),
    );
    await stats.addHistory(
      _answer(_q('q2', 900), 10, 20).toHistory(AnswerMode.duel),
    );
    await _pump(tester, HistoryScreen(stats: stats, repository: _Repository()));
    final first = tester.getTopLeft(find.text('q2 kaçtır?'));
    expect(first.dy, lessThan(tester.getTopLeft(find.text('q1 kaçtır?')).dy));

    await tester.tap(find.text(AppStrings.historyMisses));
    await tester.pumpAndSettle();
    expect(find.text('q1 kaçtır?'), findsNothing);
    await tester.tap(find.text('q2 kaçtır?'));
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text(AppStrings.finish), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsNothing);
  });

  testWidgets('no history yet says so', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(
      tester,
      HistoryScreen(stats: await StatsStore.open(), repository: _Repository()),
    );
    expect(find.text(AppStrings.historyEmpty), findsOneWidget);
  });

  testWidgets('a question is reported once, with its reason', (tester) async {
    final sent = <(String, QuestionProblem)>[];
    QuestionReports.instance = QuestionReports(
      send: (id, problem) async {
        sent.add((id, problem));
        return true;
      },
    );
    await _pump(
      tester,
      ResultScreen.review(answer: _answer(_q('q1', 100), 90, 110)),
    );
    await tester.ensureVisible(find.text(AppStrings.questionReport));
    await tester.tap(find.text(AppStrings.questionReport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.questionReportOutdated));
    await tester.pumpAndSettle();
    expect(sent, [('q1', QuestionProblem.outdated)]);
    expect(find.text(AppStrings.questionReportSent), findsOneWidget);
    expect(find.text(AppStrings.questionReport), findsNothing);
  });

  for (final size in const [Size(1080, 2340), Size(960, 1700)]) {
    testWidgets('the summary at $size: everyone, and a square to look again', (
      tester,
    ) async {
      final answers = [
        for (var i = 0; i < 5; i++) _answer(_q('q$i', 100), 90, 110),
      ];
      await _pump(
        tester,
        SummaryScreen(
          results: [for (final a in answers) (points: a.points, hit: a.hit)],
          answers: answers,
          hits: 5,
          answered: 5,
          dayIndex: 54,
          sent: true,
          onLeaderboard: () {},
          community: Future.value(
            const DayCommunity(
              players: 11,
              scores: {100: 5, 300: 6},
              questions: [90, 80, 21, 60, 70],
            ),
          ),
        ),
        size: size,
      );
      expect(find.text(AppStrings.communityBetter(50)), findsOneWidget);
      expect(find.text(AppStrings.communityHardest(3, 21)), findsOneWidget);
      await tester.tap(
        find.bySemanticsLabel(AppStrings.questionProgress(3, 5)),
      );
      await tester.pumpAndSettle();
      expect(find.text('q2 kaçtır?'), findsOneWidget);
      expect(find.text(AppStrings.communityQuestion(21)), findsOneWidget);
    });
  }

  testWidgets('badges: earned and on the way', (tester) async {
    await _pump(
      tester,
      const AchievementsScreen(
        record: PlayerRecord(longestStreak: 5),
        earned: {'streak_3'},
      ),
    );
    expect(
      find.text(AppStrings.badgesCount(1, achievements.length)),
      findsOneWidget,
    );
    expect(find.text(AppStrings.badgeProgress(5, 7)), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
