import 'package:flutter/material.dart';

import '../../core/mascot_look.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/mascot_portrait.dart';

/// The top of the duel lobby, inside a pinned app bar: the player's mascot
/// on blue facing a hidden opponent on red, a bolt between them. Scrolled
/// up, only the two colours stay behind the title.
class DuelStage extends StatelessWidget {
  const DuelStage({
    super.key,
    required this.look,
    required this.name,
    required this.onName,
    required this.height,
  });

  final MascotLook look;

  /// The player's name, or null when none is chosen yet.
  final String? name;

  /// Tapping the player's name: change it, or choose one.
  final VoidCallback onName;

  /// The full height, without the status bar.
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final portrait = (height * .62).clamp(110.0, 218.0);
    return LayoutBuilder(
      builder: (context, box) {
        final range = height - kToolbarHeight;
        final open = range <= 0
            ? 0.0
            : ((box.maxHeight - top - kToolbarHeight) / range).clamp(0.0, 1.0);
        // Gone before the faces would reach the title.
        final shown = ((open - .4) / .5).clamp(0.0, 1.0);
        return ClipRect(
          child: CustomPaint(
            painter: const _SplitPainter(),
            child: shown == 0
                ? null
                : Opacity(
                    opacity: shown,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: _players(top, portrait),
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _players(double top, double portrait) => Stack(
    children: [
      Positioned(
        left: -portrait * .1,
        bottom: 0,
        child: MascotPortrait(look: look, size: portrait),
      ),
      Positioned(
        right: -portrait * .1,
        bottom: 0,
        child: _HiddenOpponent(size: portrait),
      ),
      Positioned.fill(
        top: top + kToolbarHeight,
        child: const CustomPaint(painter: _BoltPainter()),
      ),
      Positioned(
        left: 16,
        right: 16,
        top: top + kToolbarHeight + 4,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 48,
          children: [
            Flexible(
              child: _NamePill(
                text: name ?? AppStrings.duelYou,
                icon: name == null
                    ? Icons.edit_rounded
                    : Icons.settings_rounded,
                onTap: onName,
              ),
            ),
            const _NamePill(text: AppStrings.duelYourOpponent),
          ],
        ),
      ),
    ],
  );
}

/// Someone in a fez, only as a dark shape with a "?" on the face.
class _HiddenOpponent extends StatelessWidget {
  const _HiddenOpponent({required this.size});

  final double size;

  static const _look = MascotLook(beard: MascotBeard.short, hat: MascotHat.fez);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Stack(
      alignment: Alignment.center,
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.mode(
            Color(0xFF6E1420),
            BlendMode.srcIn,
          ),
          child: MascotPortrait(look: _look, size: size),
        ),
        Text(
          '?',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * .3,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

/// A name on the stage; the player's own is white and can be tapped.
class _NamePill extends StatelessWidget {
  const _NamePill({required this.text, this.icon, this.onTap});

  final String text;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mine = onTap != null;
    final colour = mine ? const Color(0xFF1D4FC4) : Colors.white;
    final pill = Material(
      color: mine ? Colors.white : Colors.black.withValues(alpha: .28),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: colour),
                ),
              ),
              if (icon != null) Icon(icon, size: 17, color: colour),
            ],
          ),
        ),
      ),
    );
    if (!mine) return pill;
    return Tooltip(message: AppStrings.duelNameInSettings, child: pill);
  }
}

/// Blue and red halves with a slanted white seam and speed lines.
class _SplitPainter extends CustomPainter {
  const _SplitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final rect = Offset.zero & size;
    final seamTop = Offset(w * .66, 0);
    final seamBottom = Offset(w * .34, h);
    void half(double edge, Alignment from, Alignment to, List<Color> colors) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(edge, 0),
          seamTop,
          seamBottom,
          Offset(edge, h),
        ], true),
        Paint()
          ..shader = LinearGradient(
            begin: from,
            end: to,
            colors: colors,
          ).createShader(rect),
      );
    }

    half(0, Alignment.topLeft, Alignment.bottomRight, const [
      Color(0xFF4A85F5),
      Color(0xFF1D4FC4),
    ]);
    half(w, Alignment.topRight, Alignment.bottomLeft, const [
      Color(0xFFE5555A),
      Color(0xFFB92A35),
    ]);
    final speed = Paint()
      ..color = Colors.white.withValues(alpha: .1)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; 70.0 + i * 46 < h; i++) {
      final y = 70.0 + i * 46;
      canvas
        ..drawLine(Offset(0, y), Offset(30.0 + (i * 37) % 70, y), speed)
        ..drawLine(
          Offset(w, y + 20),
          Offset(w - 30 - (i * 53) % 70, y + 20),
          speed,
        );
    }
    canvas.drawLine(
      seamTop,
      seamBottom,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 6,
    );
  }

  @override
  bool shouldRepaint(_SplitPainter old) => false;
}

/// The bolt between the two, outlined like the mascots.
class _BoltPainter extends CustomPainter {
  const _BoltPainter();

  static const _points = [
    Offset(.15, -.5),
    Offset(-.32, .08),
    Offset(-.04, .08),
    Offset(-.16, .5),
    Offset(.34, -.1),
    Offset(.05, -.1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final h = (size.height * .34).clamp(48.0, 104.0);
    final at = Offset(size.width / 2, size.height * .38);
    final bolt = Path()
      ..addPolygon([for (final p in _points) at + p * h], true);
    canvas
      ..drawPath(
        bolt,
        Paint()
          ..color = const Color(0xFF1C2742)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(bolt, Paint()..color = Palette.sun);
  }

  @override
  bool shouldRepaint(_BoltPainter old) => false;
}
