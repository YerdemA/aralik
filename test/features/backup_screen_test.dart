import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/backup/backup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_backup.dart';

void main() {
  late FakeBackupServer server;
  const played = <String, Object>{'answered': 50, 'hits': 20};

  setUp(() => server = FakeBackupServer());

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('turning the backup on shows the code; deleting asks first', (
    tester,
  ) async {
    tall(tester);
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    final p = FakePhone(server, 'a' * 64, played);
    await p.open();
    await show(tester, BackupScreen(backup: p.backup));
    expect(server.posted, isEmpty);
    await tester.tap(find.text(AppStrings.backupTurnOn));
    await tester.pumpAndSettle();
    final shown = RegExp(r'^\w{4}-\w{4}-\w{4}$');
    expect(find.textContaining(shown), findsOneWidget);
    await tester.tap(find.text(AppStrings.backupCodeCopy));
    await tester.pumpAndSettle();
    expect(copied.single, matches(shown));

    await tester.tap(find.text(AppStrings.backupDelete));
    await tester.pumpAndSettle();
    expect(server.backups, hasLength(1));
    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.backupDelete),
    );
    await tester.pumpAndSettle();
    expect(server.backups, isEmpty);
    expect(find.text(AppStrings.backupTurnOn), findsOneWidget);
  });

  testWidgets('offline, the screen says the first backup waits', (
    tester,
  ) async {
    tall(tester);
    final p = FakePhone(server, 'a' * 64, played);
    await p.open();
    server.offline = true;
    await show(tester, BackupScreen(backup: p.backup, turnOn: true));
    expect(find.text(AppStrings.backupWaiting), findsOneWidget);
    expect(find.text(AppStrings.backupOffline), findsOneWidget);
  });

  testWidgets('a code is looked at first, and the account that ends named', (
    tester,
  ) async {
    tall(tester);
    server.account = {
      'id': 'p1',
      'token': 't',
      'nickname': 'Kaplan',
      'device': 'a' * 64,
    };
    final old = FakePhone(server, 'a' * 64, {
      ...played,
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Kaplan',
    });
    await old.open();
    await old.backup.turnOn();
    final code = old.backup.code!;
    old.close();
    final next = FakePhone(server, 'b' * 64, {
      'answered': 5,
      'lb_id': 'p2',
      'lb_token': 't',
      'lb_nickname': 'Serçe',
    });
    await next.open(check: false);
    await show(
      tester,
      TransferScreen(backup: next.backup, settings: SettingsStore(next.prefs)),
    );
    await tester.enterText(find.byType(TextField), 'K7PM');
    await tester.tap(find.text(AppStrings.transferFind));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.transferCodeWrong), findsOneWidget);

    await tester.enterText(find.byType(TextField), code.toLowerCase());
    await tester.tap(find.text(AppStrings.transferFind));
    await tester.pumpAndSettle();
    expect(find.text('Kaplan'), findsOneWidget);
    expect(
      find.text(AppStrings.transferEndsAccount('Serçe', 'Kaplan')),
      findsOneWidget,
    );
    expect(server.posted, isNot(contains('claim')));

    await tester.tap(find.text(AppStrings.transferConfirm));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.transferDone), findsOneWidget);
    expect(next.prefs.getInt('answered'), 50);
    expect(next.backup.accountName, 'Kaplan');
  });

  testWidgets('the closed phone cannot be left without an answer', (
    tester,
  ) async {
    tall(tester);
    final old = FakePhone(server, 'a' * 64, played);
    await old.open();
    await old.backup.turnOn();
    server.backups.values.single
      ..['old'] = server.backups.values.single['key']
      ..['key'] = 'f' * 64;
    await old.backup.check();
    await show(
      tester,
      AwayScreen(backup: old.backup, settings: SettingsStore(old.prefs)),
    );
    expect(find.text(AppStrings.movedTitle), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.movedTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.movedUndo));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.movedTitle), findsNothing);
    expect(old.backup.canUndo, isFalse);
  });
}
