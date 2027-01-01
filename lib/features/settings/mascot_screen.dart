import 'package:flutter/material.dart';

import '../../core/mascot_look.dart';
import '../../core/mascot_parts.dart';
import '../../core/season.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../../data/mascot_unlocks.dart';
import '../../data/settings_store.dart';
import '../../data/stats_store.dart';
import '../../widgets/mascot_portrait.dart';
import '../../widgets/season_tag.dart';
import '../../widgets/reward_button.dart';

/// Profilin → Maskotunu tasarla: the player dresses up their philosopher. One
/// action, "Kaydet"; the first choice is free, then it waits three days
/// ([mascotChangeEvery]), like the user name.
///
/// Parts still to be earned (core/mascot_parts.dart) are in their rows with
/// a lock: a tap tries one on and says what opens it, without choosing it.
class MascotScreen extends StatefulWidget {
  const MascotScreen({
    super.key,
    required this.settings,
    required this.stats,
    required this.leaderboard,
    this.fresh = const {},
    this.now,
  });

  final SettingsStore settings;

  /// Which parts are open, and how far the others are.
  final StatsStore stats;

  /// Days finished first and the year's awards; null without a server.
  final LeaderboardStore? leaderboard;

  /// Ids of parts opened just now, marked as new.
  final Set<String> fresh;

  /// For tests.
  final DateTime Function()? now;

  @override
  State<MascotScreen> createState() => _MascotScreenState();
}

/// The rows, in order.
const _features = [
  MascotFeature.gender,
  MascotFeature.skin,
  MascotFeature.hair,
  MascotFeature.hairColor,
  MascotFeature.beard,
  MascotFeature.moustache,
  MascotFeature.eyes,
  MascotFeature.glasses,
  MascotFeature.hat,
  MascotFeature.outfit,
  MascotFeature.extra,
];

class _MascotScreenState extends State<MascotScreen> {
  late MascotLook _look = widget.settings.mascot;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  late final Set<String> _fresh = {...widget.fresh};

  /// The locked part being tried on.
  MascotPart? _trying;

  /// An open part of an event, whose card says how it was earned.
  MascotPart? _told;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Opens what was earned by now, then asks the server for its part.
  Future<void> _refresh() async {
    await _unlock();
    final store = widget.leaderboard;
    if (store == null || !store.joined || !store.isAvailable) return;
    await Future.wait([
      store.refreshFirsts(),
      store.fetchAwards().then<void>((_) {}, onError: (_) {}),
    ]);
    await _unlock();
  }

  Future<void> _unlock() async {
    final fresh = await unlockMascotParts(widget.stats, widget.leaderboard);
    if (!mounted) return;
    setState(() {
      _fresh.addAll(fresh.map((p) => p.id));
      if (fresh.contains(_trying)) _trying = null;
    });
  }

  bool _hidden(MascotFeature f) =>
      _look.isWoman &&
      (f == MascotFeature.beard || f == MascotFeature.moustache);

  void _pick(MascotFeature f, int i) {
    setState(() {
      _trying = null;
      // An event's part says where it came from.
      final part = mascotPartOf(f, i);
      _told = part?.season == Season.none ? null : part;
      // A woman starts from a woman's look the first time she is picked.
      if (f == MascotFeature.gender &&
          i == MascotGender.woman.index &&
          !_look.isWoman &&
          _look.hair == MascotHair.tufts) {
        _look = _look.copyWith(
          gender: MascotGender.woman,
          hair: MascotHair.long,
          hairColor: _look.hairColor == MascotHairColor.white
              ? MascotHairColor.brown
              : null,
        );
      } else {
        _look = _look.wearing(f, i);
      }
    });
  }

  Future<void> _save() async {
    final settings = widget.settings;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    // The first choice is free; a change starts the wait, so ask.
    if (settings.mascotCode != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(AppStrings.mascotConfirmTitle),
          content: const Text(AppStrings.mascotConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(AppStrings.save),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await settings.setMascot(_look, now: _now());
    messenger.showSnackBar(
      const SnackBar(content: Text(AppStrings.mascotSaved)),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = widget.settings;
    final next = settings.nextMascotChange(_now());
    final saved = settings.mascotCode;
    final changed = saved == null || _look.code != saved;
    final open = widget.stats.unlockedParts;
    final trying = _trying;
    final told = _told;
    final shown = trying?.wornBy(_look) ?? _look;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.mascotTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: MascotPortrait(
                  key: ValueKey(shown.code),
                  look: shown,
                  size: 160,
                  frame: MascotFrame.bust,
                ),
              ),
            ),
            if (told != null)
              _PartCard(
                part: told,
                open: true,
                value: told.goal,
                onClose: () => setState(() => _told = null),
              )
            else if (trying == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                child: Text(
                  AppStrings.partsCount(open.length, mascotParts.length),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              _PartCard(
                part: trying,
                open: false,
                value: trying.valueOf(
                  partsRecordOf(widget.stats, widget.leaderboard),
                ),
                onClose: () => setState(() => _trying = null),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
                children: [
                  for (final f in _features)
                    if (!_hidden(f))
                      _FeatureRow(
                        feature: f,
                        look: _look,
                        open: open,
                        fresh: _fresh,
                        trying: trying,
                        enabled: next == null,
                        onPick: (i) => _pick(f, i),
                        onTry: (part) => setState(() {
                          _trying = part;
                          _told = null;
                        }),
                        onTell: (part) => setState(() {
                          _trying = null;
                          _told = part;
                        }),
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  Text(
                    next == null
                        ? AppStrings.mascotBody
                        : AppStrings.mascotLocked(next),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 12),
                    RewardButton(
                      label: AppStrings.waitSkip,
                      onEarned: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await settings.freeMascotChange();
                        if (mounted) setState(() {});
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(AppStrings.mascotWaitGone),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: next == null && changed && trying == null
                          ? _save
                          : null,
                      child: const Text(AppStrings.save),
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

/// What opens the locked part being tried on, and how far it is; for an
/// [open] part of an event, how it was earned.
class _PartCard extends StatelessWidget {
  const _PartCard({
    required this.part,
    required this.open,
    required this.value,
    required this.onClose,
  });

  final MascotPart part;
  final bool open;
  final int value;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = value.clamp(0, part.goal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            children: [
              Icon(
                open ? Icons.check_circle_rounded : Icons.lock_rounded,
                semanticLabel: open ? AppStrings.partOpen : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(part.name, style: theme.textTheme.titleSmall),
                    Text(part.condition, style: theme.textTheme.bodyMedium),
                    if (part.season != Season.none) ...[
                      const SizedBox(height: 6),
                      SeasonTag(season: part.season),
                    ],
                    if (!open && part.goal > 1) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: shown / part.goal,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            AppStrings.badgeProgress(shown, part.goal),
                            style: theme.textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: open
                    ? AppStrings.partCardClose
                    : AppStrings.partTryEnd,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A feature's title, how many of its options are open, and the options side
/// by side, each a small portrait
/// wearing it: the free ones, then those to be earned, the easier first.
class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.feature,
    required this.look,
    required this.open,
    required this.fresh,
    required this.trying,
    required this.enabled,
    required this.onPick,
    required this.onTry,
    required this.onTell,
  });

  final MascotFeature feature;
  final MascotLook look;

  /// Ids of the open parts, and of those opened just now.
  final Set<String> open;
  final Set<String> fresh;
  final MascotPart? trying;

  /// Whether the mascot may change now; locked parts can always be tried.
  final bool enabled;
  final ValueChanged<int> onPick;
  final ValueChanged<MascotPart> onTry;

  /// An open part of an event was tapped while the mascot cannot change.
  final ValueChanged<MascotPart> onTell;

  @override
  Widget build(BuildContext context) {
    final parts = [
      for (final p in mascotParts)
        if (p.feature == feature) p,
    ];
    final options = <(int, MascotPart?)>[
      for (var i = 0; i < feature.options.length; i++)
        if (!parts.any((p) => p.option == i)) (i, null),
      for (final p in parts) (p.option, p),
    ];
    final usable = options.where((o) {
      final part = o.$2;
      return part == null || open.contains(part.id);
    }).length;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                AppStrings.mascotFeatureTitle(feature),
                style: theme.textTheme.titleMedium,
              ),
              // Says that the row goes on past the screen's edge.
              Text(
                AppStrings.optionsCount(usable, options.length),
                semanticsLabel: AppStrings.optionsCountSpoken(
                  usable,
                  options.length,
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 114,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: options.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, n) {
              final (i, part) = options[n];
              final locked = part != null && !open.contains(part.id);
              return _OptionTile(
                feature: feature,
                option: i,
                look: look,
                on: locked
                    ? part == trying
                    : trying?.feature != feature && i == look.optionOf(feature),
                locked: locked,
                season: part?.season ?? Season.none,
                isNew: part != null && !locked && fresh.contains(part.id),
                onTap: locked
                    ? () => onTry(part)
                    : enabled
                    ? () => onPick(i)
                    : part != null && part.season != Season.none
                    ? () => onTell(part)
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.feature,
    required this.option,
    required this.look,
    required this.on,
    required this.locked,
    required this.season,
    required this.isNew,
    required this.onTap,
  });

  final MascotFeature feature;
  final int option;
  final MascotLook look;
  final bool on;
  final bool locked;
  final Season season;
  final bool isNew;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = AppStrings.mascotOptionNames(feature)[option];
    final body =
        feature == MascotFeature.outfit || feature == MascotFeature.extra;
    // Close on the face, where small differences show, but not for clothes
    // or for hats and hair that stand taller than that.
    final portrait = MascotPortrait(
      look: look.wearing(feature, option),
      size: 76,
      frame: body
          ? MascotFrame.bust
          : feature == MascotFeature.hat || feature == MascotFeature.hair
          ? MascotFrame.portrait
          : MascotFrame.face,
    );
    return Semantics(
      selected: on,
      button: true,
      label:
          '${AppStrings.mascotFeatureTitle(feature)}: $name'
          '${locked ? ', ${AppStrings.partLocked}' : ''}'
          '${season == Season.none ? '' : ', ${AppStrings.seasonOnly(season)}'}',
      excludeSemantics: true,
      child: Material(
        // A light tint and a bold frame: the label stays legible.
        color: on
            ? scheme.primary.withValues(alpha: 0.12)
            : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: on ? scheme.primary : Colors.transparent,
            width: 3,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 88,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    const SizedBox(height: 4),
                    if (locked)
                      Opacity(opacity: .45, child: portrait)
                    else
                      portrait,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: on ? scheme.primary : null,
                          fontWeight: on ? FontWeight.w800 : null,
                        ),
                      ),
                    ),
                  ],
                ),
                if (locked)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: scheme.inverseSurface,
                      child: Icon(
                        Icons.lock_rounded,
                        size: 13,
                        color: scheme.onInverseSurface,
                      ),
                    ),
                  ),
                if (season != Season.none && !isNew)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: SeasonMark(season: season),
                  ),
                if (isNew)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.sun,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        child: Text(
                          AppStrings.partNew,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Palette.heroBottom,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
