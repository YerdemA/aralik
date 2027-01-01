import 'package:flutter/material.dart';

import '../../core/number_format.dart';
import '../../core/scoring.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/answer_history.dart';
import '../../data/question.dart';
import '../../data/question_repository.dart';
import '../../data/stats_store.dart';
import '../game/game_controller.dart';
import '../result/result_screen.dart';

/// "Cevapların": the latest answers of every mode, newest first, or only
/// the misses. A tap opens the question as it looked after locking.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.stats,
    required this.repository,
  });

  final StatsStore stats;
  final QuestionRepository repository;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final Future<Map<String, Question>> _bank = widget.repository
      .load()
      .then((bank) => {for (final q in bank) q.id: q});
  bool _missesOnly = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.history)),
      body: SafeArea(
        child: FutureBuilder(
          future: _bank,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const _Note(AppStrings.loadError);
            final bank = snapshot.data;
            if (bank == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = [
              for (final e in widget.stats.history.reversed)
                if (e.question(bank) case final q?) (entry: e, question: q),
            ];
            if (all.isEmpty) return const _Note(AppStrings.historyEmpty);
            final shown = _missesOnly
                ? [
                    for (final a in all)
                      if (!a.entry.hit) a,
                  ]
                : all;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        label: Text(AppStrings.historyAll),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(AppStrings.historyMisses),
                      ),
                    ],
                    selected: {_missesOnly},
                    onSelectionChanged: (s) =>
                        setState(() => _missesOnly = s.first),
                  ),
                ),
                Expanded(
                  child: shown.isEmpty
                      ? const _Note(AppStrings.historyNoMisses)
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          itemCount: shown.length + 1,
                          itemBuilder: (context, i) => i == shown.length
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    AppStrings.historyLimit(answerHistoryLimit),
                                    style: theme.textTheme.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : _Row(
                                  entry: shown[i].entry,
                                  question: shown[i].question,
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

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.question});

  final HistoryEntry entry;
  final Question question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isYear = question.kind == QuestionKind.year;
    final answer = isYear
        ? formatYear(question.answer.round())
        : '${formatNumber(question.answer, maxDecimals: 3)} ${question.unit}'
              .trim();
    final range = entry.low == null
        ? AppStrings.noGuess
        : formatRange(
            entry.low!,
            entry.high!,
            unit: question.unit,
            isYear: isYear,
          );
    final mode = switch (entry.mode) {
      AnswerMode.daily => AppStrings.historyModeDaily,
      AnswerMode.free => AppStrings.historyModeFree,
      AnswerMode.math => AppStrings.historyModeMath,
      AnswerMode.duel => AppStrings.historyModeDuel,
      AnswerMode.tournament => AppStrings.historyModeTournament,
      AnswerMode.ramadan => AppStrings.historyModeRamadan,
      AnswerMode.past => AppStrings.historyModePast,
    };
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ResultScreen.review(
              answer: RoundAnswer.fromHistory(entry, question),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.extension<GameColors>()!.forTier(
                    ResultTier.of(points: entry.points, hit: entry.hit),
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${entry.points}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.surface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppStrings.answer}: $answer',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('${AppStrings.yourInterval}: $range', style: muted),
                    Text('$mode · ${dayLabel(entry.at)}', style: muted),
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
