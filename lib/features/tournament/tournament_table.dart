import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/mascot_look.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/mascot_portrait.dart';

/// The round table of the tournament's first screen: the player's mascot
/// at the near side and seven empty seats, one for each friend who can
/// still come. The two seats a tournament cannot start without stand out.
class TournamentTable extends StatelessWidget {
  const TournamentTable({
    super.key,
    required this.look,
    required this.onSeat,
    this.maxSide = 380,
  });

  final MascotLook look;

  /// Tapping an empty seat; null while no room can be opened. Screen
  /// readers have the button below for this.
  final VoidCallback? onSeat;
  final double maxSide;

  static const _seats = 8;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth, maxSide);
        return Center(
          heightFactor: 1,
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              children: [
                Center(child: _Top(size: side * .63)),
                for (var i = 0; i < _seats; i++) _place(context, side, i),
              ],
            ),
          ),
        );
      },
    ),
  );

  /// Seat [i], clockwise from the player's own at the bottom.
  Widget _place(BuildContext context, double side, int i) {
    final angle = math.pi / 2 + i * 2 * math.pi / _seats;
    final size = side * (i == 0 ? .235 : .18);
    final centre =
        Offset(side / 2, side * .49) +
        Offset(math.cos(angle), math.sin(angle)) * side * .385;
    return Positioned(
      left: centre.dx - size / 2,
      top: centre.dy - size / 2,
      width: size,
      height: size,
      child: i == 0
          ? _mine(size)
          : _empty(context, size, needed: i == 1 || i == _seats - 1),
    );
  }

  Widget _mine(double size) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0xFFBFE6D8),
    ),
    foregroundDecoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Palette.sun, width: 5),
    ),
    child: MascotPortrait(look: look, size: size),
  );

  Widget _empty(BuildContext context, double size, {required bool needed}) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).cardTheme.color,
      shape: CircleBorder(
        side: BorderSide(
          color: needed ? scheme.primary : scheme.outlineVariant,
          width: 2.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onSeat,
        child: Icon(
          needed ? Icons.person_add_alt_1_rounded : Icons.add_rounded,
          size: size * .42,
          color: needed ? scheme.primary : scheme.outline,
        ),
      ),
    );
  }
}

/// The table top: a cup, and who plays what.
class _Top extends StatelessWidget {
  const _Top({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .06),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Palette.cupStart, Palette.cupEnd],
        ),
        // The table's edge.
        boxShadow: [BoxShadow(color: Color(0xFF0A4F48), offset: Offset(0, 7))],
      ),
      child: Container(
        padding: EdgeInsets.all(size * .14),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: .25),
            width: 2,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                color: Palette.sun,
                size: 64,
              ),
              Text(
                AppStrings.tournamentTableSize,
                style: text.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                AppStrings.tournamentTableQuestions,
                style: text.bodyMedium?.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
