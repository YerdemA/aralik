import 'package:flutter/material.dart';

import '../../core/answer_scale.dart';
import '../../core/duel.dart';
import '../../core/strings.dart';
import '../../data/duel_client.dart';
import '../../data/leaderboard.dart';
import '../../data/pending_match.dart';
import '../../data/question_repository.dart';
import '../../data/settings_store.dart';
import '../../data/stats_store.dart';
import '../../widgets/lobby_cards.dart';
import '../../widgets/room_code_field.dart';
import '../settings/user_name_sheet.dart';
import '../settings/settings_screen.dart';
import 'duel_screen.dart';

/// Start of a duel: find a random opponent (main action), or play a
/// friend: open a room, or join theirs with its code. The name is
/// the player's one name; without one the lobby asks for it first.
class DuelLobbyScreen extends StatefulWidget {
  const DuelLobbyScreen({
    super.key,
    required this.service,
    required this.repository,
    required this.stats,
    required this.settings,
    this.leaderboard,
    this.pending,
    this.rule = ScoreRule.refined,
    this.math = false,
    this.code,
  });

  /// A friend's room from an invite link: filled in, and joined at once
  /// when the player has a name.
  final String? code;

  /// The scoring rule of today's duels (see answer_scale.dart).
  final ScoreRule rule;

  /// Start with math chosen (the player can switch either way).
  final bool math;

  final DuelService service;
  final QuestionRepository repository;
  final StatsStore stats;
  final SettingsStore settings;

  /// Passed on to Settings, where the name is chosen or changed.
  final LeaderboardStore? leaderboard;

  /// Keeps a match in progress for going back to it after leaving.
  final PendingMatchStore? pending;

  @override
  State<DuelLobbyScreen> createState() => _DuelLobbyScreenState();
}

class _DuelLobbyScreenState extends State<DuelLobbyScreen> {
  /// Math duel (computed questions) or the bank's; starts as asked.
  late bool _math = widget.math;

  late final _code = TextEditingController(text: widget.code);
  String? _codeError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.code != null && _name != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _join();
      });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// The name from Settings, or null when none is chosen yet.
  String? get _name => widget.settings.userName;

  void _pickName() => askUserName(context, widget.settings, widget.leaderboard);

  void _openSettings() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SettingsScreen(
        settings: widget.settings,
        leaderboard: widget.leaderboard,
      ),
    ),
  );

  Future<void> _findOpponent() async {
    final name = _name;
    if (name == null || _busy) return;
    await _play(code: null, name: name);
  }

  Future<void> _create() async {
    final name = _name;
    if (name == null || _busy) return;
    setState(() => _busy = true);
    try {
      final code = await widget.service.createRoom(math: _math);
      await _play(code: code, name: name);
    } on DuelException catch (e) {
      _snack(
        e.failure == DuelFailure.offline
            ? AppStrings.duelOffline
            : AppStrings.duelServerError,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final name = _name;
    final code = normalizeRoomCode(_code.text);
    setState(() => _codeError = code == null ? AppStrings.duelBadCode : null);
    if (name == null || code == null || _busy) return;
    await _play(code: code, name: name);
  }

  /// Plays in room [code], or against a random opponent when it is null.
  Future<void> _play({required String? code, required String name}) async {
    final again = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DuelScreen(
          service: widget.service,
          repository: widget.repository,
          stats: widget.stats,
          code: code,
          name: name,
          rule: widget.rule,
          pending: widget.pending,
          math: _math,
        ),
      ),
    );
    if (!mounted) return;
    if (again != true) Navigator.of(context).pop();
    _code.clear();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.settings,
    builder: (context, _) => _build(context, _name),
  );

  Widget _build(BuildContext context, String? name) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final ready = name != null && !_busy;
    // Random opponents' duels count for the monthly table only when the
    // player joined the leaderboard.
    final board = widget.leaderboard;
    final hint = board == null || !board.isAvailable
        ? AppStrings.duelRandomHint
        : board.joined
        ? AppStrings.duelRandomRanked
        : AppStrings.rankedLobbyNotJoined;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.duelTitle),
        actions: [
          if (name != null)
            LobbyPlayer(
              look: widget.settings.mascot,
              name: name,
              onTap: _openSettings,
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (name == null) ...[
                NameNeededCard(onPick: _pickName),
                const SizedBox(height: 16),
              ],
              Text(AppStrings.duelIntro, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 14),
              // Which duel: the bank's questions or computed math ones.
              // A friend's code needs no choice: the room knows its kind.
              _KindSwitch(
                math: _math,
                onChanged: _busy
                    ? null
                    : (math) => setState(() => _math = math),
              ),
              const SizedBox(height: 8),
              Text(
                _math
                    ? AppStrings.duelKindMathHint
                    : AppStrings.duelKindBankHint,
                style: muted,
              ),
              const SizedBox(height: 18),
              LobbyCard.main(
                title: AppStrings.duelRandom,
                hint: hint,
                children: [
                  FilledButton.icon(
                    style: LobbyCard.mainButton,
                    onPressed: ready ? _findOpponent : null,
                    icon: const Icon(Icons.person_search_rounded),
                    label: const Text(AppStrings.duelFindOpponent),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LobbyCard(
                title: AppStrings.duelFriend,
                hint: AppStrings.duelFriendHint,
                children: [
                  OutlinedButton.icon(
                    onPressed: ready ? _create : null,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.add_rounded),
                    label: const Text(AppStrings.duelCreate),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: RoomCodeField(
                          controller: _code,
                          label: AppStrings.duelCodeLabel,
                          accent: theme.colorScheme.primary,
                          errorText: _codeError,
                          onSubmitted: _join,
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(84, RoomCodeField.height),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onPressed: ready ? _join : null,
                        child: const Text(AppStrings.duelJoin),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Bilgi" or "Matematik": two halves of one track.
class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.math, required this.onChanged});

  final bool math;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            _half(
              context,
              false,
              Icons.lightbulb_rounded,
              AppStrings.duelKindBank,
            ),
            _half(
              context,
              true,
              Icons.calculate_rounded,
              AppStrings.duelKindMath,
            ),
          ],
        ),
      ),
    );
  }

  Widget _half(BuildContext context, bool value, IconData icon, String label) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = value == math;
    final colour = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: !selected
              ? Colors.transparent
              : theme.brightness == Brightness.light
              ? Colors.white
              : scheme.primary.withValues(alpha: .22),
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onChanged == null ? null : () => onChanged!(value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  Icon(icon, size: 19, color: colour),
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colour,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
