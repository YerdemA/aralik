import 'package:flutter/material.dart';

import '../../core/achievements.dart';
import '../../core/mascot_look.dart';
import '../../core/mascot_parts.dart';
import '../../core/strings.dart';
import '../../core/season.dart';
import '../../core/season_look.dart';
import '../../widgets/mascot_portrait.dart';
import '../../widgets/season_tag.dart';
import '../../core/theme.dart';

/// "Rozetler": every badge by group, earned ones in colour, the others
/// with how far the player is.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({
    super.key,
    required this.record,
    required this.earned,
  });

  final PlayerRecord record;
  final Set<String> earned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The event's own come first while it is on, last the rest of the year.
    final inSeason = SeasonLook.from(context) != SeasonLook.classic;
    final groups = [
      if (inSeason) AchievementGroup.event,
      for (final g in AchievementGroup.values)
        if (!inSeason || g != AchievementGroup.event) g,
    ];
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
            for (final group in groups) ...[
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
                if (achievement.season != Season.none) ...[
                  const SizedBox(height: 4),
                  SeasonTag(season: achievement.season),
                ],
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

/// The most badges, and the most parts, named in the sheet; the rest are
/// counted.
const _namedInSheet = 4;

enum _SheetChoice { badges, mascot }

/// How something was won and, for an event's, which event.
Widget _told(String condition, Season season) => season == Season.none
    ? Text(condition)
    : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(condition),
          const SizedBox(height: 4),
          SeasonTag(season: season),
        ],
      );

/// Badges just earned and mascot parts just opened, on a sheet over the
/// home screen. The parts are shown on the player's own [look].
Future<void> showNewAchievements(
  BuildContext context,
  List<Achievement> fresh, {
  List<MascotPart> parts = const [],
  MascotLook look = MascotLook.philosopher,
  required VoidCallback onSeeAll,
  VoidCallback? onWear,
}) async {
  final choice = await showModalBottomSheet<_SheetChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      final moreBadges = fresh.length - _namedInSheet;
      final moreParts = parts.length - _namedInSheet;
      Widget title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
      );
      Widget more(String text) => Text(
        text,
        style: theme.textTheme.bodyMedium,
        textAlign: TextAlign.center,
      );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fresh.isNotEmpty) title(AppStrings.badgesNew(fresh.length)),
              for (final a in fresh.take(_namedInSheet))
                ListTile(
                  leading: AchievementMedal(achievement: a, earned: true),
                  title: Text(a.title),
                  subtitle: _told(a.description, a.season),
                ),
              if (moreBadges > 0) more(AppStrings.badgesMore(moreBadges)),
              if (fresh.isNotEmpty && parts.isNotEmpty)
                const SizedBox(height: 20),
              if (parts.isNotEmpty) title(AppStrings.partsNew(parts.length)),
              for (final p in parts.take(_namedInSheet))
                ListTile(
                  leading: MascotPortrait(
                    look: p.wornBy(look),
                    size: 56,
                    frame: MascotFrame.bust,
                  ),
                  title: Text(
                    '${AppStrings.mascotFeatureTitle(p.feature)}: ${p.name}',
                  ),
                  subtitle: _told(p.condition, p.season),
                ),
              if (moreParts > 0) more(AppStrings.partsMore(moreParts)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(AppStrings.badgesClose),
              ),
              if (parts.isNotEmpty && onWear != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_SheetChoice.mascot),
                  child: const Text(AppStrings.partsWear),
                ),
              ],
              if (fresh.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_SheetChoice.badges),
                  child: const Text(AppStrings.badgesSeeAll),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
  if (!context.mounted) return;
  switch (choice) {
    case _SheetChoice.badges:
      onSeeAll();
    case _SheetChoice.mascot:
      onWear?.call();
    case null:
      break;
  }
}
