// Draws the seasonal mascot parts, each on a man and a woman, into
// build/season/parts/:
//
//   flutter test tools/season/render_parts_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aralik/core/mascot_look.dart';
import 'package:aralik/widgets/mascot_portrait.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('draws the seasonal parts', (tester) async {
    const man = MascotLook(
      beard: MascotBeard.none,
      hairColor: MascotHairColor.brown,
    );
    final parts = <(String, MascotLook Function(MascotLook), MascotFrame)>[
      for (final h in [MascotHat.takke, MascotHat.crescentCrown])
        (h.name, (l) => l.copyWith(hat: h), MascotFrame.bust),
      for (final g in [MascotGlasses.crescent, MascotGlasses.candy])
        (g.name, (l) => l.copyWith(glasses: g), MascotFrame.bust),
      for (final o in [MascotOutfit.mahya, MascotOutfit.festive])
        (o.name, (l) => l.copyWith(outfit: o), MascotFrame.bust),
      for (final e in [
        MascotExtra.lantern,
        MascotExtra.drum,
        MascotExtra.rooster,
        MascotExtra.balloons,
      ])
        (e.name, (l) => l.copyWith(extra: e), MascotFrame.bust),
      (
        'hepsi-ramazan',
        (l) => l.copyWith(
          hat: MascotHat.takke,
          glasses: MascotGlasses.crescent,
          outfit: MascotOutfit.mahya,
          extra: MascotExtra.lantern,
          beard: l.isWoman ? null : MascotBeard.full,
        ),
        MascotFrame.bust,
      ),
      (
        'hepsi-bayram',
        (l) => l.copyWith(
          glasses: MascotGlasses.candy,
          outfit: MascotOutfit.festive,
          extra: l.isWoman ? MascotExtra.balloons : MascotExtra.rooster,
          beard: l.isWoman ? null : MascotBeard.full,
        ),
        MascotFrame.bust,
      ),
    ];
    final out = Directory('build/season/parts')..createSync(recursive: true);
    await tester.runAsync(() async {
      for (final (name, wear, frame) in parts) {
        for (final (who, base) in [('m', man), ('w', MascotLook.woman)]) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)
            ..drawColor(const Color(0xFFFFF9F1), BlendMode.src);
          MascotPortraitPainter(
            wear(base),
            frame: frame,
          ).paint(canvas, const Size.square(440));
          final image = await recorder.endRecording().toImage(440, 440);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/$name-$who.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        }
      }
    });
  });
}
