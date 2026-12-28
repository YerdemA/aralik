import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/year_awards.dart';

/// The medal of a "Yılın Enleri" award: the category's symbol on a ribbon
/// medal whose metal tells how often it was won ([AwardTier]); from the
/// second time on, rays and a "×2" too.
class AwardMedal extends StatelessWidget {
  const AwardMedal({
    super.key,
    required this.kind,
    this.times = 1,
    this.size = 72,
  });

  final AwardKind kind;
  final int times;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MedalPainter(
      kind,
      times,
      DefaultTextStyle.of(context).style.fontFamily,
    ),
    child: Semantics(
      image: true,
      label: AppStrings.awardMedal(kind.title, times),
      child: SizedBox.square(dimension: size),
    ),
  );
}

/// Draws on a 100 × 100 field.
class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.kind, this.times, this.fontFamily);

  final AwardKind kind;
  final int times;
  final String? fontFamily;

  static const _centre = Offset(50, 43);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 100);
    final tier = AwardTier.of(times);
    if (times > 1) _rays(canvas, tier);
    _ribbon(canvas, tier);
    _disc(canvas, tier);
    canvas.save();
    canvas.translate(_centre.dx, _centre.dy);
    canvas.scale(.82);
    final symbol = _symbol(kind);
    canvas.drawPath(
      symbol.shift(const Offset(0, 1.8)),
      Paint()..color = Colors.black.withValues(alpha: .35),
    );
    canvas.drawPath(
      symbol,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, tier.light],
        ).createShader(const Rect.fromLTRB(-26, -28, 26, 28)),
    );
    canvas.restore();
    if (times > 1) _count(canvas, tier);
    canvas.restore();
  }

  void _rays(Canvas canvas, AwardTier tier) {
    final rays = Path();
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final reach = i.isEven ? 49.0 : 45.0;
      rays
        ..moveTo(_centre.dx, _centre.dy)
        ..lineTo(
          _centre.dx + reach * math.cos(a - .085),
          _centre.dy + reach * math.sin(a - .085),
        )
        ..lineTo(
          _centre.dx + reach * math.cos(a + .085),
          _centre.dy + reach * math.sin(a + .085),
        )
        ..close();
    }
    canvas.drawPath(rays, Paint()..color = tier.mid.withValues(alpha: .55));
  }

  void _ribbon(Canvas canvas, AwardTier tier) {
    for (final side in const [-1.0, 1.0]) {
      Offset at(double x, double y) => Offset(50 + side * x, y);
      canvas.drawPath(
        Path()..addPolygon([
          at(4, 66),
          at(24, 62),
          at(31, 97),
          at(20.5, 91),
          at(13, 99),
        ], true),
        Paint()..color = tier.dark,
      );
      canvas.drawPath(
        Path()
          ..addPolygon([at(9, 66), at(17, 64), at(22, 92), at(15, 96)], true),
        Paint()..color = tier.mid,
      );
    }
  }

  void _disc(Canvas canvas, AwardTier tier) {
    // A scalloped rim.
    final rim = Path();
    const points = 120, waves = 20;
    for (var i = 0; i < points; i++) {
      final a = i * 2 * math.pi / points;
      final r = 38.5 + 1.5 * math.cos(a * waves);
      final p = _centre + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? rim.moveTo(p.dx, p.dy) : rim.lineTo(p.dx, p.dy);
    }
    rim.close();
    final box = Rect.fromCircle(center: _centre, radius: 40);
    canvas.drawPath(
      rim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tier.light, tier.mid, tier.dark, tier.mid],
          stops: const [0, .38, .8, 1],
        ).createShader(box),
    );
    canvas.drawCircle(
      _centre,
      31,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.5),
          radius: 1.1,
          colors: [tier.dark, tier.deep],
        ).createShader(Rect.fromCircle(center: _centre, radius: 31)),
    );
    canvas.drawCircle(
      _centre,
      31,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = tier.light.withValues(alpha: .85),
    );
  }

  void _count(Canvas canvas, AwardTier tier) {
    final text = TextPainter(
      text: TextSpan(
        text: '×$times',
        style: TextStyle(
          color: tier.deep,
          fontFamily: fontFamily,
          fontSize: 15,
          height: 1,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(50, 84),
        width: text.width + 13,
        height: 20,
      ),
      const Radius.circular(10),
    );
    canvas
      ..drawRRect(pill, Paint()..color = tier.light)
      ..drawRRect(
        pill,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = tier.dark,
      );
    text.paint(canvas, Offset(50 - text.width / 2, 84 - text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_MedalPainter old) =>
      old.kind != kind || old.times != times || old.fontFamily != fontFamily;
}

/// Each category's symbol around (0, 0), within ±28.
Path _symbol(AwardKind kind) => switch (kind) {
  AwardKind.gladiator => _swords(),
  AwardKind.wolf => _wolf(),
  AwardKind.sniper => _target(),
  AwardKind.strategist => _knight(),
  AwardKind.mathematician => _pi(),
  AwardKind.record => _summit(),
  AwardKind.treasurer => _chest(),
  AwardKind.marathon => _shoe(),
};

Path _polygon(List<(double, double)> points) =>
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

Path _cut(Path from, Path hole) =>
    Path.combine(PathOperation.difference, from, hole);

Path _join(Path a, Path b) => Path.combine(PathOperation.union, a, b);

Path _swords() {
  final sword = _join(
    _polygon([(-3.4, -24), (0, -31), (3.4, -24), (3.4, 10), (-3.4, 10)]),
    Path()
      ..addRRect(RRect.fromLTRBR(-10, 9, 10, 13.5, const Radius.circular(2)))
      ..addRect(const Rect.fromLTRB(-2.3, 13, 2.3, 23))
      ..addOval(Rect.fromCircle(center: const Offset(0, 25), radius: 3.8)),
  );
  Path turned(double angle) =>
      sword.transform(Matrix4.rotationZ(angle).storage);
  final front = turned(-math.pi / 4);
  // A gap where the front blade crosses the back one.
  final gap = _polygon([(-5.4, -40), (5.4, -40), (5.4, 9), (-5.4, 9)])
      .transform(Matrix4.rotationZ(-math.pi / 4).storage);
  return _join(_cut(turned(math.pi / 4), gap), front);
}

Path _wolf() {
  const right = [
    (0.0, -9.0),
    (6.0, -12.0),
    (15.0, -27.0),
    (20.0, -7.0),
    (25.0, 5.0),
    (17.0, 8.0),
    (16.0, 14.0),
    (9.0, 15.0),
    (5.0, 25.0),
    (0.0, 27.0),
  ];
  var head = _polygon([...right, for (final (x, y) in right.reversed) (-x, y)]);
  for (final s in const [-1.0, 1.0]) {
    head = _cut(head, _polygon([(s * 4, 2), (s * 13, -4), (s * 11, 3.5)]));
    head = _cut(head, _polygon([(s * 11, -12), (s * 14.5, -19), (s * 16, -9)]));
  }
  return _cut(head, _polygon([(-3.6, 17), (3.6, 17), (0, 22)]));
}

Path _target() {
  Path ring(double outer, double inner) => _cut(
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: outer)),
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: inner)),
  );
  var path = _join(ring(21, 16.5), ring(9, 0));
  for (var i = 0; i < 4; i++) {
    final hair = (Path()..addRect(const Rect.fromLTRB(-2, -28, 2, -12)))
        .transform(Matrix4.rotationZ(i * math.pi / 2).storage);
    path = _join(path, hair);
  }
  return _cut(
    path,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 3.4)),
  );
}

Path _knight() {
  final horse = Path()
    ..moveTo(-11, 16)
    ..cubicTo(-11, 6, 1, 4, 0, -5)
    ..cubicTo(-4, -1, -9, -1, -12, 3)
    ..lineTo(-18, 0)
    ..cubicTo(-18, -7, -11, -12, -9, -18)
    ..lineTo(-8, -27)
    ..lineTo(-1, -21)
    ..cubicTo(14, -19, 18, -2, 13, 16)
    ..close();
  final eye = Path()
    ..addOval(Rect.fromCircle(center: const Offset(-4, -13), radius: 2.1));
  return _join(
    _cut(horse, eye),
    Path()..addRRect(
      RRect.fromLTRBR(-17, 18.5, 18, 26, const Radius.circular(2.5)),
    ),
  );
}

Path _pi() {
  final legs = _join(
    _polygon([(-10, -14), (-3.5, -14), (-6, 21), (-13.5, 21)]),
    Path()
      ..moveTo(4, -14)
      ..lineTo(10.5, -14)
      ..lineTo(10.5, 11)
      ..cubicTo(10.5, 16, 15, 16, 18, 13)
      ..lineTo(19, 18)
      ..cubicTo(13, 24, 4, 22, 4, 12)
      ..close(),
  );
  final bar = Path()
    ..moveTo(-22, -8)
    ..cubicTo(-19, -18, -14, -20, -8, -20)
    ..lineTo(21, -20)
    ..lineTo(21, -13)
    ..lineTo(-9, -13)
    ..cubicTo(-14, -13, -16, -12, -18, -6)
    ..close();
  return _join(legs, bar);
}

Path _summit() {
  final mountains = _cut(
    _polygon([(-26, 21), (-5, -11), (4, 3), (9, -4), (26, 21)]),
    // The snow line.
    _polygon([
      (-12.5, 2.5),
      (-9, 5.5),
      (-5.5, 1.5),
      (-2, 5.5),
      (2.5, 2.5),
      (5, 6),
      (-2, 9.5),
      (-5.5, 5.5),
      (-9, 9.5),
      (-15, 6),
    ]),
  );
  return _join(
    mountains,
    _join(
      Path()..addRect(const Rect.fromLTRB(-6.4, -28, -3.6, -9)),
      _polygon([(-4, -28), (13, -22.5), (-4, -17)]),
    ),
  );
}

Path _chest() {
  final lid = Path()
    ..moveTo(-23, -3)
    ..lineTo(-23, -8)
    ..cubicTo(-23, -18, -17, -21, -11, -21)
    ..lineTo(11, -21)
    ..cubicTo(17, -21, 23, -18, 23, -8)
    ..lineTo(23, -3)
    ..close();
  final body = Path()
    ..addRRect(
      RRect.fromLTRBAndCorners(
        -23,
        0,
        23,
        20,
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
    );
  var chest = _join(lid, body);
  for (final x in const [-14.0, 14.0]) {
    chest = _cut(
      chest,
      Path()..addRect(Rect.fromLTRB(x - 1.3, -22, x + 1.3, 21)),
    );
  }
  chest = _cut(
    chest,
    Path()
      ..addRRect(RRect.fromLTRBR(-7.5, -7, 7.5, 10, const Radius.circular(3))),
  );
  final lock = _cut(
    Path()
      ..addRRect(RRect.fromLTRBR(-5, -4.5, 5, 7.5, const Radius.circular(2))),
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, 0), radius: 1.9))
      ..addRect(const Rect.fromLTRB(-.9, 0, .9, 4.5)),
  );
  return _join(chest, lock);
}

Path _shoe() {
  final upper = Path()
    ..moveTo(-15, 9)
    ..lineTo(-15, -15)
    ..cubicTo(-11, -11, -6, -11, -2, -17)
    ..cubicTo(3, -6, 10, -3, 18, -1)
    ..cubicTo(25, 1, 27, 5, 26, 9)
    ..close();
  var shoe = upper;
  for (final x in const [1.0, 6.5]) {
    shoe = _cut(
      shoe,
      (Path()..addRRect(
            RRect.fromLTRBR(-1.2, -7, 1.2, 4, const Radius.circular(1.2)),
          ))
          .transform(
            (Matrix4.translationValues(x, -6, 0)..rotateZ(.75)).storage,
          ),
    );
  }
  final sole = Path()
    ..addRRect(
      RRect.fromLTRBR(-16, 11.5, 26.5, 17, const Radius.circular(2.7)),
    );
  final speed = Path();
  for (final (y, from) in const [(-10.0, -25.0), (-2.0, -28.0), (6.0, -25.0)]) {
    speed.addRRect(
      RRect.fromLTRBR(from, y, -18, y + 3, const Radius.circular(1.5)),
    );
  }
  return _join(_join(shoe, sole), speed);
}
