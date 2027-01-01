part of 'backup_screen.dart';

/// The progress is not this phone's: it moved on to another one, or the
/// phone's own backup only copied it here. Moved progress stays closed
/// until the player decides; a copy can be decided later (no score goes out
/// until then). Pops true once it is settled.
class AwayScreen extends StatefulWidget {
  const AwayScreen({super.key, required this.backup, required this.settings});

  final BackupStore backup;
  final SettingsStore settings;

  @override
  State<AwayScreen> createState() => _AwayScreenState();
}

class _AwayScreenState extends State<AwayScreen> {
  bool _busy = false;
  late final bool _moved = widget.backup.place == BackupPlace.moved;
  late final bool _canUndo = widget.backup.canUndo;

  Future<void> _run(Future<void> Function() act) async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final ok = await _try(context, act);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop(true);
  }

  Future<void> _startOver() async {
    final sure = await _confirm(
      context,
      title: AppStrings.movedStartOverTitle,
      body: AppStrings.movedStartOverBody,
      action: AppStrings.transferStartNew,
    );
    if (sure) await _run(widget.backup.startOver);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_moved && !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.phone_android_rounded,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _moved ? AppStrings.movedTitle : AppStrings.copiedTitle,
                    style: text.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _moved ? AppStrings.movedBody : AppStrings.copiedBody,
                    style: text.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (_canUndo) ...[
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.movedUndoHint,
                      style: text.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (_busy) const LinearProgressIndicator(),
                  if (!_moved) ...[
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(widget.backup.takeCopy),
                      child: const Text(AppStrings.copiedTake),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_moved)
                    FilledButton(
                      onPressed: _busy ? null : _startOver,
                      child: const Text(AppStrings.movedStartOver),
                    )
                  else
                    OutlinedButton(
                      onPressed: _busy ? null : _startOver,
                      child: const Text(AppStrings.movedStartOver),
                    ),
                  const SizedBox(height: 8),
                  if (_canUndo)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _run(widget.backup.undo),
                      child: const Text(AppStrings.movedUndo),
                    ),
                  if (!_moved)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text(AppStrings.copiedLater),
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
