import 'package:flutter/material.dart';

import '../../core/math/math_terms.dart';
import '../../core/number_format.dart';
import '../../core/question_timer.dart';
import '../../core/scoring.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/question.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/math_art.dart';
import '../../widgets/math_skin.dart';
import '../../widgets/number_pad.dart';
import 'game_controller.dart';

// The answer input shared by the round screen and the duel: question card,
// countdown, guess pad and width slider.

/// "12 sn" with a ring that empties; turns to the error colour near the end.
class Countdown extends StatelessWidget {
  const Countdown({super.key, required this.left, required this.limit});

  final Duration left;
  final Duration limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final urgent = left <= timeWarning;
    final color = urgent ? scheme.error : scheme.primary;
    final seconds = secondsShown(left);
    final skin = MathSkin.of(context);
    if (skin != null) {
      return Semantics(
        label: AppStrings.secondsLeft(seconds),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MathClockFace(
              skin: skin,
              left: left.inMilliseconds / limit.inMilliseconds,
              color: urgent ? scheme.error : skin.accent,
            ),
            const SizedBox(width: 8),
            Text(
              AppStrings.secondsLeft(seconds),
              style: skin.style(18, color: urgent ? scheme.error : null),
            ),
          ],
        ),
      );
    }
    return Semantics(
      label: AppStrings.secondsLeft(seconds),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 18,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: left.inMilliseconds / limit.inMilliseconds),
                duration: const Duration(milliseconds: 200),
                builder: (context, value, _) => CircularProgressIndicator(
                  value: value,
                  strokeWidth: 3,
                  color: color,
                  backgroundColor: color.withValues(alpha: .2),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              AppStrings.secondsLeft(seconds),
              style: theme.textTheme.titleMedium?.copyWith(
                color: urgent ? scheme.error : scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.question,
    this.compact = false,
    this.bounded = true,
  });

  final Question question;

  /// In duels and tournaments: the input below is laid out for that.
  final bool compact;

  /// False where the whole page scrolls (a revealed answer): the card
  /// grows to its text.
  final bool bounded;

  /// What the rest of the screen needs at the least (the bar, the padding
  /// and the input with the smallest keys), in dp: a taller card scrolls.
  static const double _inputReserve = 500;
  static const double _compactInputReserve = 540;

  /// Never shorter than this, on the smallest screens too.
  static const double _minHeight = 180;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final math = question.category == QuestionCategory.math;
    final terms = math ? mathTermsOf(question.text) : const <MathTerm>[];
    final maxHeight = math && bounded
        ? (MediaQuery.sizeOf(context).height -
                  MediaQuery.paddingOf(context).vertical -
                  (compact ? _compactInputReserve : _inputReserve))
              .clamp(_minHeight, double.infinity)
        : double.infinity;
    final skin = MathSkin.of(context);
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (skin == null)
            CategoryChip(category: question.category)
          else
            Text(
              categoryName(question.category),
              style: skin.style(16, color: skin.second),
            ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              question.text,
              key: ValueKey(question.id),
              // Explained terms take room: the question a size smaller.
              style: terms.isEmpty
                  ? theme.textTheme.headlineSmall
                  : theme.textTheme.titleLarge,
            ),
          ),
          if (terms.isNotEmpty)
            _MathTerms(key: ValueKey('terms:${question.id}'), terms),
        ],
      ),
    );
    final card = Card(
      child: maxHeight.isFinite
          ? ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: _Scrolling(child: content),
            )
          : content,
    );
    return skin == null ? card : MathMargin(skin: skin, child: card);
  }
}

/// [child] scrolling, with its scrollbar always shown: the end of a long
/// question is down there.
class _Scrolling extends StatefulWidget {
  const _Scrolling({required this.child});

  final Widget child;

  @override
  State<_Scrolling> createState() => _ScrollingState();
}

class _ScrollingState extends State<_Scrolling> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _controller,
    thumbVisibility: true,
    child: SingleChildScrollView(
      controller: _controller,
      primary: false,
      child: widget.child,
    ),
  );
}

/// What the terms of a math question mean ("Yarı ömür: …"), small, under
/// the text.
class _MathTerms extends StatelessWidget {
  const _MathTerms(this.terms, {super.key});

  final List<MathTerm> terms;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.3,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in terms)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${t.term}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: t.meaning),
                  ],
                ),
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

/// Rounded frame for the big number; lights up once there is a value.
class _Display extends StatelessWidget {
  const _Display({
    required this.active,
    required this.child,
    this.compact = false,
    this.framed = true,
  });

  final bool active;
  final Widget child;
  final bool compact;

  /// False for the interval in math mode, which stands on its ruler.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final skin = MathSkin.of(context);
    if (skin != null && !framed) return child;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 8 : 14),
      decoration:
          skin?.display(active: active) ??
          BoxDecoration(
            color: active
                ? Theme.of(context).cardTheme.color
                : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: active ? scheme.primary : Colors.transparent,
              width: 2,
            ),
          ),
      child: child,
    );
  }
}

String _formatGuess(GameController game, int value) =>
    game.isYear ? formatYear(value) : formatNumber(value);

/// Everything in [GuessStep] but the pad, in dp (label, display, gaps,
/// button), with a little to spare.
const double _guessOthers = 196;

/// The same in the compact form.
const double _compactGuessOthers = 180;

/// Keys of the compact pad are at most this tall, and at least 42: with
/// the 3 dp gap on each side still a 48 dp target.
const double _compactKeyHeight = 52;
const double _compactMinKeyHeight = 42;

class GuessStep extends StatelessWidget {
  const GuessStep({
    super.key,
    required this.game,
    this.padKey,
    this.compact = false,
    this.above,
    this.aboveHeight = 0,
  });

  final GameController game;

  /// Duels and tournaments (2026-11-16): a smaller display and a tighter
  /// pad, close together, leaving room above for the quick reactions.
  final bool compact;

  /// Right above the input, [aboveHeight] tall (the quick reactions).
  final Widget? above;
  final double aboveHeight;

  /// Marks the number pad for the first-question tour.
  final GlobalKey? padKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final guess = game.guess;
    final unit = game.question.unit;
    // A long question above (and the duel's two-line bar) leaves less
    // room: the keys get shorter instead of the button falling off.
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          ?above,
          Text(
            AppStrings.yourGuess,
            style: theme.textTheme.labelLarge,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: compact ? 6 : 8),
          _Display(
            active: guess != null,
            compact: compact,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                guess == null
                    ? AppStrings.typeYourGuess
                    : [
                        _formatGuess(game, guess),
                        if (unit.isNotEmpty) unit,
                      ].join(' '),
                style: guess == null
                    ? (compact
                              ? theme.textTheme.headlineSmall
                              : theme.textTheme.headlineMedium)
                          ?.copyWith(
                            color: theme.colorScheme.outline,
                            height: 1.6,
                          )
                    : compact
                    ? theme.textTheme.displaySmall
                    : theme.textTheme.displayMedium,
              ),
            ),
          ),
          if (compact) const SizedBox(height: 10) else const Spacer(),
          NumberPad(
            key: padKey,
            showTripleZero: !game.isYear && !game.isPercent,
            onDigits: game.type,
            onBackspace: game.backspace,
            onClear: game.clear,
            gap: compact ? 3 : 4,
            keyHeight: NumberPad.keyHeightFor(
              box.maxHeight,
              others:
                  (compact ? _compactGuessOthers : _guessOthers) + aboveHeight,
              max: compact ? _compactKeyHeight : NumberPad.fullKeyHeight,
              min: compact ? _compactMinKeyHeight : NumberPad.minKeyHeight,
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          FilledButton.icon(
            onPressed: game.canConfirmGuess ? game.confirmGuess : null,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text(AppStrings.next),
          ),
        ],
      ),
    );
  }
}

/// Everything in [WidthStep] but the ruler, in dp, with a little to spare.
const double _widthOthers = 380;

class WidthStep extends StatelessWidget {
  const WidthStep({
    super.key,
    required this.game,
    required this.onLock,
    this.rangeKey,
    this.lockKey,
    this.compact = false,
    this.above,
  });

  /// Right above the interval (the quick reactions).
  final Widget? above;

  final GameController game;
  final VoidCallback onLock;

  /// Duels and tournaments: smaller gaps and display (see [GuessStep]).
  final bool compact;

  /// Mark the interval and the lock button for the first-question tour.
  final GlobalKey? rangeKey;
  final GlobalKey? lockKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bounds = game.interval;
    final range = formatRange(
      bounds.low,
      bounds.high,
      unit: game.question.unit,
      isYear: game.isYear,
    );
    final skin = MathSkin.of(context);
    // Math mode draws the interval on a ruler, where there is room: a long
    // question or large text leaves it out.
    return LayoutBuilder(
      builder: (context, box) {
        final needed =
            MediaQuery.textScalerOf(context).scale(_widthOthers) +
            MathRuler.height;
        return _column(
          context,
          theme,
          range,
          skin != null && box.maxHeight >= needed ? skin : null,
        );
      },
    );
  }

  Widget _column(
    BuildContext context,
    ThemeData theme,
    String range,
    MathSkin? ruler,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: game.editGuess,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              textStyle: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 24),
            label: Text(
              '${AppStrings.editGuess}: ${_formatGuess(game, game.guess!)}',
            ),
          ),
        ),
        const Spacer(),
        ?above,
        Text(
          AppStrings.intervalLabel,
          style: theme.textTheme.labelLarge,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: compact ? 6 : 8),
        _Display(
          active: true,
          compact: compact,
          framed: false,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              range,
              style: compact
                  ? theme.textTheme.displaySmall
                  : theme.textTheme.displayMedium,
            ),
          ),
        ),
        if (ruler != null) ...[
          const SizedBox(height: 8),
          MathRuler(
            skin: ruler,
            guess: game.guess!,
            low: game.interval.low,
            high: game.interval.high,
            widest: game.widestInterval,
          ),
        ],
        SizedBox(height: compact ? 8 : 14),
        Center(child: _PotentialPill(points: game.potentialPoints)),
        const Spacer(),
        // The tour lights up the slider with its labels.
        Column(
          key: rangeKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Slider(
              value: game.width,
              onChanged: game.setWidth,
              semanticFormatterCallback: (_) => range,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(AppStrings.narrower, style: theme.textTheme.labelMedium),
                  Text(AppStrings.wider, style: theme.textTheme.labelMedium),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 12 : 24),
        FilledButton.icon(
          key: lockKey,
          onPressed: onLock,
          icon: const Icon(Icons.lock_outline),
          label: const Text(AppStrings.lock),
        ),
      ],
    );
  }
}

/// "İsabet edersen 85 puan", tinted like the result square it would earn.
class _PotentialPill extends StatelessWidget {
  const _PotentialPill({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.extension<GameColors>()!.forTier(
      ResultTier.of(points: points, hit: true),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, size: 20, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              AppStrings.potentialPoints(points),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
