import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';

/// The transfer code as a picture for the gallery, with where to type it.
Future<Uint8List> renderCodeImage(String code) async {
  const size = Size(1080, 1080);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.heroTop, Palette.heroBottom],
        ).createShader(Offset.zero & size),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(60, 400, 960, 240),
        const Radius.circular(40),
      ),
      Paint()..color = const Color(0xFFFFF9F1),
    );
  void text(String value, double y, double fontSize, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: color,
          height: 1.3,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: 920, maxWidth: 920);
    painter
      ..paint(canvas, Offset(80, y - painter.height / 2))
      ..dispose();
  }

  text(AppStrings.appName, 170, 88, Colors.white);
  text(AppStrings.backupCodeTitle, 300, 52, Colors.white70);
  text(code, 520, 104, Palette.heroBottom);
  text(AppStrings.backupCodeImageHint, 800, 44, Colors.white);
  final image = await recorder.endRecording().toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
