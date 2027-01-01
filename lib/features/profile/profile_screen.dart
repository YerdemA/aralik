import 'package:flutter/material.dart';

import '../../core/achievements.dart';
import '../../core/mascot_parts.dart';
import '../../core/number_format.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../../data/settings_store.dart';
import '../../data/stats_store.dart';
import '../../widgets/mascot_portrait.dart';
import '../../widgets/stat_tile.dart';
import '../achievements/achievements_screen.dart';
import '../awards/year_awards_screen.dart';
import '../settings/mascot_screen.dart';
import '../settings/user_name_sheet.dart';
import '../stats/stats_screen.dart';
import 'player_screen.dart';

/// "Profilin": who the player is in Kabaca. The mascot and the one name,
/// each changed from here, the "Yılın Enleri" medals, the badges and the
/// numbers [StatsScreen] does not have. With that screen the player sees all
/// that others see on [PlayerScreen].
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.stats,
    this.leaderboard,
  });

  final SettingsStore settings;
  final StatsStore stats;

  /// A name change goes there too while joined, and the medals come from
  /// it. Null when there is no server.
  final LeaderboardStore? leaderboard;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(AppStrings.profile)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([settings, stats]),
            builder: (context, _) => _PlayerCard(
              settings: settings,
              stats: stats,
              leaderboard: leaderboard,
            ),
          ),
          if (leaderboard case final store? when store.isAvailable) ...[
            const SizedBox(height: 16),
            OwnAwardsCard(store: store),
          ],
          const SizedBox(height: 16),
          _StatsCard(stats: stats, leaderboard: leaderboard),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: Listenable.merge([stats, settings]),
            builder: (context, _) =>
                _BadgesCard(stats: stats, settings: settings),
          ),
        ],
      ),
    ),
  );
}

/// "Profilimi gizle", for a player on the leaderboard: nobody else has a
/// profile others can open.
class _HideSwitch extends StatefulWidget {
  const _HideSwitch({required this.store});

  final LeaderboardStore store;

  @override
  State<_HideSwitch> createState() => _HideSwitchState();
}

class _HideSwitchState extends State<_HideSwitch> {
  bool _busy = false;

  Future<void> _set(bool hidden) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await widget.store.setProfileHidden(hidden);
    } on LeaderboardException {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.profileHideFailed)),
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => !widget.store.joined
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: .1),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                secondary: Icon(
                  widget.store.profileHidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                ),
                title: const Text(AppStrings.profileHide),
                subtitle: const Text(AppStrings.profileHideHint),
                value: widget.store.profileHidden,
                onChanged: _busy ? null : _set,
              ),
            ),
          ),
  );
}

/// The mascot, the name, and a button to change each.
class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.settings,
    required this.stats,
    required this.leaderboard,
  });

  final SettingsStore settings;
  final StatsStore stats;
  final LeaderboardStore? leaderboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = settings.userName;
    final nextName = settings.nextNameChange();
    final nextMascot = settings.nextMascotChange();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          children: [
            ClipOval(
              child: ColoredBox(
                color: theme.colorScheme.primary.withValues(alpha: .14),
                child: MascotPortrait(
                  look: settings.mascot,
                  size: 140,
                  frame: MascotFrame.bust,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              name ?? AppStrings.userNameUnset,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: name == null ? theme.colorScheme.onSurfaceVariant : null,
              ),
            ),
            const SizedBox(height: 16),
            _ChangeTile(
              icon: Icons.badge_rounded,
              title: name == null
                  ? AppStrings.duelPickName
                  : AppStrings.changeName,
              subtitle: nextName == null
                  ? null
                  : AppStrings.userNameNextChange(nextName),
              onTap: () => showUserNameSheet(context, settings, leaderboard),
            ),
            const SizedBox(height: 8),
            _ChangeTile(
              icon: Icons.face_retouching_natural_rounded,
              title: AppStrings.mascotEdit,
              subtitle: nextMascot == null
                  ? AppStrings.partsCount(
                      stats.unlockedParts.length,
                      mascotParts.length,
                    )
                  : AppStrings.mascotNextChange(nextMascot),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MascotScreen(
                    settings: settings,
                    stats: stats,
                    leaderboard: leaderboard,
                  ),
                ),
              ),
            ),
            if (leaderboard case final store? when store.isAvailable)
              _HideSwitch(store: store),
          ],
        ),
      ),
    );
  }
}

class _ChangeTile extends StatelessWidget {
  const _ChangeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;

  /// For one, when it may change again.
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.primary.withValues(alpha: .1),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

/// The numbers others see on this player's profile that [StatsScreen] does
/// not show. The days finished first come from the server, the rest from
/// this phone.
class _StatsCard extends StatefulWidget {
  const _StatsCard({required this.stats, required this.leaderboard});

  final StatsStore stats;
  final LeaderboardStore? leaderboard;

  @override
  State<_StatsCard> createState() => _StatsCardState();
}

class _StatsCardState extends State<_StatsCard> {
  @override
  void initState() {
    super.initState();
    // Offline: the number known already stays.
    widget.leaderboard?.refreshFirsts().ignore();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        const ListTile(
          leading: Icon(Icons.bar_chart_rounded),
          title: Text(AppStrings.stats),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.stats, widget.leaderboard]),
            builder: (context, _) {
              final colors = Theme.of(context).extension<GameColors>()!;
              final own = widget.stats.ownProfile().stats;
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatTile(
                        icon: Icons.looks_one_rounded,
                        color: colors.partial,
                        label: AppStrings.dayFirsts,
                        value: formatNumber(widget.leaderboard?.dayFirsts ?? 0),
                      ),
                      StatTile(
                        icon: Icons.groups_rounded,
                        color: colors.partial,
                        label: AppStrings.tournamentsWon,
                        value: formatNumber(own.tournamentsWon),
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
                        value: formatNumber(own.duels),
                      ),
                      StatTile(
                        icon: Icons.thumb_up_alt_rounded,
                        label: AppStrings.duelsWon,
                        value: formatNumber(own.duelsWon),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// How many badges, those earned, and the way to all of them.
class _BadgesCard extends StatelessWidget {
  const _BadgesCard({required this.stats, required this.settings});

  final StatsStore stats;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final a in achievements) a.id: a};
    final earned = [for (final id in stats.earnedBadges) ?byId[id]];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AchievementsScreen(
              record: stats.playerRecord(
                mascotDesigned: settings.mascotCode != null,
              ),
              earned: stats.earnedBadges,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const Icon(Icons.workspace_premium_rounded),
              title: const Text(AppStrings.badges),
              subtitle: Text(
                AppStrings.badgesCount(earned.length, achievements.length),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: LinearProgressIndicator(
                value: earned.length / achievements.length,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            if (earned.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: BadgeMedals(earned),
              ),
          ],
        ),
      ),
    );
  }
}

/// The player's face on the home screen; opens the profile.
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key, required this.settings, required this.onTap});

  final SettingsStore settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: Tooltip(
        message: AppStrings.profile,
        child: Material(
          color: scheme.primary.withValues(alpha: .14),
          shape: CircleBorder(
            side: BorderSide(color: scheme.primary, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ListenableBuilder(
              listenable: settings,
              builder: (context, _) =>
                  MascotPortrait(look: settings.mascot, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}

/// The lobbies' profile: their player opens it to change name or mascot.
void openProfile(
  BuildContext context, {
  required SettingsStore settings,
  required StatsStore stats,
  LeaderboardStore? leaderboard,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ProfileScreen(
      settings: settings,
      stats: stats,
      leaderboard: leaderboard,
    ),
  ),
);
