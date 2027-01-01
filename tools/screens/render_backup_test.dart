// Renders the backup and transfer screens with the real Roboto font into
// build/backup/, to look at the design:
//
//   flutter test tools/screens/render_backup_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aralik/core/strings.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/settings_store.dart';
import 'package:aralik/features/backup/backup_screen.dart';
import 'package:aralik/features/backup/code_image.dart';
import 'package:aralik/features/settings/user_name_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/fake_backup.dart';

Directory _materialFonts() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    final fonts = Directory('${dir.path}/bin/cache/artifacts/material_fonts');
    if (fonts.existsSync()) return fonts;
    if (dir.parent.path == dir.path) throw StateError('fonts not found');
    dir = dir.parent;
  }
}

/// The cache's file names differ in case between systems.
Future<void> _load(String family, List<String> names) async {
  final loader = FontLoader(family);
  for (final f in _materialFonts().listSync().whereType<File>()) {
    if (!names.contains(f.uri.pathSegments.last.toLowerCase())) continue;
    loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await loader.load();
}

/// Buttons name no font of their own, and the test font is all boxes.
ThemeData _withRoboto(ThemeData t) {
  ButtonStyle roboto(ButtonStyle? style, double size) =>
      (style ?? const ButtonStyle()).copyWith(
        textStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Roboto',
            fontSize: size,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
  return t.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: roboto(t.filledButtonTheme.style, 18),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: roboto(t.outlinedButtonTheme.style, 16),
    ),
  );
}

void main() {
  final out = Directory('build/backup')..createSync(recursive: true);
  final boundary = GlobalKey();

  Future<void> snap(WidgetTester tester, String name) => tester.runAsync(
    () async {
      final box =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${out.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    },
  );

  testWidgets('backup screens', (tester) async {
    await tester.runAsync(() async {
      await _load('Roboto', [
        for (final w in ['regular', 'medium', 'bold', 'black']) 'roboto-$w.ttf',
      ]);
      await _load('MaterialIcons', ['materialicons-regular.otf']);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> show(
      Widget screen, {
      bool dark = false,
      void Function(BuildContext)? then,
    }) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(dark ? AppTheme.dark : AppTheme.light),
            home: Builder(
              builder: (context) {
                if (then != null) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => then(context),
                  );
                }
                return screen;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final server = FakeBackupServer()
      ..account = {
        'id': 'p1',
        'token': 't',
        'nickname': 'Kaplan',
        'device': 'a' * 64,
      };
    final old = FakePhone(server, 'a' * 64, {
      'answered': 50,
      'hits': 20,
      'lb_id': 'p1',
      'lb_token': 't',
      'lb_nickname': 'Kaplan',
    });
    await old.open();
    final settings = SettingsStore(old.prefs);
    Widget card() => Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 60, 20, 0),
        children: [BackupCard(backup: old.backup, settings: settings)],
      ),
    );
    await show(card());
    await snap(tester, '01-ayarlar-kapali');
    await show(
      const Scaffold(),
      then: (context) => showBackupQuestion(context, old.backup, settings),
    );
    await snap(tester, '02-soru');
    await show(BackupScreen(backup: old.backup, turnOn: true));
    await snap(tester, '03-kod');
    await show(BackupScreen(backup: old.backup), dark: true);
    await snap(tester, '04-kod-koyu');
    final code = old.backup.code!;
    await tester.runAsync(
      () async =>
          File('${out.path}/05-kod-gorseli.png')
              .writeAsBytesSync(await renderCodeImage('K7PM-3XQD-R9TB')),
    );
    final copy = old.close();

    final next = FakePhone(server, 'b' * 64, {
      'answered': 5,
      'lb_id': 'p2',
      'lb_token': 't',
      'lb_nickname': 'Serçe',
    });
    await next.open(check: false);
    await show(
      TransferScreen(backup: next.backup, settings: SettingsStore(next.prefs)),
    );
    await tester.enterText(find.byType(TextField), code);
    await tester.pumpAndSettle();
    await snap(tester, '06-kod-gir');
    await tester.tap(find.text(AppStrings.transferFind));
    await tester.pumpAndSettle();
    await snap(tester, '07-onizleme');
    await tester.tap(find.text(AppStrings.transferConfirm));
    await tester.pumpAndSettle();
    await snap(tester, '08-tasindi');

    await old.open();
    await show(AwayScreen(backup: old.backup, settings: settings));
    await snap(tester, '09-eski-telefon');

    server.backups.clear();
    final copied = FakePhone(server, 'c' * 64, copy);
    await copied.open();
    await show(
      AwayScreen(backup: copied.backup, settings: SettingsStore(copied.prefs)),
    );
    await snap(tester, '10-kopya-telefon');

    final fresh = FakePhone(server, 'd' * 64);
    await fresh.open();
    await show(
      const Scaffold(),
      then: (context) => askUserName(
        context,
        SettingsStore(fresh.prefs),
        fresh.leaderboard,
        firstLaunch: true,
        onTransfer: () {},
      ),
    );
    await snap(tester, '11-ilk-acilis');
  });
}
