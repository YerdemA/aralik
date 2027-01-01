part of 'philosopher.dart';

/// Points in units of the philosopher's scale around a centre: the head's,
/// or for clothes the same place over an upright body.
class _Pen {
  const _Pen(this.o, this.k);

  final Offset o;
  final double k;

  double s(double v) => v * k;

  Offset p(double x, double y) => o + Offset(x * k, y * k);

  /// Straight lines through [pts], closed.
  Path poly(List<(double, double)> pts) =>
      Path()..addPolygon([for (final (x, y) in pts) p(x, y)], true);

  /// From the first point, a quadratic curve for every two after it
  /// (control, end).
  Path curve(List<(double, double)> pts, {bool close = false}) {
    final from = p(pts[0].$1, pts[0].$2);
    final path = Path()..moveTo(from.dx, from.dy);
    for (var i = 1; i + 1 < pts.length; i += 2) {
      final ctrl = p(pts[i].$1, pts[i].$2);
      final end = p(pts[i + 1].$1, pts[i + 1].$2);
      path.quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
    }
    if (close) path.close();
    return path;
  }

  Path circle(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: p(x, y), radius: s(r)));

  Path oval(double x, double y, double w, double h) =>
      Path()
        ..addOval(Rect.fromCenter(center: p(x, y), width: s(w), height: s(h)));

  Path box(double l, double t, double r, double b, [double radius = 0]) =>
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(p(l, t), p(r, b)),
          Radius.circular(s(radius)),
        ),
      );

  Path star(double x, double y, double r, {double inner = 0.48}) => poly([
    for (var i = 0; i < 10; i++)
      (
        x + math.sin(i * math.pi / 5) * (i.isEven ? r : r * inner),
        y - math.cos(i * math.pi / 5) * (i.isEven ? r : r * inner),
      ),
  ]);

  Path heart(double x, double y, double r) => Path()
    ..moveTo(p(x, y + r).dx, p(x, y + r).dy)
    ..cubicTo(
      p(x - r * 1.9, y - r * 0.1).dx,
      p(x, y - r * 0.1).dy,
      p(x - r * 0.9, y).dx,
      p(x, y - r * 1.4).dy,
      p(x, y).dx,
      p(x, y - r * 0.45).dy,
    )
    ..cubicTo(
      p(x + r * 0.9, y).dx,
      p(x, y - r * 1.4).dy,
      p(x + r * 1.9, y).dx,
      p(x, y - r * 0.1).dy,
      p(x, y + r).dx,
      p(x, y + r).dy,
    )
    ..close();
}

/// The parts added after 1.2.0: mostly those to be earned
/// (core/mascot_parts.dart). Only the player's mascot wears them, never the
/// monochrome icon.
extension _EarnedParts on Philosopher {
  static const _ink = Philosopher.ink;
  static const _white = Philosopher.white;
  static const _gold = Philosopher.gold;
  static const _goldShade = Color(0xFFB07E12);

  void _fillPath(Canvas c, Path path, Color color) =>
      c.drawPath(path, _fill(color));

  // --- Hair ---

  /// Two plaits from behind the ears to the chest, tied with ribbons.
  void _braids(Canvas c, _Pen g) {
    for (final d in [-1.0, 1.0]) {
      for (final (i, y) in [0.06, 0.115, 0.17, 0.225, 0.275].indexed) {
        final x = d * (0.18 + i * 0.006);
        _outlined(c, g.oval(x, y, 0.09 - i * 0.006, 0.075), _hair);
        c.drawPath(
          g.curve([
            (x - 0.025, y - 0.012),
            (x, y + 0.018),
            (x + 0.025, y - 0.012),
          ]),
          _line(_hairShade, g.s(0.01)),
        );
      }
      final x = d * 0.206;
      _outlined(
        c,
        g.poly([(x - 0.028, 0.375), (x, 0.31), (x + 0.028, 0.375)]),
        _hair,
      );
      _outlined(
        c,
        g.box(x - 0.026, 0.303, x + 0.026, 0.325, 0.008),
        Philosopher.lips,
      );
    }
  }

  /// Spikes, a quiff and a mohawk; under a hat just what shows below it.
  void _tallHair(Canvas c, _Pen g) {
    if (look.hairCovered) {
      if (look.hair == MascotHair.mohawk) return;
      for (final d in [-1.0, 1.0]) {
        _outlined(
          c,
          g.curve([
            (d * 0.155, 0.0),
            (d * 0.19, -0.1),
            (d * 0.13, -0.16),
            (d * 0.1, -0.13),
            (d * 0.115, -0.1),
            (d * 0.14, -0.06),
            (d * 0.155, 0.0),
          ], close: true),
          _hair,
        );
      }
      return;
    }
    switch (look.hair) {
      case MascotHair.spiky:
        _outlined(
          c,
          g.poly(const [
            (-0.15, 0.005),
            (-0.205, -0.055),
            (-0.165, -0.075),
            (-0.215, -0.165),
            (-0.14, -0.155),
            (-0.135, -0.255),
            (-0.06, -0.205),
            (0.0, -0.3),
            (0.05, -0.205),
            (0.13, -0.26),
            (0.135, -0.16),
            (0.215, -0.17),
            (0.165, -0.08),
            (0.205, -0.055),
            (0.15, 0.005),
            (0.125, -0.07),
            (0.085, -0.115),
            (0.055, -0.1),
            (0.02, -0.13),
            (-0.02, -0.1),
            (-0.06, -0.125),
            (-0.125, -0.07),
          ]),
          _hair,
        );
        for (final (x, y) in const [
          (-0.09, -0.17),
          (0.0, -0.19),
          (0.09, -0.17),
        ]) {
          c.drawLine(
            g.p(x, y),
            g.p(x * 1.25, y - 0.045),
            _line(_hairShade, g.s(0.011)),
          );
        }
      case MascotHair.pompadour:
        // Short sides and a big roll swept up over the forehead.
        for (final d in [-1.0, 1.0]) {
          _outlined(
            c,
            g.curve([
              (d * 0.15, 0.015),
              (d * 0.185, -0.08),
              (d * 0.13, -0.17),
              (d * 0.09, -0.12),
              (d * 0.115, -0.1),
              (d * 0.135, -0.05),
              (d * 0.15, 0.015),
            ], close: true),
            _hair,
          );
        }
        _outlined(
          c,
          g.curve(const [
            (-0.14, -0.1),
            (-0.21, -0.2),
            (-0.11, -0.26),
            (0.0, -0.34),
            (0.12, -0.28),
            (0.23, -0.22),
            (0.15, -0.12),
            (0.1, -0.075),
            (0.02, -0.105),
            (-0.07, -0.135),
            (-0.14, -0.1),
          ], close: true),
          _hair,
        );
        for (final pts in const [
          [(-0.1, -0.14), (-0.06, -0.24), (0.07, -0.25)],
          [(-0.02, -0.135), (0.03, -0.2), (0.12, -0.21)],
        ]) {
          c.drawPath(g.curve(pts), _line(_hairShade, g.s(0.012)));
        }
      case MascotHair.mohawk:
        // Shaved sides, a crest standing up.
        for (final d in [-1.0, 1.0]) {
          for (final (x, y) in const [
            (0.1, -0.13),
            (0.12, -0.1),
            (0.085, -0.155),
            (0.128, -0.065),
          ]) {
            c.drawCircle(g.p(d * x, y), g.s(0.005), _fill(_hairShade));
          }
        }
        _outlined(
          c,
          g.poly(const [
            (-0.05, -0.12),
            (-0.075, -0.19),
            (-0.055, -0.2),
            (-0.095, -0.28),
            (-0.055, -0.27),
            (-0.06, -0.355),
            (-0.018, -0.31),
            (0.0, -0.39),
            (0.018, -0.31),
            (0.06, -0.355),
            (0.055, -0.27),
            (0.095, -0.28),
            (0.055, -0.2),
            (0.075, -0.19),
            (0.05, -0.12),
            (0.0, -0.095),
          ]),
          _hair,
        );
        for (final x in [-0.025, 0.0, 0.025]) {
          c.drawLine(
            g.p(x * 0.8, -0.14),
            g.p(x * 1.5, -0.26),
            _line(_hairShade, g.s(0.011)),
          );
        }
      default:
        break;
    }
  }

  // --- Face ---

  /// Below the full beard: a plait in gold rings, or rows of curls.
  void _dressedBeard(Canvas c, _Pen g) {
    if (look.shownBeard == MascotBeard.braided) {
      for (final (y, r) in const [
        (0.33, 0.052),
        (0.395, 0.046),
        (0.455, 0.04),
        (0.51, 0.033),
      ]) {
        _outlined(c, g.oval(0, y, r * 2, r * 1.7), _hair);
        c.drawPath(
          g.curve([(-r * 0.6, y - 0.01), (0, y + 0.02), (r * 0.6, y - 0.01)]),
          _line(_hairShade, g.s(0.011)),
        );
      }
      _outlined(c, g.poly(const [(-0.03, 0.6), (0, 0.53), (0.03, 0.6)]), _hair);
      for (final (y, w) in const [(0.297, 0.052), (0.54, 0.028)]) {
        _outlined(c, g.box(-w, y - 0.013, w, y + 0.013, 0.008), _gold);
      }
      for (final d in [-1.0, 1.0]) {
        c.drawPath(
          g.curve([(d * 0.09, 0.13), (d * 0.09, 0.2), (d * 0.04, 0.25)]),
          _line(_hairShade, g.s(0.012)),
        );
      }
      return;
    }
    // Rows of tight curls, cut square at the end.
    _outlined(c, g.box(-0.115, 0.17, 0.115, 0.39, 0.035), _hair);
    _fillPath(c, g.box(-0.1, 0.12, 0.1, 0.25), _hair);
    for (final (row, y) in const [0.17, 0.23, 0.29, 0.35].indexed) {
      for (final x
          in row.isEven
              ? const [-0.08, -0.027, 0.027, 0.08]
              : const [-0.053, 0.0, 0.053]) {
        c.drawArc(
          Rect.fromCircle(center: g.p(x, y), radius: g.s(0.017)),
          0.4,
          4.9,
          false,
          _line(_hairShade, g.s(0.011)),
        );
      }
    }
  }

  /// Amber, under a lid falling towards the nose.
  void _fierceEye(Canvas c, _Pen g, double rr, double side) {
    final r = rr / g.k * 1.75;
    final eye = g.circle(0, 0.004, r);
    c.drawPath(eye, _fill(_ink));
    c.save();
    c.clipPath(g.circle(0, 0.004, r - 0.006));
    c.drawPaint(_fill(_white));
    c.drawCircle(g.p(0, 0.004), rr * 0.95, _fill(const Color(0xFFE08A1E)));
    c.drawCircle(g.p(0, 0.004), rr * 0.5, _fill(_ink));
    _fillPath(
      c,
      g.poly([
        (side * 0.06, -0.06),
        (side * 0.05, -0.024),
        (-side * 0.05, 0.006),
        (-side * 0.06, -0.06),
      ]),
      _skinShade,
    );
    c.restore();
    c.drawLine(
      g.p(side * (r + 0.004), -0.021),
      g.p(-side * (r + 0.002), 0.005),
      _line(_ink, g.s(0.016)),
    );
  }

  void _starEye(Canvas c, Offset at, double rr) {
    final g = _Pen(at, rr);
    c.drawPath(g.star(0, 0, 1.75, inner: 0.55), _line(_ink, rr * 0.75));
    _fillPath(c, g.star(0, 0, 1.75, inner: 0.55), const Color(0xFFFFC928));
    c.drawCircle(at + Offset(-rr * 0.3, -rr * 0.45), rr * 0.25, _fill(_white));
  }

  // --- Glasses ---

  void _earnedGlasses(Canvas c, _Pen g) {
    void temples(double x, double y, Paint frame) {
      for (final d in [-1.0, 1.0]) {
        c.drawLine(g.p(d * x, y), g.p(d * 0.147, y - 0.01), frame);
      }
    }

    void shine(double x, double y) => c.drawLine(
      g.p(x - 0.014, y + 0.008),
      g.p(x + 0.004, y - 0.01),
      _line(_white.withValues(alpha: 0.75), g.s(0.01)),
    );

    switch (look.glasses) {
      case MascotGlasses.heart:
        const pink = Color(0xFFE8336D);
        final frame = _line(_ink, g.s(0.014));
        c.drawLine(g.p(-0.02, -0.02), g.p(0.02, -0.02), frame);
        temples(0.11, -0.02, frame);
        for (final d in [-1.0, 1.0]) {
          final heart = g.heart(d * 0.068, 0.0, 0.05);
          c.drawPath(heart, _line(_ink, g.s(0.022)));
          _fillPath(c, heart, pink);
          shine(d * 0.068 - 0.022, -0.018);
        }
      case MascotGlasses.star:
        final frame = _line(_ink, g.s(0.014));
        c.drawLine(g.p(-0.025, -0.012), g.p(0.025, -0.012), frame);
        temples(0.11, -0.018, frame);
        for (final d in [-1.0, 1.0]) {
          final star = g.star(d * 0.07, 0.0, 0.066, inner: 0.6);
          c.drawPath(star, _line(_ink, g.s(0.022)));
          _fillPath(c, star, const Color(0xFFFFC928));
          _fillPath(
            c,
            g.star(d * 0.07, 0.0, 0.044, inner: 0.62),
            const Color(0xFF51306E),
          );
          shine(d * 0.07 - 0.004, -0.008);
        }
      case MascotGlasses.threeD:
        // The cinema's cardboard pair.
        _outlined(c, g.box(-0.142, -0.052, 0.142, 0.04, 0.012), _white);
        _fillPath(
          c,
          g.poly(const [(-0.018, 0.06), (0, 0.022), (0.018, 0.06)]),
          _skin,
        );
        for (final (x, color) in const [
          (-0.068, Color(0xFFE63946)),
          (0.068, Color(0xFF22A7F0)),
        ]) {
          final lens = g.box(x - 0.048, -0.036, x + 0.048, 0.024, 0.008);
          _fillPath(c, lens, color);
          c.drawPath(lens, _line(_ink, g.s(0.007)));
          shine(x - 0.022, -0.014);
        }
      case MascotGlasses.pixel:
        // Drawn in squares, like an old game's.
        const u = 0.0185;
        Path row(double y, double from, double to) =>
            g.box(from * u, y * u, to * u, (y + 1.06) * u);
        for (final path in [
          row(-2, -8, 8),
          row(-1, -7, -1),
          row(-1, 1, 7),
          row(0, -6, -2),
          row(0, 2, 6),
          row(1, -5, -3),
          row(1, 3, 5),
        ]) {
          _fillPath(c, path, const Color(0xFF16181F));
        }
        for (final x in [-6.0, 2.0]) {
          for (final (dx, dy) in const [(0.0, -1.0), (1.0, 0.0), (2.0, -1.0)]) {
            _fillPath(
              c,
              g.box((x + dx) * u, dy * u, (x + dx + 1) * u, (dy + 1) * u),
              _white,
            );
          }
        }
      case MascotGlasses.eyepatch:
        final strap = _line(_ink, g.s(0.016));
        c.drawPath(
          g.curve(const [(-0.14, -0.06), (-0.03, -0.095), (0.05, -0.045)]),
          strap,
        );
        c.drawLine(g.p(0.09, -0.03), g.p(0.146, -0.045), strap);
        _outlined(
          c,
          g.curve(const [
            (0.012, -0.045),
            (0.065, -0.062),
            (0.118, -0.04),
            (0.118, 0.045),
            (0.065, 0.05),
            (0.012, 0.04),
            (0.012, -0.045),
          ], close: true),
          const Color(0xFF2B2B33),
        );
        c.drawPath(
          g.curve(const [(0.03, -0.03), (0.06, -0.042), (0.092, -0.03)]),
          _line(const Color(0xFF6A6A78), g.s(0.008)),
        );
      case MascotGlasses.gladiator:
        // An arena visor: red lenses in a gold frame, winged at the temples.
        for (final d in [-1.0, 1.0]) {
          for (final (dy, len) in const [(0.0, 0.075), (0.022, 0.055)]) {
            _outlined(
              c,
              g.curve([
                (d * 0.125, -0.03 + dy),
                (d * (0.16 + len * 0.4), -0.045 + dy),
                (d * (0.135 + len), -0.105 + dy * 2.2),
                (d * (0.16 + len * 0.7), -0.01 + dy),
                (d * 0.125, 0.012 + dy),
              ], close: true),
              _gold,
            );
          }
        }
        _outlined(
          c,
          g.poly(const [
            (-0.142, -0.05),
            (-0.05, -0.04),
            (0, -0.062),
            (0.05, -0.04),
            (0.142, -0.05),
            (0.128, 0.03),
            (0.05, 0.045),
            (0.012, 0.0),
            (0, 0.022),
            (-0.012, 0.0),
            (-0.05, 0.045),
            (-0.128, 0.03),
          ]),
          _gold,
        );
        for (final d in [-1.0, 1.0]) {
          final lens = g.poly([
            (d * 0.028, -0.026),
            (d * 0.12, -0.034),
            (d * 0.11, 0.018),
            (d * 0.055, 0.027),
          ]);
          _fillPath(c, lens, const Color(0xFFC1121F));
          c.drawPath(lens, _line(_ink, g.s(0.008)));
          shine(d * 0.075, -0.008);
        }
        c.drawCircle(g.p(0, -0.036), g.s(0.01), _fill(const Color(0xFFC1121F)));
      case MascotGlasses.scope:
        // A sight over one eye.
        final strap = _line(_ink, g.s(0.02));
        c.drawPath(
          g.curve(const [(-0.142, -0.04), (-0.05, -0.075), (0.02, -0.02)]),
          strap,
        );
        c.drawLine(g.p(0.1, -0.015), g.p(0.146, -0.03), strap);
        _outlined(c, g.circle(0.064, -0.005, 0.058), const Color(0xFF3A4150));
        _fillPath(c, g.circle(0.064, -0.005, 0.043), const Color(0xFF7CF29A));
        final cross = _line(const Color(0xFF0B5A2B), g.s(0.007));
        for (final (dx, dy) in const [(1.0, 0.0), (0.0, 1.0)]) {
          for (final d in [-1.0, 1.0]) {
            c.drawLine(
              g.p(0.064 + d * dx * 0.012, -0.005 + d * dy * 0.012),
              g.p(0.064 + d * dx * 0.038, -0.005 + d * dy * 0.038),
              cross,
            );
          }
        }
        c.drawCircle(
          g.p(0.064, -0.005),
          g.s(0.007),
          _fill(const Color(0xFFE53935)),
        );
      default:
        break;
    }
  }

  // --- Hats ---

  void _earnedHat(Canvas c, _Pen g) {
    switch (look.hat) {
      case MascotHat.cap:
        const blue = Color(0xFF2F7FD8);
        const blueShade = Color(0xFF1F5CA3);
        _outlined(
          c,
          g.curve(const [
            (-0.158, -0.09),
            (-0.18, -0.275),
            (0, -0.275),
            (0.18, -0.275),
            (0.158, -0.09),
            (0, -0.15),
            (-0.158, -0.09),
          ], close: true),
          blue,
        );
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            g.curve([
              (d * 0.015, -0.27),
              (d * 0.085, -0.22),
              (d * 0.09, -0.13),
            ]),
            _line(blueShade, g.s(0.01)),
          );
        }
        _outlined(c, g.circle(0, -0.275, 0.012), _white);
        _outlined(c, g.star(0, -0.195, 0.034), const Color(0xFFFFC928));
        // The peak, over the brow.
        _outlined(
          c,
          g.curve(const [
            (-0.15, -0.1),
            (0, -0.165),
            (0.15, -0.1),
            (0.19, -0.05),
            (0.13, -0.068),
            (0, -0.11),
            (-0.13, -0.068),
            (-0.19, -0.05),
            (-0.15, -0.1),
          ], close: true),
          blueShade,
        );
      case MascotHat.cowboy:
        const tan = Color(0xFFB9783F);
        const tanShade = Color(0xFF8A5327);
        _outlined(
          c,
          g.curve(const [
            (-0.13, -0.13),
            (-0.135, -0.32),
            (-0.065, -0.325),
            (0, -0.27),
            (0.065, -0.325),
            (0.135, -0.32),
            (0.13, -0.13),
          ], close: true),
          tan,
        );
        c.drawPath(
          g.curve(const [(-0.12, -0.175), (0, -0.145), (0.12, -0.175)]),
          _line(tanShade, g.s(0.03)),
        );
        _outlined(
          c,
          g.curve(const [
            (-0.29, -0.2),
            (-0.21, -0.07),
            (0, -0.085),
            (0.21, -0.07),
            (0.29, -0.2),
            (0.2, -0.13),
            (0.1, -0.145),
            (0, -0.125),
            (-0.1, -0.145),
            (-0.2, -0.13),
            (-0.29, -0.2),
          ], close: true),
          tan,
        );
        _outlined(c, g.star(0, -0.175, 0.026), _gold);
      case MascotHat.party:
        final cone = g.curve(const [
          (-0.1, -0.13),
          (-0.04, -0.27),
          (0, -0.38),
          (0.04, -0.27),
          (0.1, -0.13),
          (0, -0.1),
          (-0.1, -0.13),
        ], close: true);
        _outlined(c, cone, const Color(0xFF7C4DDB));
        c.save();
        c.clipPath(cone);
        for (final (y, color) in const [
          (-0.15, Color(0xFFFFC928)),
          (-0.215, Color(0xFFFF6B8B)),
          (-0.28, Color(0xFF3FD0C9)),
        ]) {
          c.drawPath(
            g.curve([(-0.12, y), (0, y + 0.03), (0.12, y - 0.02)]),
            _line(color, g.s(0.024)),
          );
        }
        c.restore();
        _outlined(
          c,
          Philosopher._blob([
            for (var i = 0; i < 6; i++)
              (
                g.p(math.cos(i * math.pi / 3) * 0.02, 0).dx,
                g.p(0, -0.385 + math.sin(i * math.pi / 3) * 0.02).dy,
                g.s(0.018),
              ),
          ]),
          const Color(0xFFFFC928),
        );
      case MascotHat.chef:
        const shade = Color(0xFFD5DBE6);
        _outlined(
          c,
          Philosopher._blob([
            for (final (x, y, r) in const [
              (-0.1, -0.27, 0.068),
              (0.1, -0.27, 0.068),
              (0.0, -0.31, 0.08),
              (0.0, -0.24, 0.09),
            ])
              (g.p(x, 0).dx, g.p(0, y).dy, g.s(r)),
          ]),
          _white,
        );
        _outlined(
          c,
          g.curve(const [
            (-0.118, -0.2),
            (0, -0.18),
            (0.118, -0.2),
            (0.122, -0.16),
            (0.122, -0.115),
            (0, -0.09),
            (-0.122, -0.115),
            (-0.122, -0.16),
            (-0.118, -0.2),
          ], close: true),
          _white,
        );
        for (final x in [-0.055, 0.0, 0.055]) {
          c.drawLine(
            g.p(x, -0.225),
            g.p(x * 1.35, -0.285),
            _line(shade, g.s(0.012)),
          );
        }
      case MascotHat.hardHat:
        const yellow = Color(0xFFFFC21A);
        const yellowShade = Color(0xFFD9960A);
        _outlined(
          c,
          g.curve(const [
            (-0.155, -0.11),
            (-0.165, -0.29),
            (0, -0.295),
            (0.165, -0.29),
            (0.155, -0.11),
          ], close: true),
          yellow,
        );
        _outlined(
          c,
          g.curve(const [
            (-0.03, -0.12),
            (-0.035, -0.31),
            (0, -0.31),
            (0.035, -0.31),
            (0.03, -0.12),
          ], close: true),
          yellow,
        );
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            g.curve([(d * 0.09, -0.13), (d * 0.1, -0.2), (d * 0.07, -0.245)]),
            _line(yellowShade, g.s(0.012)),
          );
        }
        _outlined(
          c,
          g.curve(const [
            (-0.2, -0.095),
            (0, -0.17),
            (0.2, -0.095),
            (0.2, -0.065),
            (0.17, -0.07),
            (0, -0.12),
            (-0.17, -0.07),
            (-0.2, -0.065),
            (-0.2, -0.095),
          ], close: true),
          yellow,
        );
      case MascotHat.pirate:
        const black = Color(0xFF2B2B33);
        final hat = g.curve(const [
          (-0.27, -0.09),
          (-0.22, -0.2),
          (-0.13, -0.23),
          (0, -0.42),
          (0.13, -0.23),
          (0.22, -0.2),
          (0.27, -0.09),
          (0, -0.16),
          (-0.27, -0.09),
        ], close: true);
        _outlined(c, hat, black);
        c.drawPath(
          g.curve(const [(-0.235, -0.115), (0, -0.17), (0.235, -0.115)]),
          _line(_gold, g.s(0.014)),
        );
        final bones = _line(_white, g.s(0.014));
        c.drawLine(g.p(-0.05, -0.245), g.p(0.05, -0.19), bones);
        c.drawLine(g.p(0.05, -0.245), g.p(-0.05, -0.19), bones);
        _fillPath(c, g.circle(0, -0.235, 0.033), _white);
        _fillPath(c, g.box(-0.017, -0.225, 0.017, -0.192, 0.006), _white);
        for (final d in [-1.0, 1.0]) {
          c.drawCircle(g.p(d * 0.013, -0.234), g.s(0.008), _fill(black));
        }
      case MascotHat.crown:
        _outlined(
          c,
          g.poly(const [
            (-0.125, -0.115),
            (-0.165, -0.27),
            (-0.075, -0.205),
            (0, -0.315),
            (0.075, -0.205),
            (0.165, -0.27),
            (0.125, -0.115),
            (0.06, -0.1),
            (-0.06, -0.1),
          ]),
          _gold,
        );
        c.drawPath(
          g.curve(const [(-0.118, -0.135), (0, -0.108), (0.118, -0.135)]),
          _line(_goldShade, g.s(0.012)),
        );
        for (final (x, y) in const [
          (-0.165, -0.275),
          (0.0, -0.32),
          (0.165, -0.275),
        ]) {
          _outlined(c, g.circle(x, y, 0.017), const Color(0xFFFFF2C4));
        }
        for (final (x, y, color) in const [
          (-0.07, -0.165, Color(0xFF2F7FD8)),
          (0.0, -0.175, Color(0xFFD0213F)),
          (0.07, -0.165, Color(0xFF2F7FD8)),
        ]) {
          final gem = g.oval(x, y, 0.034, 0.042);
          c.drawPath(gem, _line(_ink, g.s(0.01)));
          _fillPath(c, gem, color);
        }
      case MascotHat.headband:
        const red = Color(0xFFE23B3B);
        // The knot's ends fly out at the side.
        for (final end in const [
          [
            (0.14, -0.1),
            (0.21, -0.12),
            (0.25, -0.055),
            (0.2, -0.085),
            (0.14, -0.07),
          ],
          [
            (0.14, -0.1),
            (0.19, -0.07),
            (0.205, 0.01),
            (0.165, -0.04),
            (0.14, -0.07),
          ],
        ]) {
          _outlined(c, g.curve(end, close: true), red);
        }
        _outlined(
          c,
          g.curve(const [
            (-0.148, -0.115),
            (0, -0.165),
            (0.148, -0.115),
            (0.158, -0.09),
            (0.152, -0.065),
            (0, -0.12),
            (-0.152, -0.065),
            (-0.158, -0.09),
            (-0.148, -0.115),
          ], close: true),
          red,
        );
        c.drawPath(
          g.curve(const [(-0.146, -0.09), (0, -0.142), (0.146, -0.09)]),
          _line(_white, g.s(0.013)),
        );
        _outlined(c, g.circle(0, -0.118, 0.026), _gold);
        c.drawPath(
          g.curve(const [(-0.006, -0.124), (-0.002, -0.126), (0.003, -0.131)])
            ..lineTo(g.p(0.003, 0).dx, g.p(0, -0.105).dy),
          _line(_ink, g.s(0.008)),
        );
      case MascotHat.wolf:
        const fur = Color(0xFF78839A);
        const furShade = Color(0xFF525C72);
        const pale = Color(0xFFDDE3EC);
        for (final d in [-1.0, 1.0]) {
          // Ears, and the pelt falling past the player's own.
          _outlined(
            c,
            g.poly([(d * 0.07, -0.24), (d * 0.155, -0.37), (d * 0.18, -0.19)]),
            fur,
          );
          _fillPath(
            c,
            g.poly([
              (d * 0.1, -0.245),
              (d * 0.148, -0.325),
              (d * 0.158, -0.22),
            ]),
            const Color(0xFFE7A6A6),
          );
          _outlined(
            c,
            g.poly([
              (d * 0.13, -0.15),
              (d * 0.2, -0.14),
              (d * 0.225, -0.03),
              (d * 0.2, -0.03),
              (d * 0.222, 0.06),
              (d * 0.192, 0.055),
              (d * 0.19, 0.15),
              (d * 0.145, 0.07),
              (d * 0.15, -0.04),
            ]),
            fur,
          );
        }
        _outlined(
          c,
          g.curve(const [
            (-0.2, -0.13),
            (-0.21, -0.29),
            (0, -0.295),
            (0.21, -0.29),
            (0.2, -0.13),
            (0.14, -0.12),
            (0.085, -0.075),
            (0, -0.13),
            (-0.085, -0.075),
            (-0.14, -0.12),
            (-0.2, -0.13),
          ], close: true),
          fur,
        );
        // The muzzle on the forehead.
        _outlined(
          c,
          g.curve(const [
            (-0.035, -0.22),
            (-0.075, -0.13),
            (-0.05, -0.105),
            (0, -0.075),
            (0.05, -0.105),
            (0.075, -0.13),
            (0.035, -0.22),
            (0, -0.235),
            (-0.035, -0.22),
          ], close: true),
          pale,
        );
        _fillPath(c, g.oval(0, -0.118, 0.04, 0.028), _ink);
        for (final d in [-1.0, 1.0]) {
          final eye = g.poly([
            (d * 0.055, -0.185),
            (d * 0.12, -0.215),
            (d * 0.1, -0.175),
          ]);
          c.drawPath(eye, _line(_ink, g.s(0.012)));
          _fillPath(c, eye, const Color(0xFFFFC928));
          c.drawLine(
            g.p(d * 0.03, -0.265),
            g.p(d * 0.05, -0.235),
            _line(furShade, g.s(0.012)),
          );
        }
      default:
        break;
    }
  }

  // --- Clothes ---

  /// Whether the cloth hangs like a toga, with its fold.
  bool get _draped => switch (look.outfit) {
    MascotOutfit.jersey ||
    MascotOutfit.tuxedo ||
    MascotOutfit.kaftan ||
    MascotOutfit.armor ||
    MascotOutfit.mahya ||
    MascotOutfit.festive => false,
    _ => true,
  };

  /// What is on the cloth; the canvas is clipped to it.
  void _outfit(Canvas c, _Pen g) {
    switch (look.outfit) {
      case MascotOutfit.classic ||
          MascotOutfit.blue ||
          MascotOutfit.green ||
          MascotOutfit.black:
        return;
      case MascotOutfit.mahya || MascotOutfit.festive:
        _seasonOutfit(c, g);
      case MascotOutfit.striped:
        for (var x = -0.42; x < 0.45; x += 0.085) {
          c.drawPath(
            g.curve([(x * 0.55, 0.25), (x, 0.4), (x * 1.1, 1.2)]),
            _line(const Color(0xFF2F5FA8), g.s(0.022)),
          );
        }
      case MascotOutfit.starry:
        for (final (x, y, r) in const [
          (-0.2, 0.37, 0.022),
          (0.17, 0.35, 0.026),
          (0.26, 0.47, 0.018),
          (-0.09, 0.46, 0.028),
          (0.1, 0.53, 0.018),
          (-0.27, 0.54, 0.026),
          (0.0, 0.65, 0.024),
          (0.22, 0.65, 0.028),
          (-0.17, 0.72, 0.018),
        ]) {
          _fillPath(c, g.star(x, y, r), const Color(0xFFFFD95A));
        }
        for (final (x, y) in const [
          (-0.13, 0.34),
          (0.08, 0.41),
          (0.2, 0.42),
          (-0.2, 0.46),
          (0.02, 0.55),
          (-0.1, 0.61),
          (0.15, 0.6),
        ]) {
          c.drawCircle(g.p(x, y), g.s(0.006), _fill(_white));
        }
      case MascotOutfit.jersey:
        // White sleeves and collar, a ten on the chest.
        for (final d in [-1.0, 1.0]) {
          _fillPath(
            c,
            g.curve([
              (d * 0.16, 0.26),
              (d * 0.24, 0.5),
              (d * 0.23, 1.3),
              (d * 0.3, 1.3),
              (d * 0.6, 1.3),
              (d * 0.6, 0.4),
              (d * 0.16, 0.26),
            ], close: true),
            _white,
          );
        }
        c.drawPath(
          g.curve(const [(-0.095, 0.27), (0, 0.4), (0.095, 0.27)]),
          _line(_white, g.s(0.032)),
        );
        final ten = _line(_white, g.s(0.034));
        c.drawPath(
          Path()
            ..moveTo(g.p(-0.085, 0).dx, g.p(0, 0.445).dy)
            ..lineTo(g.p(-0.05, 0).dx, g.p(0, 0.42).dy)
            ..lineTo(g.p(-0.05, 0).dx, g.p(0, 0.57).dy),
          ten,
        );
        c.drawPath(g.oval(0.045, 0.495, 0.085, 0.15), ten);
      case MascotOutfit.tuxedo:
        _fillPath(
          c,
          g.poly(const [(-0.1, 0.25), (0.1, 0.25), (0.0, 0.62)]),
          _white,
        );
        for (final y in [0.44, 0.5]) {
          c.drawCircle(g.p(0, y), g.s(0.009), _fill(_ink));
        }
        for (final d in [-1.0, 1.0]) {
          final lapel = g.poly([
            (d * 0.085, 0.25),
            (d * 0.17, 0.33),
            (d * 0.135, 0.38),
            (d * 0.165, 0.41),
            (0, 0.66),
          ]);
          _fillPath(c, lapel, const Color(0xFF454859));
          c.drawPath(lapel, _line(_ink, g.s(0.01)));
        }
        c.drawLine(g.p(0, 0.66), g.p(0, 1.3), _line(_ink, g.s(0.01)));
        _fillPath(
          c,
          g.poly(const [(0.17, 0.45), (0.23, 0.44), (0.22, 0.49)]),
          const Color(0xFFD0213F),
        );
      case MascotOutfit.kaftan:
        // Tulips on both sides of a gold-edged front.
        c.drawLine(g.p(0, 0.27), g.p(0, 1.3), _line(_gold, g.s(0.05)));
        c.drawLine(g.p(0, 0.27), g.p(0, 1.3), _line(_togaShade, g.s(0.012)));
        c.drawPath(
          g.curve(const [(-0.13, 0.27), (0, 0.37), (0.13, 0.27)]),
          _line(_gold, g.s(0.034)),
        );
        for (final (x, y) in const [
          (-0.13, 0.42),
          (0.13, 0.42),
          (-0.25, 0.53),
          (0.25, 0.53),
          (-0.12, 0.62),
          (0.12, 0.62),
        ]) {
          _fillPath(
            c,
            g.curve([
              (x, y + 0.035),
              (x - 0.05, y + 0.02),
              (x - 0.03, y - 0.035),
              (x - 0.015, y - 0.01),
              (x, y - 0.045),
              (x + 0.015, y - 0.01),
              (x + 0.03, y - 0.035),
              (x + 0.05, y + 0.02),
              (x, y + 0.035),
            ], close: true),
            _gold,
          );
        }
      case MascotOutfit.armor:
        // A breastplate between round shoulder guards.
        final seam = _line(_togaShade, g.s(0.014));
        c.drawLine(g.p(0, 0.33), g.p(0, 0.7), seam);
        for (final y in [0.52, 0.6, 0.68]) {
          c.drawPath(
            g.curve([(-0.24, y - 0.03), (0, y + 0.03), (0.24, y - 0.03)]),
            seam,
          );
        }
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            g.curve([(d * 0.03, 0.44), (d * 0.12, 0.49), (d * 0.18, 0.41)]),
            seam,
          );
          final guard = g.oval(d * 0.235, 0.41, 0.17, 0.2);
          c.drawPath(guard, _line(_ink, g.s(0.03)));
          _fillPath(c, guard, const Color(0xFFCBD4E0));
          c.drawPath(
            g.curve([(d * 0.17, 0.4), (d * 0.22, 0.33), (d * 0.29, 0.37)]),
            _line(_white, g.s(0.012)),
          );
          c.drawCircle(g.p(d * 0.235, 0.43), g.s(0.014), _fill(_gold));
        }
        c.drawPath(
          g.curve(const [(-0.12, 0.28), (0, 0.38), (0.12, 0.28)]),
          _line(_gold, g.s(0.026)),
        );
      case MascotOutfit.formula:
        final chalk = _line(_white.withValues(alpha: 0.92), g.s(0.011));
        void line(List<(double, double)> pts) => c.drawPath(
          Philosopher._polyline([for (final (x, y) in pts) g.p(x, y)]),
          chalk,
        );
        // π
        line(const [(-0.22, 0.375), (-0.13, 0.365)]);
        line(const [(-0.195, 0.375), (-0.205, 0.435)]);
        line(const [(-0.155, 0.37), (-0.15, 0.43)]);
        // √x
        line(const [
          (0.1, 0.4),
          (0.115, 0.39),
          (0.135, 0.435),
          (0.155, 0.355),
          (0.225, 0.355),
        ]);
        line(const [(0.165, 0.38), (0.2, 0.425)]);
        line(const [(0.2, 0.38), (0.165, 0.425)]);
        // Σ
        line(const [
          (0.04, 0.47),
          (-0.03, 0.47),
          (0.01, 0.51),
          (-0.03, 0.55),
          (0.04, 0.55),
        ]);
        // +, =, ∞, △
        line(const [(-0.25, 0.51), (-0.19, 0.51)]);
        line(const [(-0.22, 0.48), (-0.22, 0.54)]);
        line(const [(0.19, 0.51), (0.25, 0.51)]);
        line(const [(0.19, 0.535), (0.25, 0.535)]);
        line(const [
          (-0.13, 0.66),
          (-0.09, 0.59),
          (-0.05, 0.66),
          (-0.13, 0.66),
        ]);
        c.drawPath(
          g.curve(const [
            (0.12, 0.62),
            (0.08, 0.57),
            (0.08, 0.62),
            (0.08, 0.67),
            (0.12, 0.62),
            (0.16, 0.57),
            (0.16, 0.62),
            (0.16, 0.67),
            (0.12, 0.62),
          ]),
          chalk,
        );
      case MascotOutfit.gold:
        // A second fold catching the light, and sparkles.
        c.drawPath(
          g.curve(const [(-0.2, 0.33), (0.0, 0.52), (0.3, 1.0)]),
          _line(const Color(0xFFFFE9A3), g.s(0.02)),
        );
        for (final (x, y, r) in const [
          (0.17, 0.38, 0.034),
          (-0.22, 0.48, 0.026),
          (-0.05, 0.6, 0.032),
          (0.25, 0.58, 0.022),
        ]) {
          _fillPath(
            c,
            g.curve([
              (x, y - r),
              (x, y),
              (x + r, y),
              (x, y),
              (x, y + r),
              (x, y),
              (x - r, y),
              (x, y),
              (x, y - r),
            ], close: true),
            _white,
          );
        }
    }
  }

  /// What hangs round the neck, over the clothes and under the beard.
  void _neckwear(Canvas c, _Pen g, Path cloth) {
    // A ribbon and a chain go over the shoulders, not past them.
    final hangs =
        look.extra == MascotExtra.medal ||
        look.extra == MascotExtra.chain ||
        look.extra == MascotExtra.drum;
    if (!hangs) return _hangNeckwear(c, g);
    c.save();
    c.clipPath(cloth);
    _hangNeckwear(c, g);
    c.restore();
  }

  void _hangNeckwear(Canvas c, _Pen g) {
    switch (look.extra) {
      case MascotExtra.drum:
        _drum(c, g);
      case MascotExtra.scarf:
        const red = Color(0xFFD8333F);
        const cream = Color(0xFFFFF3DC);
        // One end down the chest, then the loop.
        final end = g.poly(const [
          (0.08, 0.3),
          (0.17, 0.3),
          (0.2, 0.62),
          (0.1, 0.63),
        ]);
        for (final x in [0.115, 0.145, 0.175]) {
          c.drawLine(
            g.p(x, 0.62),
            g.p(x + 0.004, 0.665),
            _line(_ink, g.s(0.02)),
          );
          c.drawLine(g.p(x, 0.62), g.p(x + 0.004, 0.66), _line(red, g.s(0.01)));
        }
        _outlined(c, end, red);
        c.save();
        c.clipPath(end);
        for (final y in [0.42, 0.5, 0.58]) {
          c.drawLine(
            g.p(0.05, y),
            g.p(0.23, y - 0.01),
            _line(cream, g.s(0.03)),
          );
        }
        c.restore();
        final loop = g.curve(const [
          (-0.17, 0.25),
          (0, 0.31),
          (0.17, 0.25),
          (0.24, 0.3),
          (0.18, 0.345),
          (0, 0.42),
          (-0.18, 0.345),
          (-0.24, 0.3),
          (-0.17, 0.25),
        ], close: true);
        _outlined(c, loop, red);
        c.save();
        c.clipPath(loop);
        for (final x in [-0.17, -0.09, 0.0, 0.09, 0.17]) {
          c.drawLine(
            g.p(x * 0.9, 0.24),
            g.p(x * 1.1, 0.42),
            _line(cream, g.s(0.024)),
          );
        }
        c.restore();
      case MascotExtra.medal:
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            g.curve([(d * 0.13, 0.28), (d * 0.12, 0.4), (0, 0.5)]),
            _line(_ink, g.s(0.034) + Philosopher.outline),
          );
        }
        for (final (d, color) in const [
          (-1.0, Color(0xFFD8333F)),
          (1.0, Color(0xFF2F7FD8)),
        ]) {
          c.drawPath(
            g.curve([(d * 0.13, 0.28), (d * 0.12, 0.4), (0, 0.5)]),
            _line(color, g.s(0.034)),
          );
        }
        _outlined(c, g.circle(0, 0.535, 0.062), _gold);
        c.drawPath(g.circle(0, 0.535, 0.046), _line(_goldShade, g.s(0.009)));
        _fillPath(c, g.star(0, 0.537, 0.034), const Color(0xFFFFF2C4));
      case MascotExtra.chain:
        final path = g.curve(const [
          (-0.16, 0.27),
          (-0.13, 0.46),
          (0, 0.475),
          (0.13, 0.46),
          (0.16, 0.27),
        ]);
        for (final metric in path.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += g.s(0.038)) {
            final at = metric.getTangentForOffset(d)!.position;
            c.drawCircle(
              at,
              g.s(0.021) + Philosopher.outline * 0.8,
              _fill(_ink),
            );
          }
          for (var d = 0.0; d < metric.length; d += g.s(0.038)) {
            final at = metric.getTangentForOffset(d)!.position;
            c.drawCircle(at, g.s(0.021), _fill(_gold));
            c.drawCircle(at, g.s(0.008), _fill(_goldShade));
          }
        }
        // A coin with the philosopher's "?".
        _outlined(c, g.circle(0, 0.54, 0.068), _gold);
        c.drawPath(g.circle(0, 0.54, 0.053), _line(_goldShade, g.s(0.009)));
        _questionMark(c, g.p(0, 0.54), g.s(0.075));
      default:
        break;
    }
  }

  /// Whoever stands on the shoulder: [draw] with its feet on [cloth]'s
  /// edge at [x], a little in front of it, where the shoulder is still
  /// nearly level.
  void _onShoulder(
    Canvas c,
    _Pen g,
    Path cloth,
    double x,
    void Function(Canvas c, _Pen feet) draw,
  ) {
    var above = 0.2, below = 0.9;
    for (var i = 0; i < 16; i++) {
      final y = (above + below) / 2;
      cloth.contains(g.p(x, y)) ? below = y : above = y;
    }
    draw(c, _Pen(g.p(x, below + 0.022), g.k * 0.78));
  }

  /// What is drawn last: the bow under the beard's end, whoever stands on
  /// the shoulder, the comet by the head.
  void _companion(Canvas c, _Pen g, Path cloth, double wide) {
    // As near the neck as the head leaves room; further out on shoulders
    // [wide]r than usual (0.2).
    final x = (look.isWoman ? -0.185 : -0.21) - math.max(0, wide - 0.2) * 0.6;
    switch (look.extra) {
      case MascotExtra.none ||
          MascotExtra.scarf ||
          MascotExtra.medal ||
          MascotExtra.chain ||
          MascotExtra.drum:
        return;
      case MascotExtra.lantern:
        _onShoulder(c, g, cloth, x, _lantern);
      case MascotExtra.rooster:
        _onShoulder(c, g, cloth, x, _rooster);
      case MascotExtra.balloons:
        _balloons(c, g);
      case MascotExtra.bowTie:
        const red = Color(0xFFD0213F);
        final y = switch (look.shownBeard) {
          MascotBeard.none || MascotBeard.short => 0.3,
          MascotBeard.goatee => 0.345,
          _ => 0.37,
        };
        for (final d in [-1.0, 1.0]) {
          _outlined(
            c,
            g.curve([
              (0, y),
              (d * 0.05, y - 0.05),
              (d * 0.105, y - 0.05),
              (d * 0.125, y),
              (d * 0.105, y + 0.05),
              (d * 0.05, y + 0.05),
              (0, y),
            ], close: true),
            red,
          );
          c.drawLine(
            g.p(d * 0.035, y),
            g.p(d * 0.075, y),
            _line(const Color(0xFF8E0F2A), g.s(0.01)),
          );
        }
        _outlined(c, g.box(-0.022, y - 0.026, 0.022, y + 0.026, 0.012), red);
      case MascotExtra.parrot:
        _onShoulder(c, g, cloth, x, _parrot);
      case MascotExtra.owl:
        _onShoulder(c, g, cloth, x, _owl);
      case MascotExtra.knight:
        _onShoulder(c, g, cloth, x, _knight);
      case MascotExtra.comet:
        // Its tail curves away behind the head.
        for (final (pts, color) in const [
          (
            [
              (0.25, -0.2),
              (0.35, -0.12),
              (0.37, 0.06),
              (0.29, -0.06),
              (0.21, -0.14),
            ],
            Color(0xFFFF8A3D),
          ),
          (
            [
              (0.25, -0.2),
              (0.32, -0.13),
              (0.335, -0.01),
              (0.27, -0.09),
              (0.22, -0.15),
            ],
            Color(0xFFFFD95A),
          ),
        ]) {
          final tail = g.curve(pts, close: true);
          color == const Color(0xFFFF8A3D)
              ? _outlined(c, tail, color)
              : _fillPath(c, tail, color);
        }
        _outlined(
          c,
          g.star(0.235, -0.19, 0.075, inner: 0.55),
          const Color(0xFFFFC928),
        );
        c.drawCircle(g.p(0.22, -0.205), g.s(0.012), _fill(_white));
    }
  }

  /// A parrot looking at the player; its feet at the origin.
  void _parrot(Canvas c, _Pen feet) {
    final g = _Pen(feet.p(0, -0.335), feet.k);
    const green = Color(0xFF2FB457);
    _outlined(
      c,
      g.poly(const [
        (0.0 - 0.035, 0.27),
        (0.0 - 0.07, 0.46),
        (0.0 - 0.02, 0.44),
        (0.0 + 0.01, 0.3),
      ]),
      const Color(0xFF2F7FD8),
    );
    _outlined(c, g.oval(0.0, 0.23, 0.13, 0.2), green);
    _outlined(c, g.circle(0.0 + 0.012, 0.125, 0.062), const Color(0xFFE23B3B));
    _fillPath(c, g.oval(0.0 + 0.028, 0.125, 0.056, 0.062), _white);
    // A hooked beak, towards the player's face.
    _outlined(
      c,
      g.curve(const [
        (0.0 + 0.055, 0.095),
        (0.0 + 0.115, 0.1),
        (0.0 + 0.095, 0.165),
        (0.0 + 0.085, 0.14),
        (0.0 + 0.055, 0.145),
      ], close: true),
      const Color(0xFFFFC928),
    );
    c.drawCircle(g.p(0.0 + 0.024, 0.115), g.s(0.012), _fill(_ink));
    _outlined(
      c,
      g.curve(const [
        (0.0 - 0.045, 0.175),
        (0.0 + 0.05, 0.22),
        (0.0 - 0.02, 0.325),
        (0.0 - 0.08, 0.26),
        (0.0 - 0.045, 0.175),
      ], close: true),
      const Color(0xFF1F8A40),
    );
    _claws(c, g);
  }

  /// Athena's owl.
  void _owl(Canvas c, _Pen feet) {
    final g = _Pen(feet.p(0, -0.335), feet.k);
    const brown = Color(0xFF9A6B43);
    const pale = Color(0xFFF1DDBD);
    for (final d in [-1.0, 1.0]) {
      _outlined(
        c,
        g.poly([
          (0.0 + d * 0.025, 0.08),
          (0.0 + d * 0.078, 0.025),
          (0.0 + d * 0.082, 0.12),
        ]),
        brown,
      );
    }
    _outlined(c, g.oval(0.0, 0.2, 0.18, 0.27), brown);
    _fillPath(c, g.oval(0.0, 0.26, 0.105, 0.13), pale);
    for (final (dx, y) in const [
      (-0.022, 0.235),
      (0.022, 0.235),
      (0.0, 0.265),
      (-0.022, 0.295),
      (0.022, 0.295),
    ]) {
      c.drawPath(
        g.curve([
          (0.0 + dx - 0.012, y),
          (0.0 + dx, y + 0.014),
          (0.0 + dx + 0.012, y),
        ]),
        _line(brown, g.s(0.008)),
      );
    }
    for (final d in [-1.0, 1.0]) {
      _outlined(c, g.circle(0.0 + d * 0.037, 0.125, 0.033), pale);
      c.drawCircle(
        g.p(0.0 + d * 0.037, 0.125),
        g.s(0.021),
        _fill(const Color(0xFFFFB81C)),
      );
      c.drawCircle(g.p(0.0 + d * 0.037, 0.125), g.s(0.012), _fill(_ink));
      c.drawCircle(
        g.p(0.0 + d * 0.037 - 0.006, 0.119),
        g.s(0.0045),
        _fill(_white),
      );
    }
    _outlined(
      c,
      g.poly(const [(0.0 - 0.012, 0.143), (0.0 + 0.012, 0.143), (0.0, 0.175)]),
      const Color(0xFFFFB81C),
    );
    _claws(c, g);
  }

  /// A chess knight on a gold base.
  void _knight(Canvas c, _Pen feet) {
    final g = _Pen(feet.p(0, -0.335), feet.k);
    const ivory = Color(0xFFFFF1D6);
    const shade = Color(0xFFD9BE8E);
    _outlined(
      c,
      g.curve(const [
        (0.0 - 0.06, 0.29),
        (0.0 - 0.085, 0.16),
        (0.0 - 0.01, 0.06),
        (0.0 - 0.005, 0.045),
        (0.0 + 0.005, 0.03),
        (0.0 + 0.02, 0.05),
        (0.0 + 0.03, 0.065),
        (0.0 + 0.07, 0.09),
        (0.0 + 0.095, 0.15),
        (0.0 + 0.085, 0.185),
        (0.0 + 0.06, 0.17),
        (0.0 + 0.03, 0.16),
        (0.0 + 0.01, 0.17),
        (0.0 + 0.055, 0.22),
        (0.0 + 0.06, 0.29),
      ], close: true),
      ivory,
    );
    c.drawPath(
      g.curve(const [
        (0.0 - 0.035, 0.26),
        (0.0 - 0.055, 0.16),
        (0.0 - 0.005, 0.09),
      ]),
      _line(shade, g.s(0.016)),
    );
    c.drawCircle(g.p(0.0 + 0.028, 0.108), g.s(0.01), _fill(_ink));
    _outlined(c, g.box(0.0 - 0.075, 0.28, 0.0 + 0.075, 0.31, 0.01), ivory);
    _outlined(c, g.box(0.0 - 0.09, 0.31, 0.0 + 0.09, 0.345, 0.012), _gold);
  }

  void _claws(Canvas c, _Pen g) {
    for (final x in [-0.032, 0.026]) {
      _outlined(c, g.oval(x, 0.33, 0.038, 0.028), const Color(0xFFFFB81C));
    }
  }
}
