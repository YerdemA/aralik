part of 'philosopher.dart';

/// The parts of the seasons: Ramazan's are earned with its daily sets,
/// bayram's come to whoever opens the app in those three days.
extension _SeasonParts on Philosopher {
  static const _ink = Philosopher.ink;
  static const _white = Philosopher.white;
  static const _gold = Philosopher.gold;
  static const _goldShade = Color(0xFFB07E12);
  static const _lamp = Color(0xFFFFE08A);
  static const _night = Color(0xFF17356B);
  static const _nightShade = Color(0xFF0C1E45);
  static const _candy = [
    Color(0xFFFFD24A),
    Color(0xFF3CCFBE),
    Color(0xFFFF7FAE),
    Color(0xFF5FA8FF),
    Color(0xFFFF9A4D),
  ];

  /// A crescent of radius [r], open to the right; [tilt] turns it.
  Path _crescent(_Pen g, double x, double y, double r, {double tilt = -0.35}) {
    final at = g.p(x, y);
    final bite = at + Offset(math.cos(tilt), math.sin(tilt)) * g.s(r * 0.42);
    return Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: at, radius: g.s(r))),
      Path()..addOval(Rect.fromCircle(center: bite, radius: g.s(r * 0.8))),
    );
  }

  void _seasonHat(Canvas c, _Pen g) {
    switch (look.hat) {
      case MascotHat.takke:
        final cap = g.curve(const [
          (-0.15, -0.085),
          (-0.165, -0.265),
          (0, -0.27),
          (0.165, -0.265),
          (0.15, -0.085),
          (0, -0.15),
          (-0.15, -0.085),
        ], close: true);
        _outlined(c, cap, const Color(0xFFFBF7EC));
        c
          ..save()
          ..clipPath(cap);
        // Needlework: a lattice, then a band with gold diamonds.
        final thread = _line(const Color(0xFFD5CBB2), g.s(0.007));
        for (var x = -0.3; x <= 0.3; x += 0.045) {
          c
            ..drawLine(g.p(x, -0.28), g.p(x + 0.12, -0.08), thread)
            ..drawLine(g.p(x, -0.28), g.p(x - 0.12, -0.08), thread);
        }
        final band = g.curve(const [
          (-0.16, -0.112),
          (0, -0.178),
          (0.16, -0.112),
        ]);
        c.drawPath(band, _line(const Color(0xFF14706C), g.s(0.046)));
        for (final metric in band.computeMetrics()) {
          for (var d = g.s(0.02); d < metric.length; d += g.s(0.042)) {
            final at = metric.getTangentForOffset(d)!.position;
            final r = g.s(0.014);
            c.drawPath(
              Path()..addPolygon([
                at.translate(0, -r),
                at.translate(r * 0.85, 0),
                at.translate(0, r),
                at.translate(-r * 0.85, 0),
              ], true),
              _fill(_gold),
            );
          }
        }
        c.restore();
      case MascotHat.crescentCrown:
        // The crescent stands on the band, a star in its arms.
        _outlined(c, _crescent(g, 0, -0.225, 0.075, tilt: -math.pi / 2), _gold);
        _outlined(c, g.star(0, -0.245, 0.034), _lamp);
        _outlined(
          c,
          g.curve(const [
            (-0.15, -0.12),
            (0, -0.185),
            (0.15, -0.12),
            (0.158, -0.1),
            (0.15, -0.078),
            (0, -0.138),
            (-0.15, -0.078),
            (-0.158, -0.1),
            (-0.15, -0.12),
          ], close: true),
          _gold,
        );
        for (final (x, y, color) in const [
          (-0.105, -0.117, Color(0xFF14706C)),
          (-0.055, -0.137, Color(0xFFD0213F)),
          (0.0, -0.146, Color(0xFF2F7FD8)),
          (0.055, -0.137, Color(0xFFD0213F)),
          (0.105, -0.117, Color(0xFF14706C)),
        ]) {
          _spot(c, g, x, y, 0.0135, color);
        }
      default:
        break;
    }
  }

  void _spot(Canvas c, _Pen g, double x, double y, double r, Color color) => c
    ..drawCircle(g.p(x, y), g.s(r + 0.005), _fill(_ink))
    ..drawCircle(g.p(x, y), g.s(r), _fill(color));

  void _seasonGlasses(Canvas c, _Pen g) {
    final frame = _line(_ink, g.s(0.014));
    c.drawLine(g.p(-0.02, -0.014), g.p(0.02, -0.014), frame);
    for (final d in [-1.0, 1.0]) {
      c.drawLine(g.p(d * 0.11, -0.016), g.p(d * 0.147, -0.03), frame);
    }
    switch (look.glasses) {
      case MascotGlasses.crescent:
        for (final d in [-1.0, 1.0]) {
          final x = d * 0.069;
          _outlined(c, g.circle(x, 0, 0.056), _night);
          final moon = _crescent(g, x, 0, 0.05, tilt: d < 0 ? 0 : math.pi);
          c.drawPath(moon, _fill(const Color(0xFFFFCF4D)));
          c.drawPath(g.star(x - d * 0.016, 0.002, 0.016), _fill(_white));
        }
      case MascotGlasses.candy:
        for (final d in [-1.0, 1.0]) {
          final x = d * 0.069;
          final color = d < 0 ? _candy[2] : _candy[1];
          final lens = g.circle(x, 0, 0.056);
          _outlined(c, lens, color);
          // A lollipop's swirl.
          final at = g.p(x, 0);
          final swirl = Path()..moveTo(at.dx, at.dy);
          for (var i = 1; i <= 60; i++) {
            final a = i / 60 * math.pi * 5;
            final r = g.s(0.05) * i / 60;
            swirl.lineTo(
              at.dx + math.cos(a * d) * r,
              at.dy + math.sin(a * d) * r,
            );
          }
          c.drawPath(swirl, _line(_white, g.s(0.0105)));
        }
      default:
        break;
    }
  }

  /// On the cloth; the canvas is clipped to it.
  void _seasonOutfit(Canvas c, _Pen g) {
    switch (look.outfit) {
      case MascotOutfit.mahya:
        for (final (x, y) in const [
          (-0.2, 0.36),
          (-0.06, 0.33),
          (0.19, 0.34),
          (0.09, 0.36),
          (-0.25, 0.47),
          (0.27, 0.46),
          (-0.03, 0.455),
          (0.06, 0.5),
        ]) {
          c.drawCircle(g.p(x, y), g.s(0.006), _fill(_white));
        }
        // Lamps on ropes between two minarets, the domes below.
        final town = Path()..addPath(g.box(-0.6, 0.6, 0.6, 1.4), Offset.zero);
        for (final (x, y, r) in const [
          (0.0, 0.61, 0.1),
          (-0.13, 0.61, 0.055),
          (0.13, 0.61, 0.055),
        ]) {
          town.addPath(
            g.curve([
              (x - r, y),
              (x - r * 0.95, y - r * 0.85),
              (x, y - r * 1.15),
              (x + r * 0.95, y - r * 0.85),
              (x + r, y),
            ], close: true),
            Offset.zero,
          );
        }
        for (final d in [-1.0, 1.0]) {
          final x = d * 0.205;
          town
            ..addPath(g.box(x - 0.012, 0.42, x + 0.012, 0.7), Offset.zero)
            ..addPath(g.box(x - 0.021, 0.45, x + 0.021, 0.464), Offset.zero)
            ..addPath(
              g.poly([(x - 0.015, 0.425), (x, 0.365), (x + 0.015, 0.425)]),
              Offset.zero,
            );
        }
        _paintFlat(c, town, _nightShade);
        for (final (y, sag) in const [(0.385, 0.05), (0.435, 0.05)]) {
          final rope = g.curve([(-0.2, y), (0, y + sag * 2), (0.2, y)]);
          c.drawPath(rope, _line(_lamp.withValues(alpha: 0.5), g.s(0.005)));
          for (final metric in rope.computeMetrics()) {
            for (var d = g.s(0.02); d < metric.length; d += g.s(0.036)) {
              final at = metric.getTangentForOffset(d)!.position;
              c
                ..drawCircle(
                  at,
                  g.s(0.018),
                  _fill(_lamp.withValues(alpha: 0.25)),
                )
                ..drawCircle(at, g.s(0.0095), _fill(_lamp));
            }
          }
        }
        c.drawPath(
          g.curve(const [(-0.14, 0.265), (0, 0.35), (0.14, 0.265)]),
          _line(_gold, g.s(0.03)),
        );
      case MascotOutfit.festive:
        // A white shirt under a waistcoat, little flags across the chest.
        c.drawPath(
          g.poly(const [(-0.1, 0.24), (0.1, 0.24), (0, 0.44)]),
          _fill(_white),
        );
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            g.poly([
              (d * 0.07, 0.26),
              (d * 0.155, 0.262),
              (d * 0.11, 0.39),
              (0, 0.445),
            ]),
            _fill(const Color(0xFF8E1F72)),
          );
        }
        c.drawLine(
          g.p(0, 0.44),
          g.p(0, 1.3),
          _line(const Color(0xFF8E1F72), g.s(0.012)),
        );
        final rope = g.curve(const [(-0.34, 0.45), (0, 0.6), (0.34, 0.45)]);
        for (final metric in rope.computeMetrics()) {
          final step = metric.length / 9;
          for (var i = 0; i < 9; i++) {
            final a = metric.getTangentForOffset(step * (i + 0.1))!.position;
            final b = metric.getTangentForOffset(step * (i + 0.9))!.position;
            final flag = Path()
              ..addPolygon([
                a,
                b,
                Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 + g.s(0.068)),
              ], true);
            c
              ..drawPath(flag, _line(_ink, g.s(0.012)))
              ..drawPath(flag, _fill(_candy[i % _candy.length]));
          }
        }
        c.drawPath(rope, _line(_white, g.s(0.012)));
      default:
        break;
    }
  }

  void _paintFlat(Canvas c, Path path, Color color) =>
      c.drawPath(path, _fill(color));

  /// The drummer who wakes the street for sahur: a davul on its strap.
  void _drum(Canvas c, _Pen chest) {
    final g = _Pen(chest.p(0, -0.04), chest.k);
    for (final d in [-1.0, 1.0]) {
      final strap = g.curve([
        (d * 0.15, 0.27),
        (d * 0.15, 0.4),
        (d * 0.1, 0.5),
      ]);
      c
        ..drawPath(strap, _line(_ink, g.s(0.03) + Philosopher.outline))
        ..drawPath(strap, _line(const Color(0xFF8A5A2B), g.s(0.03)));
    }
    _outlined(c, g.circle(0, 0.5, 0.118), const Color(0xFFC8302E));
    for (var i = 0; i < 14; i++) {
      final a = math.pi * 2 * i / 14;
      c.drawCircle(
        g.p(math.cos(a) * 0.106, 0.5 + math.sin(a) * 0.106),
        g.s(0.008),
        _fill(_lamp),
      );
    }
    final skin = g.circle(0, 0.5, 0.09);
    c
      ..drawPath(skin, _line(_ink, g.s(0.012)))
      ..drawPath(skin, _fill(const Color(0xFFFFF3DA)))
      ..drawPath(
        _crescent(g, -0.006, 0.5, 0.045),
        _fill(const Color(0xFF14706C)),
      )
      ..drawPath(g.star(0.028, 0.49, 0.017), _fill(const Color(0xFF14706C)));
    // The mallet, across the rim.
    c
      ..drawLine(
        g.p(0.17, 0.37),
        g.p(0.085, 0.475),
        _line(_ink, g.s(0.022) + Philosopher.outline),
      )
      ..drawLine(
        g.p(0.17, 0.37),
        g.p(0.085, 0.475),
        _line(const Color(0xFFD9A15B), g.s(0.022)),
      );
    _outlined(c, g.circle(0.082, 0.478, 0.026), const Color(0xFFE9C48C));
  }

  /// A brass lantern, its foot at the origin.
  void _lantern(Canvas c, _Pen feet) {
    final g = _Pen(feet.p(0, -0.335), feet.k);
    c.drawCircle(
      g.p(0, 0.2),
      g.s(0.17),
      Paint()
        ..shader = Gradient.radial(g.p(0, 0.2), g.s(0.17), [
          _lamp.withValues(alpha: 0.75),
          _lamp.withValues(alpha: 0),
        ]),
    );
    c.drawPath(
      g.circle(0, 0.045, 0.026),
      _line(_ink, g.s(0.012) + Philosopher.outline),
    );
    c.drawPath(g.circle(0, 0.045, 0.026), _line(_gold, g.s(0.012)));
    _outlined(
      c,
      g.curve(const [
        (-0.07, 0.13),
        (-0.055, 0.085),
        (0, 0.065),
        (0.055, 0.085),
        (0.07, 0.13),
      ], close: true),
      _gold,
    );
    final glass = g.poly(const [
      (-0.062, 0.13),
      (0.062, 0.13),
      (0.085, 0.2),
      (0.055, 0.295),
      (-0.055, 0.295),
      (-0.085, 0.2),
    ]);
    _outlined(c, glass, const Color(0xFFFFB84A));
    _paintFlat(c, g.oval(0, 0.215, 0.07, 0.115), const Color(0xFFFFF0B8));
    final bar = _line(_goldShade, g.s(0.011));
    for (final d in [-1.0, 1.0]) {
      c
        ..drawLine(g.p(d * 0.024, 0.135), g.p(d * 0.036, 0.2), bar)
        ..drawLine(g.p(d * 0.036, 0.2), g.p(d * 0.022, 0.29), bar);
    }
    _outlined(c, g.box(-0.075, 0.115, 0.075, 0.138, 0.008), _gold);
    _outlined(c, g.box(-0.07, 0.293, 0.07, 0.335, 0.01), _gold);
  }

  /// The red rooster on a stick of the old bayram fairs.
  void _rooster(Canvas c, _Pen feet) {
    final g = _Pen(feet.p(-0.02, -0.29), feet.k * 0.87);
    const red = Color(0xFFE8283C);
    c
      ..drawLine(
        g.p(0, 0.17),
        g.p(0, 0.36),
        _line(_ink, g.s(0.018) + Philosopher.outline),
      )
      ..drawLine(
        g.p(0, 0.17),
        g.p(0, 0.36),
        _line(const Color(0xFFF3DDB3), g.s(0.018)),
      );
    // Tail, back, neck with its comb, beak, breast: looking at the player's
    // face.
    _outlined(
      c,
      g.curve(const [
        (-0.045, 0.19),
        (-0.13, 0.17),
        (-0.135, 0.06),
        (-0.11, 0.08),
        (-0.1, 0.03),
        (-0.07, 0.05),
        (-0.06, 0.095),
        (-0.03, 0.125),
        (0.0, 0.1),
        (0.015, 0.07),
        (0.015, 0.03),
        (0.005, 0.005),
        (0.025, -0.01),
        (0.035, 0.0),
        (0.045, -0.02),
        (0.055, -0.005),
        (0.07, -0.02),
        (0.08, 0.005),
        (0.082, 0.025),
        (0.1, 0.035),
        (0.118, 0.05),
        (0.1, 0.055),
        (0.085, 0.06),
        (0.095, 0.08),
        (0.082, 0.085),
        (0.1, 0.16),
        (0.045, 0.19),
        (0.0, 0.205),
        (-0.045, 0.19),
      ], close: true),
      red,
    );
    c
      ..drawPath(
        g.curve(const [(-0.035, 0.155), (0.02, 0.175), (0.045, 0.125)]),
        _line(const Color(0xFFA60F28), g.s(0.011)),
      )
      ..drawPath(
        g.curve(const [(-0.105, 0.1), (-0.1, 0.14), (-0.07, 0.155)]),
        _line(const Color(0xFFFF9AA2), g.s(0.011)),
      )
      ..drawCircle(g.p(0.055, 0.035), g.s(0.009), _fill(_ink));
  }

  /// Three balloons by the head, their strings held at the shoulder.
  void _balloons(Canvas c, _Pen g) {
    final hand = g.p(look.isWoman ? 0.2 : 0.235, 0.36);
    for (final (x, y, i) in const [
      (0.325, -0.06, 1),
      (0.235, -0.1, 2),
      (0.295, -0.2, 0),
    ]) {
      final foot = g.p(x, y + 0.07);
      c.drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy)
          ..quadraticBezierTo(foot.dx, g.p(0, 0.2).dy, hand.dx, hand.dy),
        _line(_ink, g.s(0.008)),
      );
      _outlined(
        c,
        g.poly([(x, y + 0.055), (x + 0.014, y + 0.08), (x - 0.014, y + 0.08)]),
        _candy[i],
      );
      _outlined(c, g.oval(x, y, 0.108, 0.13), _candy[i]);
      _paintFlat(
        c,
        g.oval(x - 0.022, y - 0.028, 0.02, 0.034),
        _white.withValues(alpha: 0.75),
      );
    }
  }
}
