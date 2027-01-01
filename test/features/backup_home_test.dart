import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/question_repository.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/data/stats_store.dart';
import 'package:aralik/features/backup/backup_screen.dart';
import 'package:aralik/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_backup.dart';

const _tours = <String, Object>{
  'tour_home_seen': true,
  'tour_guess_seen': true,
  'tour_range_seen': true,
};

void main() {
  late FakeBackupServer server;
  setUp(() => server = FakeBackupServer());

  Future<void> home(WidgetTester tester, FakePhone phone) async {
    HomeScreen.updateOffered = false;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeScreen(
          key: UniqueKey(),
          repository: QuestionRepository(),
          stats: StatsStore(phone.prefs),
          settings: SettingsStore(phone.prefs),
          leaderboard: phone.leaderboard,
          backup: phone.backup,
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets('a player is asked once whether to back up', (tester) async {
    final p = FakePhone(server, 'a' * 64, {..._tours, 'answered': 5});
    await p.open();
    await home(tester, p);
    expect(find.text(AppStrings.backupAskTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.backupNotNow));
    await tester.pump(const Duration(seconds: 1));
    await home(tester, p);
    expect(find.text(AppStrings.backupAskTitle), findsNothing);
    expect(server.posted, isNot(contains('save')));
  });

  testWidgets('moved progress closes the home screen', (tester) async {
    final p = FakePhone(server, 'a' * 64, {..._tours, 'answered': 5});
    await p.open();
    await p.backup.turnOn();
    server.backups.values.single['key'] = 'f' * 64;
    await home(tester, p);
    expect(find.byType(AwayScreen), findsOneWidget);
  });

  testWidgets('a new player can bring progress instead of a name', (
    tester,
  ) async {
    final p = FakePhone(server, 'a' * 64);
    await p.open();
    await home(tester, p);
    await tester.tap(find.text(AppStrings.transferTitle));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.byType(TransferScreen), findsOneWidget);
    expect(find.text(AppStrings.transferCodeLabel), findsOneWidget);
  });

  testWidgets('the backup from before a reinstall is offered', (tester) async {
    final before = FakePhone(server, 'a' * 64, {..._tours, 'answered': 5});
    await before.open();
    await before.backup.turnOn();
    final p = FakePhone(server, 'a' * 64, _tours);
    await p.open();
    await home(tester, p);
    expect(find.text(AppStrings.transferHere), findsOneWidget);
  });
}
