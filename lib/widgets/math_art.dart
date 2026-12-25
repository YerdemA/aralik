import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/math_look.dart';
import '../core/math_ruler.dart';
import '../core/number_format.dart';
import 'math_skin.dart';

// The drawings of math mode's looks (math_skin.dart): the page, the figures
// on the start screen, the clock, the ruler and the slider's thumb. All
// decorative: the numbers they show are on screen as text too.

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()..color = color;

/// Draws [text] with its centre at [at] (or its left or right edge, for
/// [align] −1 or 1).
void _label(
  Canvas canvas,
  String text,
  Offset at,
  TextStyle style, {
  double align = 0,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(
    canvas,
    at - Offset(painter.width * (align + 1) / 2, painter.height / 2),
  );
  painter.dispose();
}

/// The page behind a math screen.
class MathPagePainter extends CustomPainter {
  const MathPagePainter(this.skin);

  final MathSkin skin;

  static const double _square = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(page, _fill(skin.paper));
    switch (skin.look) {
      case MathLook.chalkboard || MathLook.sand:
        // A soft lighter patch, as if lit from above.
        final light = skin.look == MathLook.chalkboard
            ? skin.grid
            : Color.lerp(skin.paper, skin.panel, .5)!;
        canvas.drawRect(
          page,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.2, -.7),
              radius: 1.1,
              colors: [light, light.withValues(alpha: 0)],
            ).createShader(page),
        );
      case MathLook.notebook:
        final line = _fill(skin.grid);
        for (var x = _square; x < size.width; x += _square) {
          canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), line);
        }
        for (var y = _square; y < size.height; y += _square) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), line);
        }
    }
  }

  @override
  bool shouldRepaint(MathPagePainter old) => old.skin != skin;
}

/// A card with what its look adds on top: the notebook's red margin lines.
class MathMargin extends StatelessWidget {
  const MathMargin({super.key, required this.skin, required this.child});

  final MathSkin skin;
  final Widget child;

  @override
  Widget build(BuildContext context) => skin.look != MathLook.notebook
      ? child
      : CustomPaint(
          foregroundPainter: MarginLinePainter(skin.second),
          child: child,
        );
}

/// Two thin lines along the left edge.
class MarginLinePainter extends CustomPainter {
  const MarginLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final x in const [5.0, 8.5]) {
      canvas.drawLine(
        Offset(x, 2),
        Offset(x, size.height - 2),
        _stroke(color.withValues(alpha: .6), 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(MarginLinePainter old) => old.color != color;
}

/// The figure on a level's card: a right triangle, a pie and a root for
/// the basics; the area under a curve further on. Drawn for 310 × 124.
class TierArt extends StatelessWidget {
  const TierArt({super.key, required this.skin, required this.advanced});

  final MathSkin skin;
  final bool advanced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: _TierPainter.size.width / _TierPainter.size.height,
      child: CustomPaint(painter: _TierPainter(skin, advanced)),
    ),
  );
}

class _TierPainter extends CustomPainter {
  const _TierPainter(this.skin, this.advanced);

  static const size = Size(310, 124);

  final MathSkin skin;
  final bool advanced;

  @override
  void paint(Canvas canvas, Size box) {
    canvas.scale(box.width / size.width);
    final color = switch (skin.look) {
      MathLook.chalkboard => skin.ink,
      MathLook.notebook => skin.accent,
      MathLook.sand => Color.lerp(skin.soft, skin.panel, .15)!,
    };
    final accent = skin.look == MathLook.sand ? skin.accent : skin.second;
    final line = _stroke(color, skin.look == MathLook.notebook ? 2 : 3);
    final area = _fill(skin.mark.withValues(alpha: .45));
    advanced
        ? _curve(canvas, line, area, accent)
        : _basics(canvas, line, area, accent);
  }

  void _basics(Canvas canvas, Paint line, Paint area, Color accent) {
    canvas.drawPath(
      Path()
        ..moveTo(20, 104)
        ..lineTo(116, 104)
        ..lineTo(20, 26)
        ..close()
        ..moveTo(20, 90)
        ..lineTo(34, 90)
        ..lineTo(34, 104),
      line,
    );
    final side = skin.style(17, color: accent);
    _label(canvas, '3', const Offset(9, 66), side);
    _label(canvas, '4', const Offset(68, 115), side);
    _label(canvas, '5', const Offset(80, 54), side);

    const centre = Offset(190, 62);
    final circle = Rect.fromCircle(center: centre, radius: 40);
    // Two thirds, from the top clockwise.
    const sweep = 4 / 3 * math.pi;
    canvas.drawArc(circle, -math.pi / 2, sweep, true, area);
    canvas.drawCircle(centre, 40, line);
    canvas.drawArc(circle, -math.pi / 2, sweep, true, line);
    _label(canvas, '%67', const Offset(210, 74), skin.style(15));

    _label(canvas, '√90', const Offset(275, 49), skin.style(24));
    _label(
      canvas,
      '≈ 9,5',
      const Offset(275, 79),
      skin.style(22, color: accent),
    );
  }

  void _curve(Canvas canvas, Paint line, Paint area, Color accent) {
    final curve = Path()
      ..moveTo(26, 98)
      ..cubicTo(60, 22, 100, 26, 125, 52)
      ..cubicTo(150, 76, 180, 72, 212, 22);
    const from = 50.0, to = 180.0, base = 104.0;
    // The area under it, between a and b.
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(from, 0, to, base));
    canvas.drawPath(
      Path.from(curve)
        ..lineTo(212, base)
        ..lineTo(26, base)
        ..close(),
      area,
    );
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(20, 104)
        ..lineTo(20, 12)
        ..moveTo(15, 20)
        ..lineTo(20, 12)
        ..lineTo(25, 20)
        ..moveTo(12, 104)
        ..lineTo(226, 104)
        ..moveTo(218, 99)
        ..lineTo(226, 104)
        ..lineTo(218, 109)
        // The curve is at these heights at a and b.
        ..moveTo(from, 60)
        ..lineTo(from, base)
        ..moveTo(to, 61)
        ..lineTo(to, base),
      line,
    );
    canvas.drawPath(curve, _stroke(accent, line.strokeWidth + .5));
    _label(canvas, 'a', const Offset(from, 115), skin.style(16));
    _label(canvas, 'b', const Offset(to, 115), skin.style(16));
    _label(canvas, '∫ f(x) dx', const Offset(268, 55), skin.style(21));
    _label(
      canvas,
      'sin 30°',
      const Offset(268, 83),
      skin.style(20, color: accent),
    );
  }

  @override
  bool shouldRepaint(_TierPainter old) =>
      old.skin != skin || old.advanced != advanced;
}

/// The time left as a drawing: a chalk ring, a pencil that gets shorter, or
/// a sandglass running out. [left] goes 1 → 0.
class MathClockFace extends StatelessWidget {
  const MathClockFace({
    super.key,
    required this.skin,
    required this.left,
    required this.color,
  });

  final MathSkin skin;
  final double left;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: switch (skin.look) {
      MathLook.chalkboard => const Size.square(24),
      MathLook.notebook => const Size(40, 14),
      MathLook.sand => const Size(20, 26),
    },
    painter: _ClockPainter(skin, left.clamp(0, 1), color),
  );
}

class _ClockPainter extends CustomPainter {
  const _ClockPainter(this.skin, this.left, this.color);

  final MathSkin skin;
  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (skin.look) {
      case MathLook.chalkboard:
        final ring = Rect.fromLTWH(2, 2, w - 4, h - 4);
        canvas.drawOval(ring, _stroke(skin.todo, 4));
        canvas.drawArc(
          ring,
          -math.pi / 2,
          left * 2 * math.pi,
          false,
          _stroke(color, 4),
        );
      case MathLook.notebook:
        // The eraser stays put on the right; the wood is used up.
        const eraser = 9.0, tip = 8.0;
        final start = (w - eraser - tip) * (1 - left);
        final body = Path()
          ..moveTo(start, h / 2)
          ..lineTo(start + tip, 1)
          ..lineTo(w - eraser, 1)
          ..lineTo(w - eraser, h - 1)
          ..lineTo(start + tip, h - 1)
          ..close();
        canvas.drawPath(body, _fill(const Color(0xFFE9C65A)));
        canvas.drawPath(body, _stroke(color, 1.2));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(w - eraser, 1, w, h - 1),
            const Radius.circular(3),
          ),
          _fill(const Color(0xFFE39A92)),
        );
      case MathLook.sand:
        final middle = Offset(w / 2, h / 2);
        final glass = Path()
          ..moveTo(3, 3)
          ..lineTo(w - 3, 3)
          ..lineTo(middle.dx + 1, middle.dy)
          ..lineTo(w - 3, h - 3)
          ..lineTo(3, h - 3)
          ..lineTo(middle.dx - 1, middle.dy)
          ..close();
        canvas.drawPath(glass, _fill(skin.panel));
        canvas.save();
        canvas.clipPath(glass);
        final half = h / 2 - 3;
        canvas.drawRect(
          Rect.fromLTRB(0, middle.dy - half * left, w, middle.dy),
          _fill(color),
        );
        canvas.drawRect(
          Rect.fromLTRB(0, h - 3 - half * (1 - left), w, h - 3),
          _fill(color),
        );
        canvas.restore();
        canvas.drawPath(glass, _stroke(skin.ink, 1.3));
        for (final y in [2.0, h - 2]) {
          canvas.drawLine(Offset(2, y), Offset(w - 2, y), _stroke(skin.ink, 3));
        }
    }
  }

  @override
  bool shouldRepaint(_ClockPainter old) =>
      old.left != left || old.color != color || old.skin != skin;
}

/// The interval on a ruler, a chalk number line or a groove in the sand,
/// growing with the slider. [widest] is the slider's full interval: the
/// line covers it, so it stays still while the slider moves.
class MathRuler extends StatelessWidget {
  const MathRuler({
    super.key,
    required this.skin,
    required this.guess,
    required this.low,
    required this.high,
    required this.widest,
  });

  static const double height = 116;

  final MathSkin skin;
  final int guess;
  final int low;
  final int high;
  final ({int low, int high}) widest;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size.fromHeight(height),
      painter: _RulerPainter(skin, guess, low, high, widest),
    ),
  );
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter(this.skin, this.guess, this.low, this.high, this.widest);

  final MathSkin skin;
  final int guess;
  final int low;
  final int high;
  final ({int low, int high}) widest;

  static const double _side = 14;

  @override
  void paint(Canvas canvas, Size size) {
    double x(num value) =>
        _side +
        rulerPosition(value, low: widest.low, high: widest.high) *
            (size.width - 2 * _side);
    // A zero-width interval stays visible.
    final centre = x(guess);
    final a = math.min(x(low), centre - 2), b = math.max(x(high), centre + 2);
    final ticks = rulerTicks(widest.low, widest.high);

    switch (skin.look) {
      case MathLook.chalkboard:
        _chalk(canvas, size, a, b, centre);
      case MathLook.notebook:
        _wood(canvas, size, a, b, centre);
      case MathLook.sand:
        _groove(canvas, size, a, b, centre);
    }

    final tick = _stroke(skin.ink, skin.look == MathLook.chalkboard ? 2.5 : 1.5)
      ..strokeCap = StrokeCap.butt;
    final (top, length, text) = switch (skin.look) {
      MathLook.chalkboard => (61.0, 14.0, 90.0),
      MathLook.notebook => (56.0, 15.0, 86.0),
      MathLook.sand => (81.0, 6.0, 99.0),
    };
    if (skin.look == MathLook.notebook) {
      for (final v in rulerMinorTicks(ticks, widest.low, widest.high)) {
        canvas.drawLine(Offset(x(v), top), Offset(x(v), top + 8), tick);
      }
    }
    final style = skin.style(
      14,
      color: skin.look == MathLook.notebook ? skin.ink : skin.soft,
    );
    // Neighbouring numbers never touch: on a tie the later one is left out.
    var free = double.negativeInfinity;
    for (final v in ticks) {
      final at = x(v);
      canvas.drawLine(Offset(at, top), Offset(at, top + length), tick);
      final label = TextPainter(
        text: TextSpan(text: formatNumber(v), style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final last = math.max(3.0, size.width - label.width - 3);
      final left = (at - label.width / 2).clamp(3.0, last);
      if (left >= free) {
        label.paint(canvas, Offset(left, text - label.height / 2));
        free = left + label.width + 8;
      }
      label.dispose();
    }
    _label(
      canvas,
      formatNumber(guess),
      Offset(_guessAt(centre, size), 12),
      skin.style(
        20,
        color: skin.look == MathLook.notebook ? skin.accent : skin.second,
      ),
    );
  }

  /// Keeps the guess above its place, but on the canvas.
  double _guessAt(double centre, Size size) {
    final half = formatNumber(guess).length * 6.0;
    return centre.clamp(half, math.max(half, size.width - half));
  }

  void _chalk(Canvas canvas, Size size, double a, double b, double centre) {
    const y = 68.0;
    final line = _stroke(skin.ink, 3);
    canvas.drawPath(
      Path()
        ..moveTo(4, y)
        ..lineTo(size.width - 4, y)
        ..moveTo(12, y - 7)
        ..lineTo(3, y)
        ..lineTo(12, y + 7)
        ..moveTo(size.width - 12, y - 7)
        ..lineTo(size.width - 3, y)
        ..lineTo(size.width - 12, y + 7),
      line,
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(a, y - 26, b, y - 2));
    for (var s = a - 14; s < b; s += 10) {
      canvas.drawLine(
        Offset(s, y - 2),
        Offset(s + 13, y - 26),
        _stroke(skin.mark, 2.5),
      );
    }
    canvas.restore();
    for (final s in [a, b]) {
      canvas.drawLine(
        Offset(s, y - 28),
        Offset(s, y + 12),
        _stroke(skin.mark, 4),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(centre, 26)
        ..lineTo(centre, 38)
        ..moveTo(centre - 5, 33)
        ..lineTo(centre, 39)
        ..lineTo(centre + 5, 33),
      _stroke(skin.second, 3),
    );
  }

  void _wood(Canvas canvas, Size size, double a, double b, double centre) {
    const top = 56.0, bottom = 102.0;
    final ruler = Rect.fromLTRB(1, top, size.width - 1, bottom);
    canvas.drawRect(
      ruler,
      _fill(skin.isLight ? const Color(0xFFEBD9A8) : const Color(0xFF3D3A2C)),
    );
    canvas.drawRect(Rect.fromLTRB(a, top, b, top + 20), _fill(skin.mark));
    canvas.drawRect(ruler, _stroke(const Color(0xFFA98F55), 1.5));
    // A brace from one end of the interval to the other, its tip at the
    // guess.
    canvas.drawPath(
      Path()
        ..moveTo(a, top - 4)
        ..cubicTo(a, top - 22, centre, top - 8, centre, top - 28)
        ..cubicTo(centre, top - 8, b, top - 22, b, top - 4),
      _stroke(skin.accent, 2.5),
    );
  }

  void _groove(Canvas canvas, Size size, double a, double b, double centre) {
    const y = 70.0;
    canvas.drawLine(
      const Offset(10, y),
      Offset(size.width - 10, y),
      _stroke(skin.grid, 16),
    );
    canvas.drawLine(
      Offset(a, y),
      Offset(b, y),
      _stroke(skin.accent.withValues(alpha: .75), 11),
    );
    canvas.drawArc(
      Rect.fromLTRB(a, 32, b, 32 + 2 * (y - 8 - 32)),
      math.pi,
      math.pi,
      false,
      _stroke(skin.soft.withValues(alpha: .7), 2.5),
    );
    canvas.drawLine(
      Offset(centre, 27),
      Offset(centre, y - 6),
      _stroke(skin.second, 3.5),
    );
    for (final s in [a, b]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s, y), width: 24, height: 22),
        _fill(const Color(0xFF6F6455)),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s - 3, y - 4), width: 11, height: 7),
        _fill(const Color(0xFFA0947F)),
      );
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.guess != guess ||
      old.low != low ||
      old.high != high ||
      old.widest != widest ||
      old.skin != skin;
}

/// The slider's thumb: a piece of chalk, an eraser or a pebble.
class MathThumb extends SliderComponentShape {
  const MathThumb(this.skin);

  final MathSkin skin;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(38, 40);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    RRect block(double width, double height, double radius) =>
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: width, height: height),
          Radius.circular(radius),
        );
    switch (skin.look) {
      case MathLook.chalkboard:
        canvas.drawRRect(block(18, 40, 6), _fill(const Color(0xFFF6F5EC)));
        canvas.drawLine(
          center + const Offset(-9, 7),
          center + const Offset(9, 7),
          _stroke(const Color(0xFFC9CCBF), 2),
        );
      case MathLook.notebook:
        final eraser = block(30, 34, 6);
        canvas.drawRRect(eraser, _fill(const Color(0xFFE39A92)));
        canvas.save();
        canvas.clipRRect(eraser);
        canvas.drawRect(
          Rect.fromLTRB(
            eraser.left,
            center.dy + 5,
            eraser.right,
            eraser.bottom,
          ),
          _fill(const Color(0xFF6F93BF)),
        );
        canvas.restore();
        canvas.drawRRect(
          eraser,
          _stroke(skin.isLight ? skin.ink : skin.paper, 1.5),
        );
      case MathLook.sand:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: 38, height: 34),
          _fill(const Color(0xFF5F6B34)),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: center + const Offset(-5, -6),
            width: 16,
            height: 10,
          ),
          _fill(const Color(0xFF8C9858)),
        );
    }
  }

  @override
  bool operator ==(Object other) => other is MathThumb && other.skin == skin;

  @override
  int get hashCode => skin.hashCode;
}
