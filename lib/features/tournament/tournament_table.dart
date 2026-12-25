import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/mascot_look.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/mascot_portrait.dart';

/// Someone at the table.
class TableGuest {
  const TableGuest({
    required this.id,
    required this.look,
    this.name,
    this.isHost = false,
    this.waiting,
    this.removable = false,
    this.onTap,
  });

  final int id;
  final MascotLook look;

  /// Shown under the mascot; null where the screen shows it elsewhere.
  final String? name;

  /// Wears the host's crown.
  final bool isHost;

  /// Why the others wait for this player (away, on the results), or null
  /// when ready.
  final String? waiting;

  /// The host may remove this player ([onTap] offers it).
  final bool removable;
  final VoidCallback? onTap;
}

/// The tournament's round table: this player at the near side, the others
/// filling the seats on both sides, and a "+" on each empty one. The empty
/// seats a tournament cannot start without stand out.
class TournamentTable extends StatelessWidget {
  const TournamentTable({
    super.key,
    required this.guests,
    required this.onEmptySeat,
    required this.child,
    this.seats = 8,
    this.needed = 3,
    this.maxSide = 380,
  });

  /// This player first.
  final List<TableGuest> guests;

  /// Tapping an empty seat; null while it can do nothing. Screen readers
  /// have a button elsewhere for the same.
  final VoidCallback? onEmptySeat;

  /// On the table top, under the cup's light; scaled down to fit.
  final Widget child;
  final int seats;

  /// Players it takes to start.
  final int needed;
  final double maxSide;

  /// The place around the table of the [n]th guest: nearest seats first,
  /// left and right in turn. 0 is the near side, counted clockwise.
  int _placeOf(int n) => n.isOdd ? (n + 1) ~/ 2 : (seats - n ~/ 2) % seats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.min(box.maxWidth, maxSide);
      return Center(
        heightFactor: 1,
        child: SizedBox.square(
          dimension: side,
          child: Stack(
            // The near side's name hangs below the square.
            clipBehavior: Clip.none,
            children: [
              Center(
                child: _Top(size: side * .63, child: child),
              ),
              for (var n = 0; n < seats; n++) _seat(side, n),
            ],
          ),
        ),
      );
    },
  );

  Widget _seat(double side, int n) {
    final angle = math.pi / 2 + _placeOf(n) * 2 * math.pi / seats;
    final mine = n == 0;
    final size = side * (mine ? .22 : .18);
    // A name is wider than its mascot; neighbours are this far apart.
    final width = side * .28;
    final centre =
        Offset(side / 2, side * .48) +
        Offset(math.cos(angle), math.sin(angle)) * side * .385;
    final guest = n < guests.length ? guests[n] : null;
    return Positioned(
      key: ValueKey(guest?.id ?? -n - 1),
      left: (centre.dx - width / 2).clamp(0.0, side - width),
      top: centre.dy - size / 2,
      width: width,
      child: guest == null
          ? _EmptySeat(size: size, needed: n < needed, onTap: onEmptySeat)
          : _TakenSeat(
              guest: guest,
              size: size,
              mine: mine,
              marksLeft: mine || math.cos(angle) < -.01,
            ),
    );
  }
}

class _TakenSeat extends StatelessWidget {
  const _TakenSeat({
    required this.guest,
    required this.size,
    required this.mine,
    required this.marksLeft,
  });

  final TableGuest guest;
  final double size;
  final bool mine;

  /// Badges sit on the side away from the table.
  final bool marksLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = guest.name;
    final face = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFDAD6FF),
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: mine ? Palette.sun : scheme.primary,
          width: mine ? 5 : 2.5,
        ),
      ),
      child: MascotPortrait(look: guest.look, size: size),
    );
    final seat = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size + 16,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              face,
              if (guest.waiting != null)
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.surface.withValues(alpha: .6),
                  ),
                ),
              if (guest.isHost)
                Positioned(
                  left: marksLeft ? 0 : null,
                  right: marksLeft ? null : 0,
                  top: -4,
                  child: const Tooltip(
                    message: AppStrings.tournamentHost,
                    child: _Badge(
                      icon: Icons.workspace_premium_rounded,
                      colour: Palette.sun,
                      on: Palette.onSun,
                    ),
                  ),
                ),
              if (guest.waiting != null)
                _Badge(
                  icon: Icons.hourglass_top_rounded,
                  colour: scheme.tertiary,
                  on: scheme.onTertiary,
                )
              else if (guest.removable)
                Positioned(
                  left: marksLeft ? 0 : null,
                  right: marksLeft ? null : 0,
                  top: -4,
                  child: _Badge(
                    icon: Icons.more_horiz_rounded,
                    colour: scheme.primary,
                    on: scheme.onPrimary,
                  ),
                ),
            ],
          ),
        ),
        if (name != null)
          Transform.translate(
            offset: const Offset(0, -5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: mine ? Palette.sun : theme.cardTheme.color,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: mine ? Palette.sun : scheme.outlineVariant,
                ),
              ),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: mine ? Palette.onSun : scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
    // A new guest pops up on the seat.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: .6, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Semantics(
        button: guest.onTap != null,
        label: guest.waiting,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: guest.onTap,
          child: seat,
        ),
      ),
    );
  }
}

/// A small round mark on a seat.
class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.colour, required this.on});

  final IconData icon;
  final Color colour;
  final Color on;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(shape: BoxShape.circle, color: colour),
    child: Icon(icon, size: 17, color: on),
  );
}

class _EmptySeat extends StatelessWidget {
  const _EmptySeat({
    required this.size,
    required this.needed,
    required this.onTap,
  });

  final double size;
  final bool needed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ExcludeSemantics(
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: Material(
            color: theme.cardTheme.color,
            shape: CircleBorder(
              side: BorderSide(
                color: needed ? scheme.primary : scheme.outlineVariant,
                width: 2.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Icon(
                needed ? Icons.person_add_alt_1_rounded : Icons.add_rounded,
                size: size * .42,
                color: needed ? scheme.primary : scheme.outline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The table top, in the indigo of the home screen's card.
class _Top extends StatelessWidget {
  const _Top({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .06),
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Palette.heroTop, Palette.heroBottom],
      ),
      // The table's edge.
      boxShadow: [BoxShadow(color: Color(0xFF1B1366), offset: Offset(0, 7))],
    ),
    child: Container(
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * .1),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: .25),
          width: 2,
        ),
      ),
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    ),
  );
}
