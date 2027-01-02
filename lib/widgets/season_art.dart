import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/season_look.dart';
import 'philosopher.dart';

// The season's drawings: on the mascot cards, on the other cards and
// behind every screen. All decorative, so screen readers skip them.

/// On a mascot card: fills the space between the card's text and its
/// button, and runs [bleed] past its sides, to the card's edges.
class SeasonScene extends StatelessWidget {
  const SeasonScene({
    super.key,
    required this.look,
    required this.mascotSize,
    required this.bleed,
    this.mahya = const [],
  });

  final SeasonLook look;
  final double mascotSize;
  final double bleed;

  /// The lines lit between the minarets; capitals of [_lamps] only.
  final List<String> mahya;

  @override
  Widget build(BuildContext context) =>
      _Decoration(painter: _ScenePainter(look, mascotSize, bleed, mahya));
}

/// What a card shows in its corner, one for each mode.
enum SeasonMotif { none, duel, free, math, cup, event }

/// Behind the content of a smaller card.
class SeasonCardArt extends StatelessWidget {
  const SeasonCardArt({
    super.key,
    required this.look,
    this.motif = SeasonMotif.none,
  });

  final SeasonLook look;
  final SeasonMotif motif;

  @override
  Widget build(BuildContext context) =>
      _Decoration(painter: _CardPainter(look, motif));
}

/// Behind a whole screen: faint, so text on it stays readable.
class SeasonBackdrop extends StatelessWidget {
  const SeasonBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = SeasonLook.from(context);
    final theme = Theme.of(context);
    if (look.art == SeasonArt.none) return child;
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Decoration(
            painter: _BackdropPainter(
              look,
              theme.colorScheme.primary,
              theme.brightness == Brightness.dark,
              MediaQuery.paddingOf(context).top,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Puts [SeasonBackdrop] behind every page, whichever transition the
/// platform uses.
class SeasonPageTransitions extends PageTransitionsBuilder {
  const SeasonPageTransitions(this._platform);

  final PageTransitionsBuilder _platform;

  /// The platforms' own transitions with the backdrop added.
  static PageTransitionsTheme get theme => PageTransitionsTheme(
    builders: {
      for (final MapEntry(:key, :value)
          in const PageTransitionsTheme().builders.entries)
        key: SeasonPageTransitions(value),
    },
  );

  @override
  Duration get transitionDuration => _platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _platform.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _platform.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _platform.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    SeasonBackdrop(child: child),
  );
}

class _Decoration extends StatelessWidget {
  const _Decoration({required this.painter});

  final CustomPainter painter;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: painter),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.look, this.mascotSize, this.bleed, this.mahya);

  final SeasonLook look;
  final double mascotSize;
  final double bleed;
  final List<String> mahya;

  /// How far the drawing runs on behind the button and the card's foot.
  static const _foot = 80.0;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(-bleed, 0, size.width + bleed, size.height);
    switch (look.art) {
      case SeasonArt.none:
        return;
      case SeasonArt.mahya:
        _stars(canvas, area.deflate(4), 26);
        _mosque(canvas, size);
      case SeasonArt.candy:
        _confetti(canvas, area.translate(0, 30), 46);
        _bunting(canvas, area.left, area.right, 8, sag: 22, flags: 11);
        final h = size.height;
        final w = size.width;
        final s = (h / 210).clamp(.6, 1.3);
        _sweet(canvas, Offset(w * .13, h * .50), -.45, s, _party[1]);
        _sweet(canvas, Offset(w * .40, h * .58), .5, s * .85, _party[0]);
        _sweet(canvas, Offset(w * .22, h * .80), .2, s * .8, _party[2]);
    }
  }

  /// A domed mosque and two minarets with the mahya between them: across
  /// the card when there is sky above the mascot, else to his left.
  void _mosque(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wide = h - mascotSize * .84 >= 84;
    final left = w * (wide ? .07 : .03);
    final right = w * (wide ? .93 : .68);
    final ground = h + _foot;
    final base = h * (wide ? .80 : .86);
    const top = 2.0;
    final centre = (left + right) / 2;
    final span = right - left;

    final path = Path()
      ..addRect(Rect.fromLTRB(-bleed, base, w + bleed, ground));
    _dome(path, centre, base, span * .15);
    _dome(path, centre - span * .24, base, span * .08);
    _dome(path, centre + span * .24, base, span * .08);
    if (!wide) _dome(path, w * .84, base, w * .09);
    for (final x in [left, right]) {
      _minaret(path, x, top, ground);
    }
    _silhouette(canvas, path, look.silhouette);

    for (final x in [left, right]) {
      for (final dx in [-6.0, -2.0, 2.0, 6.0]) {
        _light(canvas, Offset(x + dx, top + 32), 1.1, look.glow);
      }
    }
    if (mahya.isNotEmpty) {
      _mahya(canvas, left + 9, right - 9, top + 24, wide ? 3.9 : 3.4);
    }
  }

  /// [mahya] in lamps on sagging ropes.
  void _mahya(Canvas canvas, double x0, double x1, double y, double most) {
    final cols = mahya.map((l) => l.length * 6 - 1).reduce(math.max);
    final pitch = math.min((x1 - x0 - 12) / cols, most);
    final rope = Paint()
      ..color = look.glow.withValues(alpha: .35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    double sag(double x) {
      final t = (x - x0) / (x1 - x0);
      return 4 * t * (1 - t) * 6;
    }

    for (final (i, line) in mahya.indexed) {
      final top = y + i * pitch * 10.5;
      canvas.drawPath(
        Path()
          ..moveTo(x0, top)
          ..quadraticBezierTo((x0 + x1) / 2, top + 12, x1, top),
        rope,
      );
      var x = (x0 + x1 - (line.length * 6 - 1) * pitch) / 2;
      for (final letter in line.split('')) {
        for (final (r, bits) in (_lamps[letter] ?? const <int>[]).indexed) {
          for (var c = 0; c < 5; c++) {
            if (bits & (16 >> c) == 0) continue;
            final at = x + c * pitch;
            _light(
              canvas,
              Offset(at, top + sag(at) + (r + .6) * pitch),
              pitch * .33,
              look.glow,
            );
          }
        }
        x += 6 * pitch;
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.look != look ||
      old.mascotSize != mascotSize ||
      old.bleed != bleed ||
      old.mahya != mahya;
}

/// 5 × 9 lamps per letter: a row for dots, seven for the letter, one for
/// the tail of Ç and Ş.
const _lamps = {
  'A': [0, 14, 17, 17, 31, 17, 17, 17, 0],
  'B': [0, 30, 17, 17, 30, 17, 17, 30, 0],
  'C': [0, 14, 17, 16, 16, 16, 17, 14, 0],
  'Ç': [0, 14, 17, 16, 16, 16, 17, 14, 4],
  'D': [0, 30, 17, 17, 17, 17, 17, 30, 0],
  'E': [0, 31, 16, 16, 30, 16, 16, 31, 0],
  'G': [0, 14, 17, 16, 23, 17, 17, 14, 0],
  'H': [0, 17, 17, 17, 31, 17, 17, 17, 0],
  'I': [0, 14, 4, 4, 4, 4, 4, 14, 0],
  'İ': [4, 0, 14, 4, 4, 4, 4, 14, 0],
  'K': [0, 17, 18, 20, 24, 20, 18, 17, 0],
  'L': [0, 16, 16, 16, 16, 16, 16, 31, 0],
  'M': [0, 17, 27, 21, 21, 17, 17, 17, 0],
  'N': [0, 17, 25, 21, 19, 17, 17, 17, 0],
  'O': [0, 14, 17, 17, 17, 17, 17, 14, 0],
  'R': [0, 30, 17, 17, 30, 20, 18, 17, 0],
  'S': [0, 15, 16, 16, 14, 1, 1, 30, 0],
  'Ş': [0, 15, 16, 16, 14, 1, 1, 30, 4],
  'T': [0, 31, 4, 4, 4, 4, 4, 4, 0],
  'U': [0, 17, 17, 17, 17, 17, 17, 14, 0],
  'Ü': [10, 0, 17, 17, 17, 17, 17, 14, 0],
  'V': [0, 17, 17, 17, 17, 17, 10, 4, 0],
  'Y': [0, 17, 17, 10, 4, 4, 4, 4, 0],
  'Z': [0, 31, 1, 2, 4, 8, 16, 31, 0],
};

class _CardPainter extends CustomPainter {
  const _CardPainter(this.look, this.motif);

  final SeasonLook look;
  final SeasonMotif motif;

  @override
  void paint(Canvas canvas, Size size) {
    switch (look.art) {
      case SeasonArt.none:
        return;
      case SeasonArt.mahya:
        _ramadan(canvas, size);
      case SeasonArt.candy:
        _eid(canvas, size);
    }
  }

  void _ramadan(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Away from the text, where a star reads as a dot of a letter.
    _stars(canvas, Rect.fromLTRB(w * .62, 0, w, h * .6), (w / 26).round());
    final path = Path();
    final base = h - 14;
    path.addRect(Rect.fromLTRB(0, base, w, h));
    // The skyline repeats along a wide card.
    final town = math.max(1, (w / 190).round());
    for (var i = 0; i < town; i++) {
      final x = w * i / town;
      final t = w / town;
      _dome(path, x + t * .72, base, 24);
      _dome(path, x + t * .52, base, 12);
      _dome(path, x + t * .91, base, 12);
      _dome(path, x + t * .18, base, 9);
      _minaret(path, x + t * .385, h - 58, h, scale: .6);
    }
    _silhouette(canvas, path, look.silhouette.withValues(alpha: .42));

    void lantern(double x, double drop, double s) =>
        _lantern(canvas, Offset(x, drop), s, look.glow);
    switch (motif) {
      case SeasonMotif.none:
        break;
      case SeasonMotif.duel:
        // One for each player.
        lantern(w - 92, 12, .5);
        lantern(w - 60, 24, .5);
      case SeasonMotif.free:
        _moon(canvas, Offset(w - 74, 34), 17, look.glow);
        _star(canvas, Offset(w - 60, 29), 5, look.glow);
      case SeasonMotif.math:
        for (final (x, y, r) in [(82.0, 34.0, 17.0), (50.0, 62.0, 10.0)]) {
          _rosette(canvas, Offset(w - x, y), r, look.glow);
        }
      case SeasonMotif.cup:
        lantern(w - 76, 14, .72);
      case SeasonMotif.event:
        lantern(38, 10, .95);
    }
  }

  void _eid(Canvas canvas, Size size) {
    final w = size.width;
    _confetti(canvas, Offset.zero & size, (w / 14).round(), alpha: .35);
    _bunting(
      canvas,
      0,
      w,
      0,
      sag: 5,
      flags: (w / 21).round(),
      drop: 11,
      alpha: .9,
    );
    switch (motif) {
      case SeasonMotif.none || SeasonMotif.event:
        break;
      case SeasonMotif.duel:
        _balloon(canvas, Offset(w - 86, 38), .62, _party[3]);
        _balloon(canvas, Offset(w - 62, 50), .62, _party[2]);
      case SeasonMotif.free:
        _sweet(canvas, Offset(w - 76, 40), -.4, .62, _party[1]);
        _sweet(canvas, Offset(w - 40, 72), .45, .62, _party[0]);
      case SeasonMotif.math:
        _gift(canvas, Offset(w - 74, 44), .8, _party[1]);
      case SeasonMotif.cup:
        _balloon(canvas, Offset(w - 74, 40), .72, _party[0]);
        _sweet(canvas, Offset(w - 38, 74), .4, .55, _party[2]);
    }
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.look != look || old.motif != motif;
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.look, this.ink, this.dark, this.top);

  final SeasonLook look;
  final Color ink;
  final bool dark;

  /// Height of the status bar.
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (look.art) {
      case SeasonArt.none:
        return;
      case SeasonArt.mahya:
        final faint = ink.withValues(alpha: dark ? .10 : .07);
        final path = Path()..addRect(Rect.fromLTRB(0, h - 46, w, h));
        _dome(path, w * .5, h - 46, w * .16);
        _dome(path, w * .27, h - 46, w * .09);
        _dome(path, w * .73, h - 46, w * .09);
        _dome(path, w * .05, h - 46, w * .07);
        _dome(path, w * .95, h - 46, w * .07);
        for (final x in [.14, .86]) {
          _minaret(path, w * x, h - 210, h, scale: 1.3);
        }
        _silhouette(canvas, path, faint);
        _garland(canvas, w, dark ? look.glow : look.goldOnLight);
      case SeasonArt.candy:
        _confetti(
          canvas,
          Rect.fromLTRB(0, top + 50, w, h),
          70,
          alpha: dark ? .22 : .38,
        );
        _bunting(
          canvas,
          0,
          w,
          0,
          sag: 3,
          flags: 19,
          drop: 11,
          alpha: dark ? .5 : .55,
        );
    }
  }

  /// Little stars and crescents on a string along the top edge.
  void _garland(Canvas canvas, double w, Color gold) {
    const count = 11;
    final color = gold.withValues(alpha: .6);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(w / 2, 8, w, 0),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var i = 0; i < count; i++) {
      final t = (i + .5) / count;
      final at = Offset(w * t, 16 * t * (1 - t) + 7);
      i.isEven ? _star(canvas, at, 4.5, color) : _moon(canvas, at, 4.5, color);
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.look != look || old.ink != ink || old.dark != dark || old.top != top;
}

// Shared shapes

void _stars(Canvas canvas, Rect area, int count) {
  final rng = math.Random(7);
  for (var i = 0; i < count; i++) {
    canvas.drawCircle(
      Offset(
        area.left + rng.nextDouble() * area.width,
        area.top + rng.nextDouble() * area.height,
      ),
      .7 + rng.nextDouble() * 1.1,
      Paint()
        ..color = Colors.white.withValues(alpha: .25 + rng.nextDouble() * .45),
    );
  }
}

/// A dome of radius [r] standing on [y], with its finial.
void _dome(Path path, double x, double y, double r) {
  path
    ..moveTo(x - r, y + 1)
    ..cubicTo(x - r, y - r * .75, x - r * .35, y - r * .95, x, y - r * 1.12)
    ..cubicTo(x + r * .35, y - r * .95, x + r, y - r * .75, x + r, y + 1)
    ..close()
    ..addRect(
      Rect.fromLTRB(x - r * .03, y - r * 1.34, x + r * .03, y - r * 1.05),
    );
}

void _minaret(
  Path path,
  double x,
  double top,
  double ground, {
  double scale = 1,
}) {
  final s = scale;
  path
    ..addRect(Rect.fromLTRB(x - 4.5 * s, top + 22 * s, x + 4.5 * s, ground))
    ..addRect(
      Rect.fromLTRB(x - 7.5 * s, top + 34 * s, x + 7.5 * s, top + 39 * s),
    )
    ..moveTo(x - 5.5 * s, top + 23 * s)
    ..lineTo(x, top)
    ..lineTo(x + 5.5 * s, top + 23 * s)
    ..close();
}

/// Fills [path] in one even tone, also where its parts overlap.
void _silhouette(Canvas canvas, Path path, Color color) {
  canvas
    ..saveLayer(null, Paint()..color = Colors.black.withValues(alpha: color.a))
    ..drawPath(path, Paint()..color = color.withValues(alpha: 1))
    ..restore();
}

void _light(Canvas canvas, Offset at, double r, Color glow) {
  canvas
    ..drawCircle(at, r * 2.3, Paint()..color = glow.withValues(alpha: .22))
    ..drawCircle(at, r, Paint()..color = glow);
}

void _moon(Canvas canvas, Offset at, double r, Color color) {
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: at, radius: r)),
      Path()..addOval(
        Rect.fromCircle(center: at + Offset(r * .42, -r * .2), radius: r * .84),
      ),
    ),
    Paint()..color = color,
  );
}

void _star(Canvas canvas, Offset at, double r, Color color) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final radius = i.isEven ? r : r * .45;
    final a = -math.pi / 2 + math.pi / 5 * i;
    final p = at + Offset(math.cos(a), math.sin(a)) * radius;
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(path..close(), Paint()..color = color);
}

/// Two crossed squares in a ring, as on tiles and Koran pages.
void _rosette(Canvas canvas, Offset at, double r, Color color) {
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  canvas
    ..save()
    ..translate(at.dx, at.dy);
  for (var i = 0; i < 2; i++) {
    canvas
      ..drawRect(Rect.fromCircle(center: Offset.zero, radius: r * .72), line)
      ..rotate(math.pi / 4);
  }
  canvas
    ..drawCircle(Offset.zero, r * .36, line)
    ..restore();
}

/// A brass lantern hanging from [top] to [at], where its cap starts.
void _lantern(
  Canvas canvas,
  Offset at,
  double s,
  Color glow, {
  double top = 0,
}) {
  final metal = Paint()..color = const Color(0xFFE2A93B);
  canvas.drawLine(
    Offset(at.dx, top),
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
              colors: [glow.withValues(alpha: .45), glow.withValues(alpha: 0)],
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

const _party = [
  Color(0xFFFFD24A),
  Color(0xFF5FE0D0),
  Color(0xFFFF8FB8),
  Color(0xFF8EC5FF),
  Color(0xFFFFA25C),
];

void _confetti(Canvas canvas, Rect area, int count, {double alpha = .6}) {
  final rng = math.Random(4);
  for (var i = 0; i < count; i++) {
    canvas
      ..save()
      ..translate(
        area.left + rng.nextDouble() * area.width,
        area.top + rng.nextDouble() * area.height,
      )
      ..rotate(rng.nextDouble() * math.pi)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3.5, -1.6, 7, 3.2),
          const Radius.circular(1.2),
        ),
        Paint()..color = _party[i % _party.length].withValues(alpha: alpha),
      )
      ..restore();
  }
}

void _bunting(
  Canvas canvas,
  double x0,
  double x1,
  double y, {
  required double sag,
  required int flags,
  double drop = 25,
  double alpha = 1,
}) {
  Offset at(double t) => Offset(x0 + (x1 - x0) * t, y + 4 * t * (1 - t) * sag);
  for (var i = 0; i < flags; i++) {
    final a = at((i + .12) / flags);
    final b = at((i + .88) / flags);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 + drop)
        ..close(),
      Paint()..color = _party[i % _party.length].withValues(alpha: alpha),
    );
  }
  canvas.drawPath(
    Path()
      ..moveTo(x0, y)
      ..quadraticBezierTo((x0 + x1) / 2, y + sag * 2, x1, y),
    Paint()
      ..color = Colors.white.withValues(alpha: .85 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
  );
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

void _balloon(Canvas canvas, Offset at, double s, Color color) {
  canvas
    ..drawPath(
      Path()
        ..moveTo(at.dx, at.dy + 20 * s)
        ..quadraticBezierTo(
          at.dx - 8 * s,
          at.dy + 34 * s,
          at.dx + 2 * s,
          at.dy + 50 * s,
        ),
      Paint()
        ..color = Colors.white.withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    )
    ..drawOval(
      Rect.fromCenter(center: at, width: 33 * s, height: 40 * s),
      Paint()..color = color,
    )
    ..drawOval(
      Rect.fromCenter(
        center: at + Offset(-7 * s, -9 * s),
        width: 7 * s,
        height: 11 * s,
      ),
      Paint()..color = Colors.white.withValues(alpha: .55),
    );
}

void _gift(Canvas canvas, Offset at, double s, Color color) {
  final ribbon = Paint()..color = _party[0];
  final bow = Paint()
    ..color = _party[0]
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(-.12)
    ..scale(s)
    ..drawOval(const Rect.fromLTRB(-13, -23, 0, -13), bow)
    ..drawOval(const Rect.fromLTRB(0, -23, 13, -13), bow)
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-16, -4, 16, 20),
        const Radius.circular(3),
      ),
      Paint()..color = color,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-19, -13, 19, -3),
        const Radius.circular(3),
      ),
      Paint()..color = Color.lerp(color, Colors.white, .3)!,
    )
    ..drawRect(const Rect.fromLTRB(-3, -13, 3, 20), ribbon)
    ..restore();
}

/// A season's picture for the stores' event cards (tools/store/
/// render_event_test.dart), drawn with the same shapes as the app. No
/// letters anywhere: both stores refuse text in event images.
///
/// With [scene] the mosque, the mascot and the rest stand in that part and
/// the background runs on around it, to leave room for a slogan; no star or
/// confetti falls in [quiet], where the slogan is.
void paintSeasonPoster(
  Canvas canvas,
  Size size,
  SeasonLook look, {
  Rect? scene,
  Rect? quiet,
}) {
  final box = scene ?? Offset.zero & size;
  final unit = box.shortestSide / 360;
  final w = box.width / unit;
  final h = box.height / unit;
  final tall = h > w * 1.2;
  canvas
    ..save()
    ..clipRect(Offset.zero & size)
    ..translate(box.left, box.top)
    ..scale(unit);
  // The whole picture, as the scene counts.
  final all = Rect.fromLTWH(
    -box.left / unit,
    -box.top / unit,
    size.width / unit,
    size.height / unit,
  );
  void loose(VoidCallback draw) {
    canvas.save();
    if (quiet != null) {
      canvas.clipRect(
        Rect.fromLTRB(
          (quiet.left - box.left) / unit,
          (quiet.top - box.top) / unit,
          (quiet.right - box.left) / unit,
          (quiet.bottom - box.top) / unit,
        ),
        clipOp: ui.ClipOp.difference,
      );
    }
    draw();
    canvas.restore();
  }

  canvas.drawRect(
    all,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: look.hero,
      ).createShader(all),
  );
  final mid = w / 2;
  // The mascot's box: his face stays clear of the edges the stores cut and
  // of the text they lay over the foot.
  final square = !tall && w < h * 1.2;
  final m = tall ? 330.0 : (square ? 236.0 : 275.0);
  final top = tall ? h * .33 : h - m * .93;
  switch (look.art) {
    case SeasonArt.none:
      break;
    case SeasonArt.mahya:
      loose(() => _stars(canvas, all, (all.width * all.height / 2600).round()));
      final base = tall ? h * .62 : h * .80;
      final left = tall ? w * .13 : w * .15;
      final right = w - left;
      final path = Path()
        ..addRect(Rect.fromLTRB(all.left, base, all.right, all.bottom));
      final r = tall ? w * .33 : w * .17;
      _dome(path, mid, base, r);
      for (final side in [-1, 1]) {
        _dome(path, mid + side * r * 1.35, base, r * .5);
        _dome(path, mid + side * r * 2.15, base, r * .32);
      }
      final tip = tall ? h * .10 : h * .09;
      for (final x in [left, right]) {
        _minaret(path, x, tip, h, scale: 1.7);
      }
      _silhouette(canvas, path, look.silhouette);
      final rope = tip + 64;
      for (final x in [left, right]) {
        for (final dx in [-10.0, -3.4, 3.4, 10.0]) {
          _light(canvas, Offset(x + dx, tip + 56), 1.7, look.glow);
        }
      }
      _lampPicture(canvas, left + 14, right - 14, rope, look.glow, tall);
      for (final (x, drop, s) in [
        (w * .05, h * .20, 1.0),
        (w * .95, h * .26, .85),
      ]) {
        _lantern(canvas, Offset(x, drop), s, look.glow, top: all.top);
      }
    case SeasonArt.candy:
      loose(
        () => _confetti(canvas, all, (all.width * all.height / 1500).round()),
      );
      _bunting(
        canvas,
        all.left,
        all.right,
        all.top,
        sag: 34,
        flags: (all.width / 42).round(),
        drop: 34,
      );
      for (final (x, y, s, i) in [
        (.13, .36, 1.7, 3),
        (.23, .50, 1.3, 2),
        (.87, .40, 1.7, 0),
        (.78, .30, 1.2, 1),
      ]) {
        _balloon(canvas, Offset(w * x, h * (tall ? y * .6 : y)), s, _party[i]);
      }
      for (final (x, y, a, s, i) in [
        (.12, .78, -.4, 1.2, 1),
        (.25, .88, .5, .95, 0),
        (.90, .76, .45, 1.2, 2),
      ]) {
        _sweet(canvas, Offset(w * x, h * y), a, s, _party[i]);
      }
      _gift(canvas, Offset(w * .78, h * .86), 1.5, _party[1]);
  }
  canvas
    ..translate(mid - m / 2, top)
    ..scale(m);
  Philosopher(look: look.mascot).paintPhilosopher(
    canvas,
    const Offset(.5, .46),
    1.25,
    bottom: (all.bottom - top) / m + .1,
  );
  canvas.restore();
}

/// A crescent and stars in lamps, hung between two minarets: a mahya that
/// shows a picture instead of words.
void _lampPicture(
  Canvas canvas,
  double x0,
  double x1,
  double y,
  Color glow,
  bool tall,
) {
  final line = Paint()
    ..color = glow.withValues(alpha: .35)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final mid = (x0 + x1) / 2;
  canvas.drawPath(
    Path()
      ..moveTo(x0, y)
      ..quadraticBezierTo(mid, y + 28, x1, y),
    line,
  );
  void lamps(Path path) {
    for (final metric in path.computeMetrics()) {
      final n = (metric.length / 6.2).round();
      for (var i = 0; i < n; i++) {
        final at = metric.getTangentForOffset(metric.length * i / n)!.position;
        _light(canvas, at, 1.7, glow);
      }
    }
  }

  Path star(Offset at, double r) {
    final points = [
      for (var i = 0; i < 10; i++)
        at +
            Offset.fromDirection(
              -math.pi / 2 + math.pi / 5 * i,
              i.isEven ? r : r * .45,
            ),
    ];
    return Path()..addPolygon(points, true);
  }

  final span = x1 - x0;
  final side = span < 300 ? .15 : .19;
  final c = Offset(tall ? mid : x0 + span * side, y + (tall ? 62 : 46));
  final r = tall ? 42.0 : (span < 300 ? 24.0 : 30.0);
  // Strings from the rope down to what hangs on it.
  void hang(double x, double to) {
    final t = (x - x0) / span;
    canvas.drawLine(Offset(x, y + 56 * t * (1 - t)), Offset(x, to), line);
  }

  hang(c.dx, c.dy - r);
  lamps(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(center: c + Offset(r * .5, -r * .1), radius: r * .8),
      ),
    ),
  );
  if (tall) {
    for (final x in [mid - span * .33, mid + span * .33]) {
      hang(x, y + 26);
      lamps(star(Offset(x, y + 44), 18));
    }
  } else {
    hang(x1 - span * side, y + 24);
    lamps(star(Offset(x1 - span * side, y + 46), 22));
  }
}
