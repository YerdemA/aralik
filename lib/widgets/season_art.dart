import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/season_look.dart';
import '../core/strings.dart';

/// The season's drawing on a mascot card: fills the space between the
/// card's text and its button, and runs [bleed] past its sides, to the
/// card's edges. Decorative, so screen readers skip it.
class SeasonScene extends StatelessWidget {
  const SeasonScene({
    super.key,
    required this.look,
    required this.mascotSize,
    required this.bleed,
  });

  final SeasonLook look;
  final double mascotSize;
  final double bleed;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ScenePainter(look, mascotSize, bleed),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.look, this.mascotSize, this.bleed);

  final SeasonLook look;
  final double mascotSize;
  final double bleed;

  /// How far the drawing runs on behind the button and the card's foot.
  static const _foot = 80.0;

  Color get _glow => look.glow;

  @override
  void paint(Canvas canvas, Size size) {
    // Free height above the mascot's head.
    final sky = size.height - mascotSize * .84;
    switch (look.art) {
      case SeasonArt.none:
        return;
      case SeasonArt.mahya:
        _stars(canvas, size, 26);
        _mosque(
          canvas,
          size,
          sky,
          const Color(0xFF071730).withValues(alpha: .78),
        );
      case SeasonArt.tile:
        _tiles(canvas, size);
        _lanterns(canvas, size);
      case SeasonArt.candy:
        _confetti(canvas, size);
        _bunting(canvas, size);
        _sweets(canvas, size);
      case SeasonArt.morning:
        _sunrise(canvas, size);
        _mosque(
          canvas,
          size,
          -1, // no mahya by day
          const Color(0xFF4A2A52),
        );
        _balloons(canvas, size);
    }
  }

  // Ramazan night

  void _stars(Canvas canvas, Size size, int count) {
    final rng = math.Random(7);
    for (var i = 0; i < count; i++) {
      final at = Offset(
        -bleed + rng.nextDouble() * (size.width + 2 * bleed),
        rng.nextDouble() * size.height * .8,
      );
      canvas.drawCircle(
        at,
        .7 + rng.nextDouble() * 1.1,
        Paint()
          ..color = Colors.white.withValues(
            alpha: .25 + rng.nextDouble() * .45,
          ),
      );
    }
  }

  /// A domed mosque with two minarets; with enough [sky] a mahya hangs
  /// between them.
  void _mosque(Canvas canvas, Size size, double sky, Color color) {
    final ground = size.height + _foot;
    final w = size.width;
    final paint = Paint()..color = color;
    final lights = sky >= 54;
    final left = w * .07;
    final right = w * .93;
    final top = lights ? math.max(4.0, sky - 120) : size.height * .22;

    final base = size.height * .80;
    final path = Path()
      ..addRect(Rect.fromLTRB(-bleed, base, w + bleed, ground));
    void dome(double x, double y, double r) {
      path.addPath(
        Path()
          ..moveTo(x - r, y)
          ..cubicTo(
            x - r,
            y - r * .75,
            x - r * .35,
            y - r * .95,
            x,
            y - r * 1.12,
          )
          ..cubicTo(x + r * .35, y - r * .95, x + r, y - r * .75, x + r, y)
          ..close()
          ..addRect(Rect.fromLTRB(x - 1, y - r * 1.12 - 10, x + 1, y - r)),
        Offset.zero,
      );
    }

    dome(w * .42, base + 1, w * .15);
    dome(w * .225, base + 1, w * .07);
    dome(w * .62, base + 1, w * .08);
    dome(w * .77, base + 1, w * .07);
    for (final x in [left, right]) {
      path
        ..addRect(Rect.fromLTRB(x - 4.5, top + 26, x + 4.5, ground))
        ..addRect(Rect.fromLTRB(x - 7.5, top + 44, x + 7.5, top + 49))
        ..addPath(
          Path()
            ..moveTo(x - 5.5, top + 27)
            ..lineTo(x, top)
            ..lineTo(x + 5.5, top + 27)
            ..close(),
          Offset.zero,
        );
    }
    // One layer, so overlapping parts do not darken each other.
    canvas.saveLayer(
      null,
      Paint()..color = Colors.black.withValues(alpha: color.a),
    );
    canvas.drawPath(path, paint..color = color.withValues(alpha: 1));
    canvas.restore();

    if (!lights && look.art == SeasonArt.mahya) {
      _crescent(canvas, Offset(w * .42, base + 1 - w * .15 * 1.12 - 15));
    }
    if (!lights) return;
    for (final x in [left, right]) {
      for (final dx in [-6.0, -2.0, 2.0, 6.0]) {
        _light(canvas, Offset(x + dx, top + 42), 1.1);
      }
    }
    _mahya(canvas, left + 9, right - 9, top + 40, sky - top - 44);
  }

  /// On the dome when there is no mahya it would run into.
  void _crescent(Canvas canvas, Offset tip) {
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: tip, radius: 6)),
        Path()..addOval(
          Rect.fromCircle(center: tip + const Offset(2.6, -2), radius: 5),
        ),
      ),
      Paint()..color = _glow,
    );
  }

  void _light(Canvas canvas, Offset at, double r) {
    canvas
      ..drawCircle(at, r * 2.3, Paint()..color = _glow.withValues(alpha: .22))
      ..drawCircle(at, r, Paint()..color = _glow);
  }

  /// The greeting in lamps on two sagging ropes.
  void _mahya(Canvas canvas, double x0, double x1, double y, double room) {
    final lines = room >= 50 ? AppStrings.mahya : [AppStrings.mahya.last];
    final cols = lines.map((l) => l.length * 6 - 1).reduce(math.max);
    final pitch = math.min((x1 - x0 - 24) / cols, room >= 50 ? 3.9 : 3.4);
    final rope = Paint()
      ..color = _glow.withValues(alpha: .35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    double sag(double x) {
      final t = (x - x0) / (x1 - x0);
      return 4 * t * (1 - t) * 7;
    }

    for (final (i, line) in lines.indexed) {
      final top = y + i * pitch * 10.5;
      canvas.drawPath(
        Path()
          ..moveTo(x0, top)
          ..quadraticBezierTo((x0 + x1) / 2, top + 14, x1, top),
        rope,
      );
      var x = (x0 + x1 - (line.length * 6 - 1) * pitch) / 2;
      for (final letter in line.split('')) {
        final rows = _lamps[letter];
        if (rows != null) {
          for (final (r, bits) in rows.indexed) {
            for (var c = 0; c < 5; c++) {
              if (bits & (16 >> c) == 0) continue;
              final at = x + c * pitch;
              // Row 0 holds the dot of the İ, the last one the Ş's tail.
              _light(
                canvas,
                Offset(at, top + sag(at) + (r + .6) * pitch),
                pitch * .33,
              );
            }
          }
        }
        x += 6 * pitch;
      }
    }
  }

  /// 5 × 9 lamps per letter: a row for the İ's dot, seven for the letter,
  /// one for the Ş's tail.
  static const _lamps = {
    'A': [0, 14, 17, 17, 31, 17, 17, 17, 0],
    'D': [0, 30, 17, 17, 17, 17, 17, 30, 0],
    'E': [0, 31, 16, 16, 30, 16, 16, 31, 0],
    'G': [0, 14, 17, 16, 23, 17, 17, 14, 0],
    'H': [0, 17, 17, 17, 31, 17, 17, 17, 0],
    'L': [0, 16, 16, 16, 16, 16, 16, 31, 0],
    'M': [0, 17, 27, 21, 21, 17, 17, 17, 0],
    'N': [0, 17, 25, 21, 19, 17, 17, 17, 0],
    'O': [0, 14, 17, 17, 17, 17, 17, 14, 0],
    'R': [0, 30, 17, 17, 30, 20, 18, 17, 0],
    'Z': [0, 31, 1, 2, 4, 8, 16, 31, 0],
    'İ': [4, 0, 14, 4, 4, 4, 4, 14, 0],
    'Ş': [0, 15, 16, 16, 14, 1, 1, 30, 4],
  };

  // Ramazan tiles

  /// Eight-pointed stars and crosses, faint over the whole card.
  void _tiles(Canvas canvas, Size size) {
    const cell = 46.0;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()..color = Colors.white.withValues(alpha: .045);
    // From above the card's text; the card clips it.
    for (var y = 20 - 6 * cell; y < size.height + _foot + cell; y += cell) {
      for (var x = -bleed; x < size.width + bleed + cell; x += cell) {
        final star = Path();
        for (var i = 0; i < 16; i++) {
          final r = cell * (i.isEven ? .5 : .383);
          final a = math.pi / 8 * i;
          final p = Offset(x + r * math.cos(a), y + r * math.sin(a));
          i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        star.close();
        canvas
          ..drawPath(star, fill)
          ..drawPath(star, line)
          ..drawCircle(Offset(x, y), cell * .13, line);
      }
    }
  }

  void _lanterns(Canvas canvas, Size size) {
    final h = size.height;
    for (final (x, drop, scale) in [
      (.13, .46, 1.0),
      (.36, .24, .72),
      (.56, .40, .6),
    ]) {
      _lantern(
        canvas,
        Offset(size.width * x, h * drop),
        scale * (h / 210).clamp(.7, 1.35),
      );
    }
  }

  void _lantern(Canvas canvas, Offset at, double s) {
    final metal = Paint()..color = const Color(0xFFE2A93B);
    canvas.drawLine(
      Offset(at.dx, 4),
      at,
      Paint()
        ..color = metal.color.withValues(alpha: .8)
        ..strokeWidth = 1.3,
    );
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(s)
      ..drawCircle(
        const Offset(0, 34),
        46,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  _glow.withValues(alpha: .45),
                  _glow.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: const Offset(0, 34), radius: 46),
              ),
      )
      ..drawPath(
        Path()
          ..moveTo(-13, 16)
          ..quadraticBezierTo(-10, 4, 0, 0)
          ..quadraticBezierTo(10, 4, 13, 16)
          ..close(),
        metal,
      );
    final glass = Path()
      ..moveTo(-13, 18)
      ..lineTo(13, 18)
      ..lineTo(17, 34)
      ..lineTo(10, 52)
      ..lineTo(-10, 52)
      ..lineTo(-17, 34)
      ..close();
    canvas
      ..drawPath(
        glass,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFFF3C4), Color(0xFFF2A33A)],
          ).createShader(const Rect.fromLTRB(-20, 14, 20, 56)),
      )
      ..drawPath(
        glass,
        Paint()
          ..color = metal.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    final bar = Paint()
      ..color = metal.color
      ..strokeWidth = 1.6;
    canvas
      ..drawLine(const Offset(-5, 18), const Offset(-4, 52), bar)
      ..drawLine(const Offset(5, 18), const Offset(4, 52), bar)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-15, 14, 15, 19),
          const Radius.circular(2),
        ),
        metal,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-12, 51, 12, 57),
          const Radius.circular(2),
        ),
        metal,
      )
      ..drawCircle(const Offset(0, 61), 3, metal)
      ..restore();
  }

  // Bayram

  static const _party = [
    Color(0xFFFFD24A),
    Color(0xFF5FE0D0),
    Color(0xFFFF8FB8),
    Color(0xFF8EC5FF),
    Color(0xFFFFA25C),
  ];

  void _confetti(Canvas canvas, Size size) {
    final rng = math.Random(4);
    for (var i = 0; i < 46; i++) {
      canvas
        ..save()
        ..translate(
          -bleed + rng.nextDouble() * (size.width + 2 * bleed),
          36 + rng.nextDouble() * (size.height - 10),
        )
        ..rotate(rng.nextDouble() * math.pi)
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-3.5, -1.6, 7, 3.2),
            const Radius.circular(1.2),
          ),
          Paint()..color = _party[i % _party.length].withValues(alpha: .6),
        )
        ..restore();
    }
  }

  void _bunting(Canvas canvas, Size size) {
    final x0 = -bleed;
    final x1 = size.width + bleed;
    const y = 8.0;
    const sag = 44.0;
    Offset at(double t) =>
        Offset(x0 + (x1 - x0) * t, y + 4 * t * (1 - t) * sag / 2);
    const flags = 11;
    for (var i = 0; i < flags; i++) {
      final a = at((i + .12) / flags);
      final b = at((i + .88) / flags);
      final mid = Offset.lerp(a, b, .5)!;
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(mid.dx, mid.dy + 25)
          ..close(),
        Paint()..color = _party[i % _party.length],
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(x0, y)
        ..quadraticBezierTo((x0 + x1) / 2, y + sag, x1, y),
      Paint()
        ..color = Colors.white.withValues(alpha: .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _sweets(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width;
    final s = (h / 210).clamp(.7, 1.3);
    _sweet(canvas, Offset(w * .13, h * .48), -.45, s, _party[1]);
    _sweet(canvas, Offset(w * .40, h * .56), .5, s * .85, _party[0]);
    _sweet(canvas, Offset(w * .20, h * .76), .2, s * .95, _party[2]);
  }

  void _sweet(Canvas canvas, Offset at, double angle, double s, Color color) {
    final wrap = Paint()..color = Color.lerp(color, Colors.white, .35)!;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(s);
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(side * 14, 0)
          ..lineTo(side * 31, -12)
          ..quadraticBezierTo(side * 26, 0, side * 31, 12)
          ..close(),
        wrap,
      );
    }
    final ball = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 17));
    canvas
      ..drawPath(ball, Paint()..color = color)
      ..save()
      ..clipPath(ball);
    for (final x in [-13.0, 0.0, 13.0]) {
      canvas.drawLine(
        Offset(x - 6, 20),
        Offset(x + 6, -20),
        Paint()
          ..color = Colors.white.withValues(alpha: .55)
          ..strokeWidth = 5,
      );
    }
    canvas
      ..restore()
      ..restore();
  }

  void _sunrise(Canvas canvas, Size size) {
    final sun = Offset(size.width * .34, size.height * .74);
    final r = size.height * .9;
    canvas.drawCircle(
      sun,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD98A).withValues(alpha: .75),
            const Color(0xFFFFB36B).withValues(alpha: .25),
            const Color(0xFFFFB36B).withValues(alpha: 0),
          ],
          stops: const [0, .45, 1],
        ).createShader(Rect.fromCircle(center: sun, radius: r)),
    );
    canvas.drawCircle(sun, size.height * .17, Paint()..color = _glow);
  }

  void _balloons(Canvas canvas, Size size) {
    final h = size.height;
    final s = (h / 210).clamp(.7, 1.3);
    final hand = Offset(size.width * .62, h + 6);
    for (final (x, y, color) in [
      (.50, .20, _party[2]),
      (.62, .08, _party[0]),
      (.40, .36, _party[1]),
    ]) {
      final c = Offset(size.width * x, h * y + 16);
      canvas
        ..drawPath(
          Path()
            ..moveTo(c.dx, c.dy + 20 * s)
            ..quadraticBezierTo(c.dx, h * .7, hand.dx, hand.dy),
          Paint()
            ..color = Colors.white.withValues(alpha: .6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        )
        ..drawOval(
          Rect.fromCenter(center: c, width: 32 * s, height: 39 * s),
          Paint()..color = color,
        )
        ..drawOval(
          Rect.fromCenter(
            center: c + Offset(-7 * s, -9 * s),
            width: 7 * s,
            height: 11 * s,
          ),
          Paint()..color = Colors.white.withValues(alpha: .55),
        );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.look != look || old.mascotSize != mascotSize || old.bleed != bleed;
}
