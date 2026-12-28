import 'package:flutter/material.dart';

import '../core/mascot_look.dart';
import 'philosopher.dart';

/// How much of the mascot a portrait shows.
enum MascotFrame {
  /// Head and shoulders.
  portrait(0.5, 1.25),

  /// Close on the face (the editor's option tiles).
  face(0.5, 1.6),

  /// Down to the chest: clothes and what hangs round the neck.
  bust(0.42, 0.95);

  const MascotFrame(this.headY, this.scale);

  final double headY;
  final double scale;
}

/// A player's mascot, head and shoulders, eyes open: the mascot editor and
/// the players' faces in duels and tournaments. Decorative, so screen
/// readers skip it.
class MascotPortrait extends StatelessWidget {
  const MascotPortrait({
    super.key,
    required this.look,
    required this.size,
    this.frame = MascotFrame.portrait,
  });

  final MascotLook look;
  final double size;
  final MascotFrame frame;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: MascotPortraitPainter(look, frame: frame),
        ),
      ),
    );
  }
}

class MascotPortraitPainter extends CustomPainter {
  const MascotPortraitPainter(this.look, {this.frame = MascotFrame.portrait});

  final MascotLook look;
  final MascotFrame frame;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 1, 1));
    // Long beards and hats need the room: the head a little below centre.
    Philosopher(look: look).paintPhilosopher(
      canvas,
      Offset(0.5, frame.headY),
      frame.scale,
      awake: true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MascotPortraitPainter old) =>
      old.look != look || old.frame != frame;
}
