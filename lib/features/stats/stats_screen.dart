import 'package:flutter/material.dart';

import '../../core/achievements.dart';
import '../../core/daily.dart';
import '../../core/rewards.dart';
import '../../core/number_format.dart';
import '../../core/scoring.dart';
import '../../core/stats.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../../data/question_repository.dart';
import '../../data/stats_store.dart';
import '../../widgets/calibration_text.dart';
import '../../widgets/stat_tile.dart';
import '../achievements/achievements_screen.dart';
import '../awards/year_awards_screen.dart';
import '../history/history_screen.dart';
import 'calibration_chart.dart';

/// Daily totals, calibration over time, miss direction and per-category
/// hit rates. Everything comes from [StatsStore]; nothing leaves the device.
class StatsScreen extends StatelessWidget {
  const StatsScreen({
    super.key,
    required this.stats,
    required this.today,
    this.repository,
    this.mascotDesigned = false,
    this.leaderboard,
  });

  final StatsStore stats;
  final int today;

  /// For the questions in "Cevapların"; null leaves the entry out.
  final QuestionRepository? repository;

  /// For the mascot's badge.
  final bool mascotDesigned;

  /// For the "Yılın Enleri" medals; null leaves them out.
  final LeaderboardStore? leaderboard;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.stats)),
      body: SafeArea(
        child: stats.answered == 0 && stats.mathAnswered == 0
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    AppStrings.statsEmpty,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  _links(context),
                  const SizedBox(height: 16),
                  if (leaderboard case final store? when store.isAvailable) ...[
                    OwnAwardsCard(store: store),
                    const SizedBox(height: 16),
                  ],
                  if (stats.answered > 0) ...[
                    _Section(
                      child: _DailySection(stats: stats, today: today),
                    ),
                    const SizedBox(height: 16),
                    _Section(child: _CalibrationSection(stats: stats)),
                  ],
                  if (stats.answerLog.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _Section(child: _CategorySection(log: stats.answerLog)),
                  ],
                  if (stats.mathAnswered > 0) ...[
                    const SizedBox(height: 16),
                    _Section(child: _MathSection(stats: stats)),
                  ],
                ],
              ),
      ),
    );
  }

  /// The badges and the answers given so far.
  Widget _links(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final repository = this.repository;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium_rounded),
            title: const Text(AppStrings.badges),
            subtitle: Text(
              AppStrings.badgesCount(
                stats.earnedBadges.length,
                achievements.length,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => open(
              AchievementsScreen(
                record: stats.playerRecord(mascotDesigned: mascotDesigned),
                earned: stats.earnedBadges,
                leaderboard: leaderboard,
              ),
            ),
          ),
          if (repository != null)
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: const Text(AppStrings.history),
              subtitle: const Text(AppStrings.historyHint),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () =>
                  open(HistoryScreen(stats: stats, repository: repository)),
            ),
        ],
      ),
    );
  }
}

/// Math mode's own calibration (kept apart from the general one).
class _MathSection extends StatelessWidget {
  const _MathSection({required this.stats});

  final StatsStore stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.mathCalibration, style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          calibrationSummary(stats.mathHits, stats.mathAnswered),
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 4),
        Text(
          AppStrings.mathAnsweredLine(stats.mathAnswered, stats.mathHits),
          style: textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

class _DailySection extends StatelessWidget {
  const _DailySection({required this.stats, required this.today});

  final StatsStore stats;
  final int today;

  @override
  Widget build(BuildContext context) {
    final days = stats.completedDays;
    final summary = dailyScoreSummary([
      for (final d in days) totalPoints(stats.dailyResults(d)),
    ]);
    String orDash(int? v) => v == null ? AppStrings.noValue : '$v';
    final colors = Theme.of(context).extension<GameColors>()!;
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Row(
          children: [
            StatTile(
              icon: Icons.calendar_month_rounded,
              color: primary,
              label: AppStrings.gamesPlayed,
              value: '${summary.days}',
            ),
            StatTile(
              icon: Icons.local_fire_department_rounded,
              color: colors.streak,
              label: AppStrings.streak,
              value: AppStrings.streakDays(stats.streak(today)),
            ),
            StatTile(
              icon: Icons.whatshot_rounded,
              color: colors.streak,
              label: AppStrings.longestStreak,
              value: AppStrings.streakDays(longestStreak(stats.streakDays)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            StatTile(
              icon: Icons.functions_rounded,
              color: primary,
              label: AppStrings.averageScore,
              value: orDash(summary.average),
            ),
            StatTile(
              icon: Icons.emoji_events_rounded,
              color: colors.partial,
              label: AppStrings.bestDay,
              value: orDash(summary.best),
            ),
            StatTile(
              icon: Icons.quiz_rounded,
              color: primary,
              label: AppStrings.answeredCount,
              value: formatNumber(stats.answered),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ShieldLine(shield: stats.streakShield(today)),
      ],
    );
  }
}

/// Where the running streak's shield stands.
class _ShieldLine extends StatelessWidget {
  const _ShieldLine({required this.shield});

  final StreakShield shield;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = shield.earned && !shield.used;
    return Row(
      children: [
        Icon(
          ready ? Icons.shield_rounded : Icons.shield_outlined,
          color: ready
              ? theme.extension<GameColors>()!.good
              : theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            shield.used
                ? AppStrings.shieldSpent
                : ready
                ? AppStrings.shieldReady
                : AppStrings.shieldIn(shieldStreakDays - shield.played),
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _CalibrationSection extends StatelessWidget {
  const _CalibrationSection({required this.stats});

  final StatsStore stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final log = stats.answerLog;
    final rates = hitRateBlocks(log);
    final misses = log.where((r) => r.outcome != Outcome.hit).length;
    final bias = switch (missBias(log)) {
      Outcome.tooHigh => AppStrings.missBiasHigh,
      Outcome.tooLow => AppStrings.missBiasLow,
      _ => AppStrings.missBiasNone,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.calibration, style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          calibrationSummary(stats.hits, stats.answered),
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        if (rates.isEmpty)
          Text(
            AppStrings.calibrationChartEmpty(calibrationBlockSize),
            style: textTheme.bodySmall,
          )
        else ...[
          CalibrationChart(rates: rates),
          const SizedBox(height: 8),
          Text(
            AppStrings.calibrationChartCaption(calibrationBlockSize),
            style: textTheme.bodySmall,
          ),
        ],
        if (misses >= minMissesForBias) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.swap_vert_rounded,
                color: Theme.of(context).colorScheme.tertiary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(bias, style: textTheme.bodyMedium)),
            ],
          ),
        ],
      ],
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.log});

  final List<AnswerRecord> log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.byCategory, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final MapEntry(key: category, value: tally) in tallyByCategory(
          log,
        ).entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      category.icon,
                      size: 20,
                      color: category.color(theme.brightness),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        categoryName(category),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      AppStrings.categoryTally(
                        formatPercent(tally.hits / tally.answered),
                        tally.answered,
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: tally.hits / tally.answered,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                  color: category.color(theme.brightness),
                  backgroundColor: category
                      .color(theme.brightness)
                      .withValues(alpha: .15),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
