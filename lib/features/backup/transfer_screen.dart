part of 'backup_screen.dart';

/// Bringing the progress here: the code, what it holds, and only then the
/// move. [found] is a backup this phone itself had before.
class TransferScreen extends StatefulWidget {
  const TransferScreen({
    super.key,
    required this.backup,
    required this.settings,
    this.found,
  });

  final BackupStore backup;
  final SettingsStore settings;
  final BackupPreview? found;

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final _controller = TextEditingController();
  late BackupPreview? _preview = widget.found;
  late BackupSource? _source = widget.found == null
      ? null
      : const DeviceSource();
  String? _error;
  bool _busy = false;

  /// The move went through; true when all of it could be read.
  bool? _whole;

  @override
  void initState() {
    super.initState();
    if (widget.found == null) _look();
  }

  /// A move that was cut off, or this phone's own backup from before.
  Future<void> _look() async {
    bool? whole;
    try {
      whole = await widget.backup.finish();
    } on BackupException {
      // The code tells them so when they try.
    }
    final own = whole == null ? await widget.backup.findOwn() : null;
    if (!mounted || _busy || _preview != null) return;
    if (whole == null && (own == null || _controller.text.isNotEmpty)) return;
    setState(() {
      _whole = whole;
      _preview = own;
      _source = const DeviceSource();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final code = normalizeTransferCode(_controller.text);
    if (code == null) {
      setState(() => _error = AppStrings.transferCodeWrong);
      return;
    }
    await _guard(() async {
      final whole = await widget.backup.finish();
      if (whole != null) {
        if (mounted) setState(() => _whole = whole);
        return;
      }
      final source = CodeSource(code);
      final preview = await widget.backup.peek(source);
      if (!mounted) return;
      setState(() {
        _source = source;
        _preview = preview;
      });
    });
  }

  Future<void> _take() => _guard(() async {
    final whole = await widget.backup.take(_source!);
    if (mounted) setState(() => _whole = whole);
    // This phone's own days went into it: the backup should have them.
    await widget.backup.save();
  });

  Future<void> _guard(Future<void> Function() act) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await act();
    } on BackupException catch (e) {
      if (mounted) setState(() => _error = backupFailureText(e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text(AppStrings.transferTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (_whole case final whole?)
              ..._done(context, whole)
            else if (_preview case final preview?)
              ..._found(context, preview)
            else
              ..._ask(context),
          ],
        ),
      ),
    ),
  );

  Widget _button(String label, VoidCallback onPressed) => FilledButton(
    onPressed: _busy ? null : onPressed,
    child: _busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Text(label),
  );

  List<Widget> _ask(BuildContext context) => [
    Text(AppStrings.transferBody, style: Theme.of(context).textTheme.bodyLarge),
    const SizedBox(height: 20),
    TextField(
      controller: _controller,
      autofocus: true,
      enabled: !_busy,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _find(),
      decoration: InputDecoration(
        labelText: AppStrings.transferCodeLabel,
        hintText: 'XXXX-XXXX-XXXX',
        errorText: _error,
        errorMaxLines: 3,
        border: const OutlineInputBorder(),
      ),
    ),
    const SizedBox(height: 12),
    _button(AppStrings.transferFind, _find),
  ];

  List<Widget> _found(BuildContext context, BackupPreview p) {
    final text = Theme.of(context).textTheme;
    final own = widget.backup.accountName;
    final ends = own != null && p.account != null && own != p.account;
    final device = _source is DeviceSource;
    return [
      Text(
        device ? AppStrings.transferHere : AppStrings.transferFound,
        style: text.titleLarge,
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.account ?? p.name ?? AppStrings.transferUnnamed,
                style: text.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                [
                  AppStrings.transferStreak(p.streak),
                  AppStrings.transferDays(p.days),
                  AppStrings.transferBadges(p.badges),
                ].join('\n'),
                style: text.bodyLarge,
              ),
              const SizedBox(height: 8),
              _Quiet(AppStrings.backupSavedAt(p.savedAt)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (!device) ...[
        const _Quiet(AppStrings.transferCloses),
        const SizedBox(height: 8),
      ],
      const _Quiet(AppStrings.transferMerges),
      if (ends) ...[
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              AppStrings.transferEndsAccount(own, p.account!),
              style: text.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        ),
      ],
      if (_error case final error?) ...[
        const SizedBox(height: 12),
        Text(
          error,
          style: text.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ],
      const SizedBox(height: 20),
      _button(
        device ? AppStrings.transferRestore : AppStrings.transferConfirm,
        _take,
      ),
      const SizedBox(height: 4),
      if (device)
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                  _preview = null;
                  _error = null;
                }),
          child: const Text(AppStrings.transferOther),
        ),
      TextButton(
        onPressed: _busy
            ? null
            : () async {
                final navigator = Navigator.of(context);
                if (device) await widget.backup.declineOffer();
                navigator.pop();
              },
        child: Text(device ? AppStrings.transferStartNew : AppStrings.cancel),
      ),
    ];
  }

  List<Widget> _done(BuildContext context, bool whole) {
    final text = Theme.of(context).textTheme;
    return [
      Text(AppStrings.transferDone, style: text.headlineSmall),
      const SizedBox(height: 8),
      Text(AppStrings.transferDoneBody, style: text.bodyLarge),
      if (!whole) ...[
        const SizedBox(height: 8),
        Text(AppStrings.transferDamaged, style: text.bodyMedium),
      ],
      const SizedBox(height: 16),
      ListenableBuilder(
        listenable: widget.backup,
        builder: (context, _) => switch (widget.backup.code) {
          final code? => TransferCodeCard(code: code),
          null => const SizedBox.shrink(),
        },
      ),
      const SizedBox(height: 20),
      _button(AppStrings.transferFind, () => Navigator.of(context).pop()),
    ];
  }
}
