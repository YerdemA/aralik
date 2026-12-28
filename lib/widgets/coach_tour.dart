import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/mascot_look.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import 'mascot.dart';
import 'mascot_portrait.dart';

/// One step of a guided tour: a widget to light up ([target], or none for a
/// card in the middle) and what to say about it.
class CoachStep {
  const CoachStep({this.target, required this.title, required this.body});

  /// The widget to point at; null for a card on its own (a welcome).
  final GlobalKey? target;
  final String title;
  final String body;
}

/// Whether the tour was seen to the end or left with "Tanıtımdan çık".
enum CoachOutcome { finished, skipped }

/// Shows [steps] one by one over the current screen: the screen dims, the
/// step's widget stays lit in a rounded hole that glides to the next one,
/// and the player's mascot ([look]) says what it is on a card that points
/// at it, with a progress bar, "2 / 10", "İleri" and "Tanıtımdan çık".
/// A step without a widget is a welcome card like the home screen's main
/// card. Steps whose widget is not on screen are left out. No package.
Future<CoachOutcome> showCoachTour(
  BuildContext context,
  List<CoachStep> steps, {
  MascotLook look = const MascotLook(),
}) async {
  await _screenSettled(context);
  if (!context.mounted) return CoachOutcome.skipped;
  final shown = [
    for (final s in steps)
      if (s.target == null || _rectOf(s.target!) != null) s,
  ];
  if (shown.isEmpty) return CoachOutcome.finished;
  final outcome = await showGeneralDialog<CoachOutcome>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => _CoachOverlay(steps: shown, look: look),
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  return outcome ?? CoachOutcome.skipped;
}

/// Waits until the screen of [context] has finished sliding in: a widget
/// measured on the way would leave its hole beside it.
Future<void> _screenSettled(BuildContext context) async {
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || !animation.isAnimating) return;
  final done = Completer<void>();
  void onStatus(AnimationStatus status) {
    if (!status.isAnimating && !done.isCompleted) done.complete();
  }

  animation.addStatusListener(onStatus);
  await done.future;
  animation.removeStatusListener(onStatus);
  // The frame that lays it out in its place.
  await WidgetsBinding.instance.endOfFrame;
}

/// Where [key]'s widget is on screen, or null when it is not there.
Rect? _rectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  if (box.size.isEmpty) return null; // there, but nothing to see
  return box.localToGlobal(Offset.zero) & box.size;
}

class _CoachOverlay extends StatefulWidget {
  const _CoachOverlay({required this.steps, required this.look});

  final List<CoachStep> steps;
  final MascotLook look;

  @override
  State<_CoachOverlay> createState() => _CoachOverlayState();
}

class _CoachOverlayState extends State<_CoachOverlay> {
  int _index = 0;

  static const _gap = 8.0;

  /// The home screen's biggest corner (28) plus the gap; small buttons get
  /// a circle.
  static const _maxRadius = 28.0 + _gap;

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  /// On a short phone the step's widget may be scrolled away.
  void _reveal() {
    final target = widget.steps[_index].target?.currentContext;
    if (target == null || Scrollable.maybeOf(target) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !target.mounted) return;
      await Scrollable.ensureVisible(target, alignment: .5);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) setState(() {}); // it moved: the hole follows
    });
  }

  void _next() {
    if (_index == widget.steps.length - 1) {
      Navigator.of(context).pop(CoachOutcome.finished);
    } else {
      setState(() => _index++);
      _reveal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final step = widget.steps[_index];
    final target = step.target == null ? null : _rectOf(step.target!);
    // No widget: a hole of nothing in the middle (the card sits there).
    final hole =
        target?.inflate(_gap) ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(CoachOutcome.skipped);
      },
      child: Material(
        type: MaterialType.transparency,
        child: TweenAnimationBuilder<Rect?>(
          tween: RectTween(end: hole),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (context, rect, _) {
            final r = rect ?? hole;
            return Stack(
              children: [
                // Taps on the dim area do nothing: the buttons lead.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: CustomPaint(
                      painter: _DimPainter(
                        hole: r,
                        radius: target == null
                            ? 0
                            : (r.shortestSide / 2).clamp(0, _maxRadius),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: SafeArea(
                    minimum: const EdgeInsets.symmetric(vertical: 8),
                    child: target == null
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _BesideHole.side,
                              ),
                              child: _WelcomeCard(
                                step: step,
                                index: _index,
                                count: widget.steps.length,
                                onNext: _next,
                                onSkip: _skip,
                              ),
                            ),
                          )
                        : _beside(context, size, r, step),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _skip() => Navigator.of(context).pop(CoachOutcome.skipped);

  /// The card on the side of the hole with more room, its tip at the hole.
  Widget _beside(BuildContext context, Size size, Rect hole, CoachStep step) {
    final below = size.height - hole.bottom >= hole.top;
    final origin = MediaQuery.paddingOf(context).top;
    final tip = Padding(
      padding: EdgeInsets.only(
        // Clear of the card's round corners.
        left: (hole.center.dx - _BesideHole.side - _Tip.width / 2).clamp(
          22.0,
          size.width - 2 * _BesideHole.side - _Tip.width - 22,
        ),
      ),
      child: _Tip(up: below),
    );
    return CustomSingleChildLayout(
      delegate: _BesideHole(
        hole: hole.shift(Offset(0, -math.max(8.0, origin))),
        below: below,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (below) tip,
          Flexible(
            child: _CoachCard(
              key: ValueKey(_index),
              step: step,
              look: widget.look,
              index: _index,
              count: widget.steps.length,
              onNext: _next,
              onSkip: _skip,
            ),
          ),
          if (!below) tip,
        ],
      ),
    );
  }
}

/// Next to the hole, but never off the screen: with large text on a short
/// phone the card covers a little of the hole instead.
class _BesideHole extends SingleChildLayoutDelegate {
  _BesideHole({required this.hole, required this.below});

  static const side = 16.0;
  static const _gap = 4.0;

  final Rect hole;
  final bool below;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: constraints.maxWidth - 2 * side,
        maxWidth: constraints.maxWidth - 2 * side,
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final top = below ? hole.bottom + _gap : hole.top - _gap - childSize.height;
    return Offset(side, top.clamp(0.0, size.height - childSize.height));
  }

  @override
  bool shouldRelayout(_BesideHole old) =>
      old.hole != hole || old.below != below;
}

/// The card's tip, pointing [up] or down at the lit widget.
class _Tip extends StatelessWidget {
  const _Tip({required this.up});

  static const width = 24.0;
  static const height = 11.0;

  final bool up;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(width, height),
    painter: _TipPainter(up: up, color: _cardColor(context)),
  );
}

class _TipPainter extends CustomPainter {
  _TipPainter({required this.up, required this.color});

  final bool up;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final base = up ? size.height : 0.0;
    canvas.drawPath(
      Path()
        ..moveTo(0, base)
        ..lineTo(size.width / 2, size.height - base)
        ..lineTo(size.width, base)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TipPainter old) => old.up != up || old.color != color;
}

/// The page's colour; in the dark one shade up, to stand out of the dim.
Color _cardColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.light
      ? scheme.surface
      : scheme.surfaceContainer;
}

/// The dim screen with a rounded hole.
class _DimPainter extends CustomPainter {
  _DimPainter({required this.hole, required this.radius});

  final Rect hole;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(radius)));
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .66));
    if (radius > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole, Radius.circular(radius)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Palette.sun,
      );
    }
  }

  @override
  bool shouldRepaint(_DimPainter old) =>
      old.hole != hole || old.radius != radius;
}

/// What a step says, next to its widget: the mascot, the title and the text.
class _CoachCard extends StatelessWidget {
  const _CoachCard({
    super.key,
    required this.step,
    required this.look,
    required this.index,
    required this.count,
    required this.onNext,
    required this.onSkip,
  });

  final CoachStep step;
  final MascotLook look;
  final int index;
  final int count;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: _cardColor(context),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Progress(
              index: index,
              count: count,
              on: scheme.primary,
              off: scheme.primary.withValues(alpha: .18),
              text: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            _FadeIn(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Like the profile button on the home screen.
                  DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.primary, width: 2),
                    ),
                    child: ClipOval(
                      child: ColoredBox(
                        color: scheme.primary.withValues(alpha: .14),
                        child: MascotPortrait(look: look, size: 60),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(step.body, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _Buttons(
              last: index == count - 1,
              skipColor: scheme.primary,
              onNext: onNext,
              onSkip: onSkip,
            ),
          ],
        ),
      ),
    );
  }
}

/// The first card: the home screen's main card, with the big mascot.
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.step,
    required this.index,
    required this.count,
    required this.onNext,
    required this.onSkip,
  });

  final CoachStep step;
  final int index;
  final int count;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Palette.heroTop, Palette.heroBottom],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Progress(
              index: index,
              count: count,
              on: Palette.sun,
              off: Colors.white.withValues(alpha: .25),
              text: Colors.white,
            ),
            const SizedBox(height: 8),
            const Center(child: Mascot(size: 150)),
            const SizedBox(height: 14),
            Text(
              step.title,
              style: textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              step.body,
              style: textTheme.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: .92),
              ),
            ),
            const SizedBox(height: 16),
            _Buttons(
              last: index == count - 1,
              skipColor: Colors.white,
              onNext: onNext,
              onSkip: onSkip,
            ),
          ],
        ),
      ),
    );
  }
}

/// One short bar per step, filled up to this one, and "2 / 10".
class _Progress extends StatelessWidget {
  const _Progress({
    required this.index,
    required this.count,
    required this.on,
    required this.off,
    required this.text,
  });

  final int index;
  final int count;
  final Color on;
  final Color off;
  final Color text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: 5,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: i <= index ? on : off,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        const SizedBox(width: 6),
        Text(
          AppStrings.tourCounter(index + 1, count),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: text, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Tanıtımdan çık" and the sunny "İleri".
class _Buttons extends StatelessWidget {
  const _Buttons({
    required this.last,
    required this.skipColor,
    required this.onNext,
    required this.onSkip,
  });

  final bool last;
  final Color skipColor;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // The app's buttons are full width; these share a row.
        Flexible(
          child: TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              foregroundColor: skipColor,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(48, 48),
            ),
            child: const Text(AppStrings.tourSkip),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: onNext,
          style: FilledButton.styleFrom(
            backgroundColor: Palette.sun,
            foregroundColor: Palette.onSun,
            minimumSize: const Size(112, 48),
          ),
          child: Text(last ? AppStrings.tourDone : AppStrings.tourNext),
        ),
      ],
    );
  }
}

/// A new step's words ease in while the hole glides to its widget.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
    ),
    child: child,
  );
}
