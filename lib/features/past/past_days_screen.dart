import 'package:flutter/material.dart';

import '../../core/daily.dart';
import '../../core/scoring.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/stats_store.dart';

/// "Geçmiş günler": a calendar of every day before today. A day whose set
/// was not finished can be played now; the others show their score.
class PastDaysScreen extends StatelessWidget {
  const PastDaysScreen({
    super.key,
    required this.stats,
    required this.today,
    required this.open,
    required this.onPlay,
  });

  final StatsStore stats;
  final int today;

  /// The days before the given one left to play, newest first.
  final List<int> Function(int today) open;

  /// Plays a day's set, or shows the summary of one played late.
  final void Function(int day) onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = dateOfDay(today - 1);
    final months = (last.year - epoch.year) * 12 + last.month - epoch.month + 1;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.pastDays)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: stats,
          builder: (context, _) {
            final left = open(today);
            return Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: (months < 0 ? 0 : months) + 1,
                    itemBuilder: (context, i) => i == 0
                        ? _Intro(left: left.length)
                        : _Month(
                            month: DateTime(last.year, last.month - i + 1),
                            stats: stats,
                            today: today,
                            open: left.toSet(),
                            onPlay: onPlay,
                          ),
                  ),
                ),
                if (left.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => onPlay(left.first),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          stats.pastResults(left.first).isEmpty
                              ? AppStrings.pastPlay(dateOfDay(left.first))
                              : AppStrings.pastContinue(dateOfDay(left.first)),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.left});

  final int left;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          left == 0
              ? AppStrings.pastDaysAllDone
              : AppStrings.pastDaysLeft(left),
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          AppStrings.pastDaysRule,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final (state, label) in const [
              (_DayState.open, AppStrings.pastOpen),
              (_DayState.onTime, AppStrings.pastOnTime),
              (_DayState.late, AppStrings.pastLate),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: state.decoration(theme, radius: 5),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(label, style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

enum _DayState {
  open,
  onTime,
  late,

  /// Not playable: today, a day to come, or before the game began.
  none;

  BoxDecoration decoration(ThemeData theme, {double radius = 12}) {
    final scheme = theme.colorScheme;
    final good = theme.extension<GameColors>()!.good;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      color: switch (this) {
        _DayState.open => scheme.primaryContainer,
        _DayState.onTime => good.withValues(alpha: .22),
        _DayState.late || _DayState.none => null,
      },
      border: this == _DayState.late
          ? Border.all(color: good, width: 1.5)
          : null,
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.stats,
    required this.today,
    required this.open,
    required this.onPlay,
  });

  final DateTime month;
  final StatsStore stats;
  final int today;
  final Set<int> open;
  final void Function(int day) onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = dayIndexFor(month);
    final length = DateTime(month.year, month.month + 1, 0).day;
    final blanks = month.weekday - DateTime.monday;
    final cells = <Widget>[
      for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
      for (var i = 0; i < length; i++) _cell(first + i),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(monthLabel(month), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final name in weekdayShort)
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var row = 0; row < cells.length; row += 7)
          Row(
            children: [
              for (final cell in cells.sublist(row, row + 7))
                Expanded(child: cell),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day) {
    final results = stats.pastResults(day);
    final state = day < 0 || day >= today
        ? _DayState.none
        : open.contains(day)
        ? _DayState.open
        : stats.playedLate(day)
        ? _DayState.late
        : _DayState.onTime;
    return _DayCell(
      day: day,
      state: state,
      results: state == _DayState.none ? const [] : results,
      onTap: state == _DayState.open || state == _DayState.late
          ? () => onPlay(day)
          : null,
    );
  }
}

/// One day: its number, and below it the score, how far an unfinished set
/// is, or a play sign.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.state,
    required this.results,
    required this.onTap,
  });

  final int day;
  final _DayState state;
  final List<QuestionResult> results;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final date = dateOfDay(day);
    final color = switch (state) {
      _DayState.open => Colors.white,
      _DayState.none => scheme.onSurface.withValues(alpha: .38),
      _ => scheme.onSurface,
    };
    final small = theme.textTheme.labelSmall?.copyWith(color: color);
    final below = switch (state) {
      _DayState.none => null,
      _DayState.open when results.isEmpty => null,
      _DayState.open => '${results.length}/$questionsPerDay',
      // Played before the app's data was cleared: the score is gone.
      _ when results.isEmpty => '✓',
      _ => '${totalPoints(results)}',
    };
    final what = switch (state) {
      _DayState.open when results.isEmpty => AppStrings.pastPlay(date),
      _DayState.open => AppStrings.pastContinue(date),
      _DayState.onTime =>
        '${dayLabel(date)}, ${AppStrings.pastOnTime}, ${below ?? ''}',
      _DayState.late =>
        '${dayLabel(date)}, ${AppStrings.pastLate}, ${below ?? ''}',
      _DayState.none => dayLabel(date),
    };
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        label: what,
        button: onTap != null,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            height: 50,
            decoration: state.decoration(theme),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              // The cell keeps its size, so large text shrinks to fit.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: theme.textTheme.titleSmall?.copyWith(color: color),
                    ),
                    if (below != null)
                      Text(below, style: small)
                    else if (state == _DayState.open)
                      Icon(Icons.play_arrow_rounded, size: 16, color: color),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
