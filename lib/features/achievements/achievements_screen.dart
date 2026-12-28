import 'package:flutter/material.dart';

import '../../core/achievements.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../awards/year_awards_screen.dart';

/// "Rozetler": every badge by group, earned ones in colour, the others
/// with how far the player is.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({
    super.key,
    required this.record,
    required this.earned,
    this.leaderboard,
  });

  final PlayerRecord record;
  final Set<String> earned;

  /// For the "Yılın Enleri" medals; null leaves them out.
  final LeaderboardStore? leaderboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final have = achievements.where((a) => earned.contains(a.id)).length;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.badges)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              AppStrings.badgesCount(have, achievements.length),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: have / achievements.length,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
            if (leaderboard case final store? when store.isAvailable) ...[
              const SizedBox(height: 16),
              OwnAwardsCard(store: store),
            ],
            for (final group in AchievementGroup.values) ...[
              const SizedBox(height: 24),
              Text(group.title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              for (final a in achievements)
                if (a.group == group)
                  _AchievementRow(
                    achievement: a,
                    earned: earned.contains(a.id),
                    value: a.valueOf(record),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow({
    required this.achievement,
    required this.earned,
    required this.value,
  });

  final Achievement achievement;
  final bool earned;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // Reached but not given yet (earned on the way back home): full.
    final shown = value.clamp(0, achievement.goal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          AchievementMedal(achievement: achievement, earned: earned),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(achievement.title, style: theme.textTheme.titleSmall),
                Text(
                  achievement.description,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                if (!earned && achievement.goal > 1) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: shown / achievement.goal,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        AppStrings.badgeProgress(shown, achievement.goal),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (earned) ...[
            const SizedBox(width: 8),
            Icon(
              Icons.check_circle_rounded,
              color: theme.extension<GameColors>()!.good,
              semanticLabel: AppStrings.badgeEarned,
            ),
          ],
        ],
      ),
    );
  }
}

/// A badge's round medal: gold when earned, grey before.
class AchievementMedal extends StatelessWidget {
  const AchievementMedal({
    super.key,
    required this.achievement,
    required this.earned,
    this.size = 48,
  });

  final Achievement achievement;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: earned ? Palette.sun : scheme.surfaceContainerHighest,
      ),
      child: Icon(
        achievement.icon,
        size: size * .55,
        color: earned ? Palette.heroBottom : scheme.outline,
      ),
    );
  }
}

/// The most badges named in the sheet; the rest are counted.
const _namedInSheet = 4;

/// Badges just earned, on a sheet over the home screen.
Future<void> showNewAchievements(
  BuildContext context,
  List<Achievement> fresh, {
  required VoidCallback onSeeAll,
}) async {
  final seeAll = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      final more = fresh.length - _namedInSheet;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.badgesNew(fresh.length),
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              for (final a in fresh.take(_namedInSheet))
                ListTile(
                  leading: AchievementMedal(achievement: a, earned: true),
                  title: Text(a.title),
                  subtitle: Text(a.description),
                ),
              if (more > 0)
                Text(
                  AppStrings.badgesMore(more),
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppStrings.badgesClose),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(AppStrings.badgesSeeAll),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (seeAll == true && context.mounted) onSeeAll();
}
