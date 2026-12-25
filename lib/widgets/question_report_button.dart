import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../data/question_reports.dart';

/// "Bu soruda hata var" under a revealed answer: four fixed reasons, then
/// the question's id goes to the moderation panel. Shows nothing without a
/// server, or once the question was reported.
class QuestionReportButton extends StatefulWidget {
  const QuestionReportButton({super.key, required this.questionId});

  final String questionId;

  @override
  State<QuestionReportButton> createState() => _QuestionReportButtonState();
}

class _QuestionReportButtonState extends State<QuestionReportButton> {
  bool _sending = false;

  static String _label(QuestionProblem p) => switch (p) {
    QuestionProblem.answer => AppStrings.questionReportAnswer,
    QuestionProblem.unclear => AppStrings.questionReportUnclear,
    QuestionProblem.outdated => AppStrings.questionReportOutdated,
    QuestionProblem.typo => AppStrings.questionReportTypo,
  };

  Future<void> _report() async {
    final problem = await showModalBottomSheet<QuestionProblem>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppStrings.questionReportTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final p in QuestionProblem.values)
              ListTile(
                title: Text(_label(p)),
                onTap: () => Navigator.of(context).pop(p),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (problem == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    final ok = await QuestionReports.instance.report(
      widget.questionId,
      problem,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? AppStrings.questionReportSent : AppStrings.reportFailed,
        ),
      ),
    );
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!QuestionReports.instance.canReport(widget.questionId)) {
      return const SizedBox.shrink();
    }
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Center(
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: muted),
          onPressed: _sending ? null : _report,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: const Text(AppStrings.questionReport),
        ),
      ),
    );
  }
}
