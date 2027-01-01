import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/community.dart';
import '../../core/mascot_look.dart';
import '../../core/daily.dart';
import '../../core/scoring.dart';
import '../../core/match_share.dart';
import '../../core/share_text.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/calibration_text.dart';
import '../../widgets/count_up.dart';
import '../../widgets/math_skin.dart';
import '../../widgets/share_origin.dart';
import '../game/game_controller.dart';
import 'result_screen.dart';
import 'share_card.dart';

enum SummaryAction { newRound, home }

/// End of a daily set (share) or a free-play round (new round; it can be
/// shared too).
/// Pops with the chosen [SummaryAction].
class SummaryScreen extends StatelessWidget {
  const SummaryScreen({
    super.key,
    required this.results,
    required this.hits,
    required this.answered,
    this.dayIndex,
    this.onLeaderboard,
    this.roundLabel,
    this.ramadanDay,
    this.pastDay,
    this.tomorrow = AppStrings.comeBackTomorrow,
    this.calibrationTitle,
    this.math = false,
    this.mascot = MascotLook.philosopher,
    this.answers = const [],
    this.community,
    this.sent = false,
  });

  /// The round's answers, to look at again by tapping a square; empty (or
  /// not one per result) when they are not kept.
  final List<RoundAnswer> answers;

  /// How everyone did on the day's set; null hides the card, as does a
  /// null result.
  final Future<DayCommunity?>? community;

  /// Whether the player's own score is among [community]'s.
  final bool sent;

  /// The player's mascot on the share card.
  final MascotLook mascot;

  /// A math round: the share card's mood uses math's bands.
  final bool math;

  /// A round's name when shared ("Matematik turu"); "Serbest tur" without.
  final String? roundLabel;

  /// Shown above the calibration line when it is not the general one
  /// ("Matematik kalibrasyonu").
  final String? calibrationTitle;

  /// Opens today's leaderboard; null hides the button.
  final VoidCallback? onLeaderboard;

  /// Outcome per question, in order.
  final List<QuestionResult> results;

  /// All-time calibration counts.
  final int hits;
  final int answered;

  /// Set for the daily set: the main action becomes "Paylaş" (image card
  /// or Wordle-style text).
  final int? dayIndex;

  /// Set for Ramazan's own set: its day of Ramazan. Shown like the daily
  /// set, without its leaderboard.
  final int? ramadanDay;

  /// Set for an earlier day's set played late. Shown like the daily set,
  /// without its leaderboard; shared as played late.
  final int? pastDay;

  /// Under a set; null on the last day.
  final String? tomorrow;

  bool get _isDaily =>
      dayIndex != null || ramadanDay != null || pastDay != null;

  /// The share preview: the day's card, or the round's.
  void _openShare(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ShareSheet(
      card: ShareCardData(
        dayIndex: dayIndex,
        label: switch ((ramadanDay, pastDay)) {
          (final day?, _) => AppStrings.ramadanSetOf(day),
          (_, final day?) => AppStrings.pastShareLabel(dateOfDay(day)),
          _ => roundLabel,
        },
        math: math,
        results: results,
        hits: hits,
        answered: answered,
        mascot: mascot,
      ),
    ),
  );

  /// Green when calibrated, amber when off, neutral without enough data.
  Color _calibrationColor(ThemeData theme) {
    final colors = theme.extension<GameColors>()!;
    return switch (calibrationFeedback(hits, answered)) {
      CalibrationFeedback.good => colors.good,
      CalibrationFeedback.notEnoughData => theme.colorScheme.primary,
      _ => colors.partial,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = totalPoints(results);
    final max = results.length * maxPointsPerQuestion;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _content(context, theme, total, max)),
            const AdBannerSpace(),
          ],
        ),
      ),
    );
  }

  /// Scrolls only when the screen is too short for everything.
  Widget _content(BuildContext context, ThemeData theme, int total, int max) =>
      LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: FutureBuilder(
                future: community,
                builder: (context, snapshot) =>
                    _column(context, theme, total, max, snapshot.data),
              ),
            ),
          ),
        ),
      );

  Widget _column(
    BuildContext context,
    ThemeData theme,
    int total,
    int max,
    DayCommunity? everyone,
  ) {
    final canReview = answers.length == results.length;
    final rates = everyone?.questions;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Text(
            ramadanDay != null
                ? AppStrings.ramadanSetDone
                : pastDay != null
                ? AppStrings.pastSummary(dateOfDay(pastDay!))
                : _isDaily
                ? AppStrings.daySummary
                : AppStrings.roundSummary,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                CountUp(
                  value: total,
                  duration: const Duration(milliseconds: 1000),
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                Text(
                  ' / $max',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _TierRow(
            results: results,
            onTap: !canReview
                ? null
                : (i) {
                    // A new route loses the math round's look.
                    final look = MathSkin.of(context)?.look;
                    final review = ResultScreen.review(
                      answer: answers[i],
                      everyone: rates != null && i < rates.length
                          ? rates[i]
                          : null,
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => look == null
                            ? review
                            : MathThemed(look: look, child: review),
                      ),
                    );
                  },
          ),
          if (canReview) ...[
            const SizedBox(height: 8),
            Text(
              AppStrings.summaryReviewHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.track_changes_rounded,
                    color: _calibrationColor(theme),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (calibrationTitle != null)
                          Text(
                            calibrationTitle!,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        Text(
                          calibrationSummary(hits, answered),
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (everyone != null) ...[
            const SizedBox(height: 12),
            _CommunityCard(everyone: everyone, points: total, sent: sent),
          ],
          if (_isDaily && tomorrow != null) ...[
            const SizedBox(height: 8),
            Text(
              tomorrow!,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
          const Spacer(),
          const SizedBox(height: 16),
          if (_isDaily)
            FilledButton.icon(
              onPressed: () => _openShare(context),
              icon: const Icon(Icons.share_outlined),
              label: const Text(AppStrings.share),
            )
          else ...[
            FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(SummaryAction.newRound),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text(AppStrings.newRound),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openShare(context),
              icon: const Icon(Icons.share_outlined),
              label: const Text(AppStrings.share),
            ),
          ],
          if (_isDaily && onLeaderboard != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onLeaderboard,
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text(AppStrings.leaderboard),
            ),
          ],
          const SizedBox(height: 8),
          TextButton.icon(
            // A past day's set goes back to its calendar.
            icon: Icon(
              pastDay == null
                  ? Icons.home_rounded
                  : Icons.calendar_month_rounded,
            ),
            label: Text(
              pastDay == null ? AppStrings.backHome : AppStrings.pastDays,
            ),
            onPressed: () => Navigator.of(context).pop(SummaryAction.home),
          ),
        ],
      ),
    );
  }
}

/// "Herkes ne dedi?": how the day compares with the leaderboard's players,
/// and the question most of them missed.
class _CommunityCard extends StatelessWidget {
  const _CommunityCard({
    required this.everyone,
    required this.points,
    required this.sent,
  });

  final DayCommunity everyone;
  final int points;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final better = everyone.betterThan(points, counted: sent);
    final hardest = everyone.hardest;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.groups_rounded, color: theme.colorScheme.tertiary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.communityTitle,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (better != null)
                    Text(
                      better > 0
                          ? AppStrings.communityBetter(better)
                          : AppStrings.communityLast,
                      style: theme.textTheme.titleMedium,
                    ),
                  if (hardest != null)
                    Text(
                      AppStrings.communityHardest(
                        hardest.index + 1,
                        hardest.percent,
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  Text(
                    AppStrings.communityPlayers(everyone.players),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Coloured squares matching the share card, popping in one by one, with
/// each question's points below.
class _TierRow extends StatelessWidget {
  const _TierRow({required this.results, this.onTap});

  final List<QuestionResult> results;

  /// Opens the question of a square (0-based); null: not tappable.
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<GameColors>()!;
    // Narrower on a small phone instead of running over the edge.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, r) in results.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                children: [
                  // Later squares take longer, so they land one after another.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 350 + 150 * i),
                    curve: Interval(
                      i / (results.length + 1),
                      1,
                      curve: Curves.easeOutBack,
                    ),
                    builder: (context, t, child) =>
                        Transform.scale(scale: t, child: child),
                    child: Semantics(
                      button: onTap != null,
                      label: AppStrings.questionProgress(i + 1, results.length),
                      child: Material(
                        color: colors.forTier(r.tier),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onTap == null ? null : () => onTap!(i),
                          child: const SizedBox.square(dimension: 48),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${r.points}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Preview of the story card with two ways to share: the image (with a
/// short invitation and the link) or the Wordle-style text alone.
class ShareSheet extends StatefulWidget {
  const ShareSheet({
    super.key,
    required ShareCardData this.card,
    this.render = renderShareCard,
  }) : match = null,
       renderMatch = renderMatchShareCard;

  /// A duel's or a tournament's result.
  const ShareSheet.match({
    super.key,
    required MatchShare this.match,
    this.renderMatch = renderMatchShareCard,
  }) : card = null,
       render = renderShareCard;

  final ShareCardData? card;
  final MatchShare? match;

  /// Injectable for tests.
  final Future<Uint8List> Function(ShareCardData) render;
  final Future<Uint8List> Function(MatchShare) renderMatch;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  late final Future<Uint8List> _png = switch (widget.match) {
    final match? => widget.renderMatch(match),
    null => widget.render(widget.card!),
  };

  /// Goes with the image, so it repeats nothing the image shows.
  String get _caption => switch (widget.match) {
    final match? => matchShareCaption(match),
    null => shareCaption(
      dayIndex: widget.card!.dayIndex,
      math: widget.card!.math,
    ),
  };

  String get _text => switch (widget.match) {
    final match? => matchShareText(match),
    null => shareText(
      dayIndex: widget.card!.dayIndex,
      label: widget.card!.label,
      results: widget.card!.results,
    ),
  };

  String get _fileName {
    if (widget.match case final match?) return match.fileName;
    final day = widget.card!.dayIndex;
    if (day == null) return AppStrings.shareRoundFileName;
    final d = dateOfDay(day);
    String two(int n) => n.toString().padLeft(2, '0');
    return 'kabaca-${d.year}-${two(d.month)}-${two(d.day)}.png';
  }

  Future<void> _share(Uint8List? png) async {
    final navigator = Navigator.of(context);
    await SharePlus.instance.share(
      ShareParams(
        text: png == null ? _text : _caption,
        subject: AppStrings.shareSubject,
        sharePositionOrigin: shareOrigin(context),
        files: png == null
            ? null
            : [XFile.fromData(png, mimeType: 'image/png', name: _fileName)],
      ),
    );
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.5;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: FutureBuilder(
          future: _png,
          builder: (context, snapshot) {
            final png = snapshot.data;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: height,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: shareCardSize.aspectRatio,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: png == null
                            ? ColoredBox(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                child: snapshot.hasError
                                    ? null
                                    : const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                              )
                            : Image.memory(png, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: png == null ? null : () => _share(png),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text(AppStrings.shareImage),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _share(null),
                  icon: const Icon(Icons.notes_rounded),
                  label: const Text(AppStrings.shareTextOnly),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
