import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/year_awards.dart';
import '../../data/leaderboard.dart';
import '../../data/moderation.dart';
import '../../widgets/award_medal.dart';
import '../../widgets/player_actions.dart';
import '../ranked/ranked_view.dart' show MascotFace;

/// "Yılın Enleri": the winners of a year, each with their medal and mascot.
/// Opens once by itself after the new year ([announcement]), and from the
/// archive and the player's own medals.
class YearAwardsScreen extends StatefulWidget {
  const YearAwardsScreen({super.key, required this.store, this.announcement});

  final LeaderboardStore store;

  /// The winners just announced, already loaded.
  final YearAwards? announcement;

  @override
  State<YearAwardsScreen> createState() => _YearAwardsScreenState();
}

class _YearAwardsScreenState extends State<YearAwardsScreen> {
  late Future<YearAwards> _awards = widget.announcement == null
      ? widget.store.fetchAwards()
      : Future.value(widget.announcement);

  @override
  void initState() {
    super.initState();
    Moderation.instance.addListener(_blockedChanged);
  }

  @override
  void dispose() {
    Moderation.instance.removeListener(_blockedChanged);
    super.dispose();
  }

  void _blockedChanged() {
    if (mounted) setState(() {});
  }

  void _load([int? year]) {
    final awards = widget.store.fetchAwards(year: year);
    setState(() {
      _awards = awards;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(AppStrings.awards)),
    body: SafeArea(
      child: FutureBuilder<YearAwards>(
        future: _awards,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final awards = snapshot.data;
          if (awards == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(AppStrings.awardsLoadError),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text(AppStrings.retry),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: awards.year == null || awards.winners.isEmpty
                ? const [_Upcoming()]
                : _year(awards),
          );
        },
      ),
    ),
  );

  List<Widget> _year(YearAwards awards) => [
    _Banner(
      year: awards.year!,
      won: [
        for (final w in awards.winners)
          if (w.isMe) w,
      ],
    ),
    if (awards.years.length > 1) ...[
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final y in awards.years)
            ChoiceChip(
              label: Text('$y'),
              selected: y == awards.year,
              onSelected: (_) => _load(y),
            ),
        ],
      ),
    ],
    const SizedBox(height: 12),
    for (final w in awards.winners) _WinnerTile(winner: w),
  ];
}

/// The year over the brand's gradient, with the player's own medals large.
class _Banner extends StatelessWidget {
  const _Banner({required this.year, required this.won});

  final int year;
  final List<AwardWinner> won;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.heroTop, Palette.heroBottom],
        ),
      ),
      child: Column(
        children: [
          Text(
            '$year',
            style: text.displaySmall?.copyWith(
              color: Palette.sun,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            AppStrings.awards,
            style: text.titleLarge?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          if (won.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in won)
                  AwardMedal(kind: w.kind, times: w.times, size: 96),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Text(
            won.isEmpty
                ? AppStrings.awardsIntro
                : AppStrings.awardsWon([for (final w in won) w.kind.title]),
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _WinnerTile extends StatelessWidget {
  const _WinnerTile({required this.winner});

  final AwardWinner winner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final w = winner;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: w.isMe
            ? BorderSide(color: AwardTier.of(w.times).mid, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: w.isMe
            ? null
            : () => showPlayerActions(
                context,
                name: w.nickname,
                place: ReportPlace.board,
              ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          child: Row(
            children: [
              AwardMedal(kind: w.kind, times: w.times),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.kind.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(w.kind.description, style: muted),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        MascotFace(
                          look: w.look,
                          background: scheme.surfaceContainerHigh,
                          size: 36,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                w.isMe
                                    ? '${w.nickname} (${AppStrings.you})'
                                    : Moderation.instance.shown(w.nickname),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                w.kind.result(w.value),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Before the first 1 January: what there is to win.
class _Upcoming extends StatelessWidget {
  const _Upcoming();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Text(
          AppStrings.awardsUpcoming,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
      for (final kind in AwardKind.values)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: AwardMedal(kind: kind, size: 56),
          title: Text(kind.title),
          subtitle: Text(kind.description),
        ),
    ],
  );
}

/// The player's own medals, kept for good, and the way to everyone's: for
/// the statistics and badges screens (later a profile). Shows the medals
/// this phone knows at once and asks the server for new ones.
class OwnAwardsCard extends StatefulWidget {
  const OwnAwardsCard({super.key, required this.store});

  final LeaderboardStore store;

  @override
  State<OwnAwardsCard> createState() => _OwnAwardsCardState();
}

class _OwnAwardsCardState extends State<OwnAwardsCard> {
  @override
  void initState() {
    super.initState();
    if (widget.store.joined) {
      // Offline: what is known already stays.
      widget.store.fetchAwards().then((_) {}, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final theme = Theme.of(context);
      final own = widget.store.ownAwards;
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => YearAwardsScreen(store: widget.store),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.military_tech_rounded),
                title: const Text(AppStrings.awards),
                subtitle: Text(
                  own.isEmpty
                      ? AppStrings.awardsHint
                      : AppStrings.awardsOwn(
                          own.fold(0, (n, a) => n + a.years.length),
                        ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
              if (own.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 12,
                    children: [
                      for (final a in own)
                        SizedBox(
                          width: 98,
                          child: Column(
                            children: [
                              AwardMedal(
                                kind: a.kind,
                                times: a.years.length,
                                size: 80,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                a.kind.title,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium,
                              ),
                              Text(
                                a.years.join(', '),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
