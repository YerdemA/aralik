// Draws the pictures of the Ramazan and bayram events for the App Store
// (In-App Events) and Google Play (promotional content) into build/events/.
// Without text, as both stores ask.
//
//   flutter test tools/store/render_event_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aralik/core/season_look.dart';
import 'package:aralik/widgets/season_art.dart';
import 'package:flutter_test/flutter_test.dart';

const _sizes = {
  // Both stores' wide card.
  'yatay-1920x1080': ui.Size(1920, 1080),
  // The App Store's event page.
  'dikey-1080x1920': ui.Size(1080, 1920),
  // Google Play.
  'kare-1080x1080': ui.Size(1080, 1080),
};

void main() {
  testWidgets('renders the event pictures', (tester) async {
    await tester.runAsync(() async {
      final out = Directory('build/events')..createSync(recursive: true);
      for (final (name, look) in [
        ('ramazan', SeasonLook.ramadan),
        ('bayram', SeasonLook.eid),
      ]) {
        for (final MapEntry(key: kind, value: size) in _sizes.entries) {
          final recorder = ui.PictureRecorder();
          paintSeasonPoster(ui.Canvas(recorder), size, look);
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
