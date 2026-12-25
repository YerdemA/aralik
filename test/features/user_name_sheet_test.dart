import 'package:aralik/core/strings.dart';
import 'package:aralik/data/leaderboard.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/settings/user_name_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('an account that comes back meanwhile keeps its name', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.open();
    final sent = <String>[];
    final leaderboard = LeaderboardStore(
      await SharedPreferences.getInstance(),
      serviceUri: () => Uri.parse('https://lb.example/'),
      deviceKey: () async => 'd' * 64,
      request: (method, uri, [body]) async {
        sent.add(uri.path);
        return (
          status: 200,
          body: const {
            'account': {'id': 'p7', 'token': 't7', 'nickname': 'Kaplan'},
            'days': <Object>[],
          },
        );
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showUserNameSheet(context, settings, leaderboard),
            child: const Text('ad'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ad'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Deneme');
    await tester.runAsync(() => leaderboard.checkDevice(4));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nameRestored('Kaplan')), findsOneWidget);
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(settings.userName, 'Kaplan');
    expect(sent, ['/v1/device']); // no rename
  });
}
