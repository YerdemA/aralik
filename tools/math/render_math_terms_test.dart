// Renders math questions whose terms are explained under the text (yarı
// ömür, bileşik faiz, …) with the real Roboto font into build/math/, to
// look at the design:
//
//   flutter test tools/math/render_math_terms_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aralik/core/math/math_problem.dart';
import 'package:aralik/core/math/math_question.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/features/game/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _materialFonts() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    final fonts = Directory('${dir.path}/bin/cache/artifacts/material_fonts');
    if (fonts.existsSync()) return fonts;
    if (dir.parent.path == dir.path) throw StateError('fonts not found');
    dir = dir.parent;
  }
}

Future<void> _loadRoboto() async {
  final loader = FontLoader('Roboto');
  for (final f in ['regular', 'medium', 'bold', 'black']) {
    final bytes = File('${_materialFonts().path}/roboto-$f.ttf')
        .readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('${_materialFonts().path}/materialicons-regular.otf')
              .readAsBytesSync(),
        ),
      ),
    );
  await icons.load();
}

ThemeData _withRoboto(ThemeData t) =>
    t.copyWith(textTheme: t.textTheme.apply(fontFamily: 'Roboto'));

void main() {
  final out = Directory('build/math')..createSync(recursive: true);
  final boundary = GlobalKey();

  testWidgets('render math terms', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(_loadRoboto);
    for (final (name, topic, level, theme) in [
      ('yari-omur', MathTopic.exponential, 2, AppTheme.light),
      ('bilesik-faiz', MathTopic.compound, 2, AppTheme.light),
      ('normal-dagilim', MathTopic.statistics, 3, AppTheme.light),
      ('sarkac-koyu', MathTopic.physics, 3, AppTheme.dark),
      ('saat', MathTopic.clock, 1, AppTheme.light),
    ]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: _withRoboto(theme),
            home: GameScreen(
              questions: [mathQuestion(generateMath(topic, level, 7))],
              timeLimit: const Duration(seconds: 60),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 1);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
