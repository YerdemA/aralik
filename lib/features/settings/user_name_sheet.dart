import 'package:flutter/material.dart';

import '../../core/nickname.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/leaderboard.dart';
import '../../data/settings_store.dart';
import '../../widgets/reward_button.dart';
import '../leaderboard/join_sheet.dart';

/// The player's one name, used on the leaderboard, in duels and in
/// tournaments. It is typed only in this sheet: opened from Settings to
/// choose or change it, or by [askUserName] where a name is needed. It may
/// change once every three days ([nameChangeEvery]); while joined the
/// server checks that too and the leaderboard nickname changes with it.
Future<void> showUserNameSheet(
  BuildContext context,
  SettingsStore settings,
  LeaderboardStore? leaderboard,
) => _showSheet(context, settings, leaderboard, _NameAsk.settings);

/// The player's name, asking for it on the spot when there is none yet.
/// Null when the player put it off. [firstLaunch] greets a new player
/// instead of saying what the name is needed for.
Future<String?> askUserName(
  BuildContext context,
  SettingsStore settings,
  LeaderboardStore? leaderboard, {
  bool firstLaunch = false,
}) async {
  if (settings.userName == null) {
    await _showSheet(
      context,
      settings,
      leaderboard,
      firstLaunch ? _NameAsk.firstLaunch : _NameAsk.needed,
    );
  }
  return settings.userName;
}

/// Why the sheet is open; sets its words and whether it can be put off.
enum _NameAsk {
  settings(AppStrings.userNameSection, AppStrings.userNameBody),
  firstLaunch(AppStrings.userNameWelcomeTitle, AppStrings.userNameWelcomeBody),
  needed(AppStrings.userNameNeededTitle, AppStrings.userNameNeededBody);

  const _NameAsk(this.title, this.body);
  final String title;
  final String body;
}

Future<void> _showSheet(
  BuildContext context,
  SettingsStore settings,
  LeaderboardStore? leaderboard,
  _NameAsk ask,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _UserNameSheet(settings: settings, leaderboard: leaderboard, ask: ask),
);

/// Makes the name in Settings the leaderboard account's, when joined (an
/// older app kept them apart; a restored account brings its own).
Future<void> syncUserName(
  SettingsStore settings,
  LeaderboardStore? leaderboard,
) async {
  final nickname = leaderboard?.account?.nickname;
  if (nickname != null) await settings.adoptUserName(nickname);
}

String _problemText(NicknameProblem p) => switch (p) {
  NicknameProblem.tooShort => AppStrings.nicknameTooShort,
  NicknameProblem.tooLong => AppStrings.nicknameTooLong,
  NicknameProblem.badCharacters => AppStrings.nicknameBadCharacters,
};

class _UserNameSheet extends StatefulWidget {
  const _UserNameSheet({
    required this.settings,
    required this.ask,
    this.leaderboard,
  });

  final SettingsStore settings;
  final LeaderboardStore? leaderboard;
  final _NameAsk ask;

  @override
  State<_UserNameSheet> createState() => _UserNameSheetState();
}

class _UserNameSheetState extends State<_UserNameSheet> {
  late final _controller = TextEditingController(
    text: widget.settings.userName ?? '',
  );
  late DateTime? _waitUntil = widget.settings.nextNameChange();
  String? _error;
  bool _busy = false;

  /// When a rewarded ad lifted the wait. While joined, the server learns
  /// of it from AdMob's callback a few seconds later.
  DateTime? _rewardedAt;

  /// The account that came back while the sheet was open, by its name.
  String? _restored;
  bool _joined = false;

  @override
  void initState() {
    super.initState();
    _joined = widget.leaderboard?.joined ?? false;
    widget.leaderboard?.addListener(_onLeaderboard);
  }

  /// This phone's earlier account came back while a new player was being
  /// asked for a name. Saving now would rename that account, so its own
  /// name is filled in and said; changing it from there is the player's
  /// choice.
  Future<void> _onLeaderboard() async {
    final account = widget.leaderboard?.account;
    if (_joined || account == null) return;
    _joined = true;
    setState(() {
      _restored = account.nickname;
      _controller.text = account.nickname;
      _error = null;
    });
    await widget.settings.adoptUserName(account.nickname);
  }

  @override
  void dispose() {
    widget.leaderboard?.removeListener(_onLeaderboard);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final settings = widget.settings;
    final name = tidyNickname(_controller.text);
    if (name == settings.userName) {
      Navigator.of(context).pop();
      return;
    }
    final problem = nicknameProblem(name);
    if (problem != null) {
      setState(() => _error = _problemText(problem));
      return;
    }
    final leaderboard = widget.leaderboard;
    if (leaderboard == null || !leaderboard.joined) {
      await settings.setUserName(name);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    // Joined: the leaderboard nickname changes too, and the server has the
    // last word (taken names, its own record of the last change).
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _renameOnServer(leaderboard, name);
      await settings.setUserName(leaderboard.account?.nickname ?? name);
      if (mounted) Navigator.of(context).pop();
    } on LeaderboardException catch (e) {
      final rewarded = _rewardedAt;
      if (e.failure == LeaderboardFailure.renameWait &&
          rewarded != null &&
          DateTime.now().difference(rewarded) < const Duration(minutes: 10)) {
        // The ad was watched; AdMob's callback has not reached the server.
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = AppStrings.nameWaitPending;
        });
        return;
      }
      final retryAt = e.retryAt;
      if (e.failure == LeaderboardFailure.renameWait && retryAt != null) {
        await settings.markNameChanged(retryAt.subtract(nameChangeEvery));
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.failure == LeaderboardFailure.renameWait) {
          _waitUntil = retryAt ?? _waitUntil;
          _error = null;
        } else {
          _error = leaderboardFailureText(e.failure);
        }
      });
    }
  }

  /// Renames on the server. Right after a rewarded ad the server may not
  /// have AdMob's callback yet: a refusal for the wait is tried again a few
  /// times.
  Future<void> _renameOnServer(
    LeaderboardStore leaderboard,
    String name,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        await leaderboard.rename(name);
        return;
      } on LeaderboardException catch (e) {
        final rewarded = _rewardedAt;
        final waiting =
            e.failure == LeaderboardFailure.renameWait &&
            rewarded != null &&
            DateTime.now().difference(rewarded) < const Duration(minutes: 2);
        if (!waiting || attempt >= 4) rethrow;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  Future<void> _rewardEarned() async {
    await widget.settings.freeNameChange();
    if (!mounted) return;
    setState(() {
      _rewardedAt = DateTime.now();
      _waitUntil = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final waitUntil = _waitUntil;
    final locked = waitUntil != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.ask.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(switch (_restored) {
            final name? => AppStrings.nameRestored(name),
            null when locked => AppStrings.renameWait(waitUntil),
            null => widget.ask.body,
          }, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: !locked,
            enabled: !_busy && !locked,
            maxLength: nicknameMaxLength,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: AppStrings.userNameLabel,
              hintText: AppStrings.nicknameHint,
              errorText: _error,
              errorMaxLines: 3,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy || locked ? null : _save,
            child: _busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text(AppStrings.save),
          ),
          if (widget.ask != _NameAsk.settings) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text(AppStrings.userNameLater),
            ),
          ],
          if (locked) ...[
            const SizedBox(height: 8),
            RewardButton(
              label: AppStrings.waitSkip,
              userId: widget.leaderboard?.account?.id,
              customData: widget.leaderboard?.joined == true ? 'rename' : null,
              onEarned: _rewardEarned,
            ),
          ],
        ],
      ),
    );
  }
}

/// The name opponents will see, and where to change it.
class PlayingAsCard extends StatelessWidget {
  const PlayingAsCard({super.key, required this.name, required this.onChange});

  final String name;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Palette.duelMe,
          foregroundColor: Colors.white,
          child: Text(name.characters.first.toUpperCase()),
        ),
        title: Text(name, style: theme.textTheme.titleMedium),
        subtitle: const Text(AppStrings.duelNameInSettings),
        trailing: const Icon(Icons.settings_rounded),
        onTap: onChange,
      ),
    );
  }
}

/// No name yet: duels and tournaments wait until one is chosen.
class NameNeededCard extends StatelessWidget {
  const NameNeededCard({super.key, required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppStrings.duelNameNeeded, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.badge_rounded),
              label: const Text(AppStrings.duelPickName),
            ),
          ],
        ),
      ),
    );
  }
}
