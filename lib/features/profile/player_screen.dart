import 'package:flutter/material.dart';

import '../../core/achievements.dart';
import '../../core/number_format.dart';
import '../../core/player_profile.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../../data/moderation.dart';
import '../../widgets/mascot_portrait.dart';
import '../../widgets/player_actions.dart';
import '../../widgets/stat_tile.dart';
import '../achievements/achievements_screen.dart';
import '../awards/year_awards_screen.dart';

/// Opens the profile of the player called [name] on a board. A blocked
/// player's stays closed: there, only unblocking is offered.
void openPlayer(BuildContext context, LeaderboardStore store, String name) {
  if (name.isEmpty) return;
  if (Moderation.instance.isBlocked(name)) {
    showPlayerActions(context, name: name, place: ReportPlace.board);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(store: store, name: name),
    ),
  );
}

/// Another player's profile: mascot, "Yılın Enleri" medals, statistics and
/// badges, or only the mascot when they hide it.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.store, required this.name});

  final LeaderboardStore store;
  final String name;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  PlayerProfile? _profile;
  LeaderboardFailure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.store.fetchProfile(widget.name);
      if (mounted) setState(() => _profile = profile);
    } on LeaderboardException catch (e) {
      if (mounted) setState(() => _failure = e.failure);
    }
  }

  void _retry() {
    setState(() => _failure = null);
    _load();
  }

  /// Report or block; a player just blocked is not looked at any longer.
  Future<void> _actions() async {
    await showPlayerActions(
      context,
      name: widget.name,
      place: ReportPlace.board,
    );
    if (mounted && Moderation.instance.isBlocked(widget.name)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(AppStrings.playerProfile),
      actions: [
        IconButton(
          onPressed: _actions,
          tooltip: AppStrings.profileMore,
          icon: const Icon(Icons.more_vert_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: switch ((_profile, _failure)) {
        (final profile?, _) => _Profile(profile),
        (_, final failure?) => _Failed(failure, onRetry: _retry),
        _ => const Center(child: CircularProgressIndicator()),
      },
    ),
  );
}

class _Failed extends StatelessWidget {
  const _Failed(this.failure, {required this.onRetry});

  final LeaderboardFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final gone = failure == LeaderboardFailure.playerGone;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(gone ? AppStrings.profileGone : AppStrings.profileLoadError),
          if (!gone) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text(AppStrings.retry),
            ),
          ],
        ],
      ),
    );
  }
}

class _Profile extends StatelessWidget {
  const _Profile(this.profile);

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final stats = profile.stats, badges = profile.badges;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _Player(profile),
        if (!profile.hidden) ...[
          if (profile.medals.isNotEmpty)
            _Section(
              icon: Icons.military_tech_rounded,
              title: AppStrings.awards,
              child: AwardMedals(profile.medals),
            ),
          if (stats != null)
            _Section(
              icon: Icons.bar_chart_rounded,
              title: AppStrings.stats,
              child: ProfileStatTiles(stats, dayFirsts: profile.dayFirsts),
            ),
          if (badges != null)
            _Section(
              icon: Icons.workspace_premium_rounded,
              title: AppStrings.badges,
              child: badges.isEmpty
                  ? const Text(
                      AppStrings.profileNoBadges,
                      textAlign: TextAlign.center,
                    )
                  : BadgeMedals(badges),
            ),
        ],
      ],
    );
  }
}

/// The mascot, the name and, when that is all there is, why.
class _Player extends StatelessWidget {
  const _Player(this.profile);

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final (icon, note) = profile.hidden
        ? (Icons.lock_rounded, AppStrings.profileHidden)
        : profile.stats == null
        ? (Icons.hourglass_empty_rounded, AppStrings.profileNotShared)
        : (null, null);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          children: [
            ClipOval(
              child: ColoredBox(
                color: theme.colorScheme.primary.withValues(alpha: .14),
                child: MascotPortrait(
                  look: profile.look,
                  size: 140,
                  frame: MascotFrame.bust,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              profile.nickname,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: muted),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      note,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

/// The numbers of a profile, for the player's own one as well: a player sees
/// there all that others do.
class ProfileStatTiles extends StatelessWidget {
  const ProfileStatTiles(this.stats, {super.key, required this.dayFirsts});

  final ProfileStats stats;
  final int dayFirsts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<GameColors>()!;
    final s = stats;
    String ofDays(int points) =>
        s.days == 0 ? AppStrings.noValue : formatNumber(points);
    final rate = s.hitRate;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatTile(
              icon: Icons.calendar_month_rounded,
              label: AppStrings.gamesPlayed,
              value: formatNumber(s.days),
            ),
            StatTile(
              icon: Icons.whatshot_rounded,
              color: colors.streak,
              label: AppStrings.longestStreak,
              value: AppStrings.streakDays(s.longestStreak),
            ),
            StatTile(
              icon: Icons.looks_one_rounded,
              color: colors.partial,
              label: AppStrings.dayFirsts,
              value: formatNumber(dayFirsts),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatTile(
              icon: Icons.functions_rounded,
              label: AppStrings.averageScore,
              value: ofDays(s.average),
            ),
            StatTile(
              icon: Icons.emoji_events_rounded,
              color: colors.partial,
              label: AppStrings.bestDay,
              value: ofDays(s.best),
            ),
            StatTile(
              icon: Icons.gps_fixed_rounded,
              label: AppStrings.hitRate,
              value: rate == null
                  ? AppStrings.noValue
                  : AppStrings.percent(rate),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatTile(
              icon: Icons.sports_kabaddi_rounded,
              label: AppStrings.duelsPlayed,
              value: formatNumber(s.duels),
            ),
            StatTile(
              icon: Icons.thumb_up_alt_rounded,
              label: AppStrings.duelsWon,
              value: formatNumber(s.duelsWon),
            ),
            StatTile(
              icon: Icons.groups_rounded,
              color: colors.partial,
              label: AppStrings.tournamentsWon,
              value: formatNumber(s.tournamentsWon),
            ),
          ],
        ),
      ],
    );
  }
}

/// Tells a player who joined earlier that others can open their profile
/// now, with the choice to hide it. Only an answer counts: closed without
/// one it comes again on the next launch, and nothing is sent until then.
Future<void> showProfileNotice(
  BuildContext context,
  LeaderboardStore store,
) async {
  final hide = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(AppStrings.profileNoticeTitle, style: text.titleLarge),
              const SizedBox(height: 8),
              Text(AppStrings.profileNoticeBody, style: text.bodyMedium),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppStrings.profileNoticeOk),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(AppStrings.profileHide),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (hide != null) await store.answerProfileNotice(hide: hide);
}

/// Badges earned, the latest first, each with its name. [badges] is in the
/// order they were earned.
class BadgeMedals extends StatelessWidget {
  const BadgeMedals(this.badges, {super.key});

  final List<Achievement> badges;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    runSpacing: 12, // no spacing: three fit beside each other
    children: [
      for (final a in badges.reversed)
        SizedBox(
          width: 98,
          child: Column(
            children: [
              AchievementMedal(achievement: a, earned: true),
              const SizedBox(height: 4),
              Text(
                a.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),
    ],
  );
}
