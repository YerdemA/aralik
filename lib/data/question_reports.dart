/// Why a player reports a question; the server's `reason`.
enum QuestionProblem { answer, unclear, outdated, typo }

/// "Bu soruda hata var": sends a question's id and one of
/// [QuestionProblem] to the server (`POST /v1/question-report`), where it
/// waits in the moderation panel. No free text and nothing about the
/// player.
class QuestionReports {
  QuestionReports({this.send});

  /// The app's one instance, set up in main.dart; tests get one that sends
  /// nothing and hides the button.
  static QuestionReports instance = QuestionReports();

  /// True once the server took it. Null without a server.
  final Future<bool> Function(String questionId, QuestionProblem problem)? send;

  /// Reported since the app started: not offered again.
  final Set<String> _sent = {};

  bool canReport(String questionId) =>
      send != null && !_sent.contains(questionId);

  Future<bool> report(String questionId, QuestionProblem problem) async {
    final ok = await send?.call(questionId, problem) ?? false;
    if (ok) _sent.add(questionId);
    return ok;
  }
}
