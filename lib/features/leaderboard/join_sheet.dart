import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../data/leaderboard.dart';
import '../../data/settings_store.dart';
import '../settings/user_name_sheet.dart';

/// Text for a failed leaderboard request.
String leaderboardFailureText(LeaderboardFailure failure) => switch (failure) {
  LeaderboardFailure.offline => AppStrings.leaderboardOffline,
  LeaderboardFailure.nicknameInvalid => AppStrings.nicknameBadCharacters,
  LeaderboardFailure.nicknameBlocked => AppStrings.nicknameBlocked,
  LeaderboardFailure.nicknameTaken => AppStrings.nicknameTaken,
  LeaderboardFailure.playerGone => AppStrings.profileGone,
  LeaderboardFailure.rateLimited => AppStrings.rateLimited,
  LeaderboardFailure.renameWait => AppStrings.renameRule,
  LeaderboardFailure.unauthorized => AppStrings.leaderboardMissing,
  LeaderboardFailure.rejected ||
  LeaderboardFailure.server => AppStrings.leaderboardError,
};

/// Whether the server refused the name itself: another one is needed.
bool isNameRefused(LeaderboardFailure failure) => switch (failure) {
  LeaderboardFailure.nicknameTaken ||
  LeaderboardFailure.nicknameBlocked ||
  LeaderboardFailure.nicknameInvalid => true,
  _ => false,
};

/// Joins the leaderboard with the player's name; without one it is asked
/// for first ([askUserName]), and choosing it joins already. Resolves to true once joined.
Future<bool> showJoinSheet(
  BuildContext context,
  LeaderboardStore store,
  SettingsStore settings,
) async {
  final name = await askUserName(context, settings, store);
  if (store.joined) return true;
  if (name == null || !context.mounted) return false;
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _JoinSheet(store: store, settings: settings, name: name),
  );
  return done ?? false;
}

class _JoinSheet extends StatefulWidget {
  const _JoinSheet({
    required this.store,
    required this.settings,
    required this.name,
  });

  final LeaderboardStore store;
  final SettingsStore settings;
  final String name;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  late String _name = widget.name;
  String? _error;
  bool _busy = false;

  /// The name sheet on top; this one goes on with the new name.
  Future<void> _changeName() async {
    await showUserNameSheet(context, widget.settings, widget.store);
    if (!mounted) return;
    // This phone's earlier account came back meanwhile: already joined.
    if (widget.store.joined) return Navigator.of(context).pop(true);
    setState(() {
      _name = widget.settings.userName ?? _name;
      _error = null;
    });
  }

  Future<void> _join(String name) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final restored = await widget.store.join(name);
      final nickname = widget.store.account?.nickname ?? name;
      // A restored account keeps its name: it becomes the name everywhere.
      await widget.settings.adoptUserName(nickname);
      if (!mounted) return;
      if (restored) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.leaderboardRestored(nickname))),
        );
      }
      Navigator.of(context).pop(true);
    } on LeaderboardException catch (e) {
      final refused = switch (e.failure) {
        LeaderboardFailure.nicknameTaken => AppStrings.leaderboardNameTaken,
        LeaderboardFailure.nicknameBlocked ||
        LeaderboardFailure.nicknameInvalid => AppStrings.leaderboardNameBlocked,
        _ => null,
      };
      // The name cannot be used here: picking another is not held back.
      if (refused != null) await widget.settings.freeNameChange();
      if (mounted) {
        setState(() {
          _busy = false;
          _error = refused ?? leaderboardFailureText(e.failure);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = _name;
    final error = _error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.leaderboardJoinTitle,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.leaderboardJoinBody(name),
            style: theme.textTheme.bodyMedium,
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _join(name),
            child: _busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text(AppStrings.join),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _changeName,
            icon: const Icon(Icons.edit_rounded),
            label: const Text(AppStrings.changeName),
          ),
        ],
      ),
    );
  }
}
