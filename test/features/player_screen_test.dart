import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/moderation.dart';
import 'package:aralik/features/profile/player_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late JsonReply Function(Uri uri) reply;
  late List<Uri> asked;

  LeaderboardStore store() => LeaderboardStore(
    prefs,
    serviceUri: () => Uri.parse('https://lb.example/'),
    request: (_, uri, [_]) async {
      asked.add(uri);
      return reply(uri);
    },
    deviceKey: () async => null,
  );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = store();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openPlayer(context, s, 'Şen Kaplan'),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    asked = [];
    Moderation.instance = Moderation();
  });

  const shown = {
    'nickname': 'Şen Kaplan',
    'look': '011100000',
    'hidden': false,
    'medals': [
      {'kind': 'wolf', 'year': 2026},
      {'kind': 'from_a_newer_server', 'year': 2026},
    ],
    'firsts': 7,
    'badges': ['days_1', 'from_a_newer_app'],
    'stats': {
      'days': 20,
      'longest_streak': 12,
      'average': 310,
      'best': 455,
      'answered': 200,
      'hits': 124,
      'duels': 30,
      'duels_won': 17,
      'tournaments_won': 2,
    },
  };

  testWidgets('medals, statistics and badges', (tester) async {
    reply = (_) => (status: 200, body: shown);
    await open(tester);
    expect(asked.single.queryParameters, {'name': 'Şen Kaplan'});
    expect(find.text('Şen Kaplan'), findsOneWidget);
    expect(find.text('Yılın Kurdu'), findsOneWidget);
    for (final v in ['20', '12 gün', '7', '310', '455', '%62', '30', '17']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    expect(find.text(AppStrings.badges), findsOneWidget);
    expect(find.text(AppStrings.profileHidden), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a hidden profile: name, mascot and that it is hidden', (
    tester,
  ) async {
    reply = (_) => (
      status: 200,
      body: {'nickname': 'Şen Kaplan', 'look': null, 'hidden': true},
    );
    await open(tester);
    expect(find.text('Şen Kaplan'), findsOneWidget);
    expect(find.text(AppStrings.profileHidden), findsOneWidget);
    expect(find.text(AppStrings.stats), findsNothing);
    expect(find.text(AppStrings.badges), findsNothing);
  });

  testWidgets('nothing sent yet by an older app', (tester) async {
    reply = (_) =>
        (status: 200, body: {...shown, 'badges': null, 'stats': null});
    await open(tester);
    expect(find.text(AppStrings.profileNotShared), findsOneWidget);
    expect(find.text('Yılın Kurdu'), findsOneWidget);
    expect(find.text(AppStrings.stats), findsNothing);
  });

  testWidgets('offline offers a retry; a player who left does not', (
    tester,
  ) async {
    reply = (_) => throw Exception('offline');
    await open(tester);
    reply = (_) => (status: 404, body: {'error': 'no_player'});
    await tester.tap(find.text(AppStrings.retry));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileGone), findsOneWidget);
    expect(find.text(AppStrings.retry), findsNothing);
  });

  testWidgets('blocking closes the profile, and it stays closed', (
    tester,
  ) async {
    reply = (_) => (status: 200, body: shown);
    await open(tester);
    await tester.tap(find.byTooltip(AppStrings.profileMore));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.blockPlayer));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text(AppStrings.unblockPlayer), findsOneWidget);
  });

  testWidgets('the notice waits for an answer', (tester) async {
    SharedPreferences.setMockInitialValues({
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Kaplan',
    });
    prefs = await SharedPreferences.getInstance();
    reply = (_) => (status: 200, body: {'hidden': true});
    final s = store();
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    showProfileNotice(context, s).ignore();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10)); // closed without an answer
    await tester.pumpAndSettle();
    expect(s.profileNoticeDue, isTrue);
    showProfileNotice(context, s).ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.profileHide));
    await tester.pumpAndSettle();
    expect(s.profileNoticeDue, isFalse);
    expect(s.profileHidden, isTrue);
  });
}
