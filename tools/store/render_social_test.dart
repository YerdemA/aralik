// Draws the Ramazan and bayram posts for Instagram and LinkedIn into
// build/social/: the event pictures with a slogan. Not for the stores, which
// refuse text in event images (render_event_test.dart draws theirs).
//
//   flutter test tools/store/render_social_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aralik/core/season_look.dart';
import 'package:aralik/core/strings.dart';
import 'package:aralik/widgets/season_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phone_frame.dart';

/// Size, the part for the drawing, the part for the text, size of the
/// slogan, and whether the text is centred.
const _formats = [
  (
    'instagram-gonderi-1080x1350',
    Size(1080, 1350),
    Rect.fromLTWH(0, 470, 1080, 880),
    Rect.fromLTWH(70, 180, 940, 400),
    84.0,
    true,
  ),
  // Instagram lays its own controls over the top 250 and bottom 340.
  (
    'instagram-hikaye-1080x1920',
    Size(1080, 1920),
    Rect.fromLTWH(0, 590, 1080, 1230),
    Rect.fromLTWH(70, 280, 940, 400),
    90.0,
    true,
  ),
  (
    'linkedin-1200x627',
    Size(1200, 627),
    Rect.fromLTWH(590, 0, 610, 627),
    Rect.fromLTWH(60, 90, 560, 480),
    58.0,
    false,
  ),
];

const _posts = [
  (
    'ramazan',
    SeasonLook.ramadan,
    'Ramazan’da her gün\n5 soru, kabaca\nbilmen yeter.',
    '8 Şubat – 8 Mart',
  ),
  (
    'bayram',
    SeasonLook.eid,
    'Maskotunun\nbayramlığı hazır,\ngel al!',
    '9 – 11 Mart',
  ),
];

TextPainter _text(
  String text,
  double size,
  Color color,
  FontWeight weight,
  double width,
  bool centred,
) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: 'Roboto',
      fontSize: size,
      height: 1.14,
      letterSpacing: -size * .02,
      fontWeight: weight,
      color: color,
    ),
  ),
  textAlign: centred ? TextAlign.center : TextAlign.left,
  textDirection: TextDirection.ltr,
)..layout(minWidth: centred ? width : 0, maxWidth: width);

/// Width of the longest line.
double _ink(TextPainter text) =>
    text.computeLineMetrics().map((l) => l.width).reduce(math.max);

void main() {
  testWidgets('renders the social posts', (tester) async {
    await tester.runAsync(() async {
      await loadPhoneFonts();
      final out = Directory('build/social')..createSync(recursive: true);
      for (final (name, look, slogan, dates) in _posts) {
        for (final (kind, size, scene, box, font, centred) in _formats) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final lines = [
            _text(
              dates,
              font * .46,
              look.glow,
              FontWeight.w700,
              box.width,
              centred,
            ),
            _text(
              slogan,
              font,
              Colors.white,
              FontWeight.w900,
              box.width,
              centred,
            ),
            _text(
              "${AppStrings.appName} · App Store ve Google Play’de",
              font * .42,
              Colors.white,
              FontWeight.w500,
              box.width,
              centred,
            ),
          ];
          final gap = font * .28;
          final height = lines.fold(0.0, (sum, l) => sum + l.height) + 2 * gap;
          var y = centred ? box.top : box.top + (box.height - height) / 2;
          final widest = lines.map(_ink).reduce(math.max);
          paintSeasonPoster(
            canvas,
            size,
            look,
            scene: scene,
            quiet: Rect.fromLTWH(
              centred ? (size.width - widest) / 2 : box.left,
              y,
              widest,
              height,
            ).inflate(14),
          );
          for (final line in lines) {
            line.paint(canvas, Offset(box.left, y));
            y += line.height + gap;
          }
          final image = await recorder.endRecording().toImage(
            size.width.toInt(),
            size.height.toInt(),
          );
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/$name-$kind.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        }
      }
    });
  });
}
