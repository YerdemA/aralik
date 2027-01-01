import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/progress.dart';
import '../../core/strings.dart';
import '../../data/backup.dart';
import '../../data/gallery.dart';
import '../../data/settings_store.dart';
import '../../widgets/share_origin.dart';
import 'code_image.dart';

part 'transfer_screen.dart';
part 'away_screen.dart';

String backupFailureText(BackupFailure failure) => switch (failure) {
  BackupFailure.offline => AppStrings.backupOffline,
  BackupFailure.noBackup => AppStrings.backupNoBackup,
  BackupFailure.codeUsed => AppStrings.backupCodeUsed,
  BackupFailure.updateApp => AppStrings.backupUpdateApp,
  BackupFailure.moveLimit => AppStrings.backupMoveLimit,
  BackupFailure.rateLimited => AppStrings.backupRateLimited,
  BackupFailure.undoOver => AppStrings.backupUndoOver,
  BackupFailure.server => AppStrings.backupServer,
};

/// Runs [act]; a failure is told in a snack bar. Whether it went through.
Future<bool> _try(BuildContext context, Future<void> Function() act) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await act();
    return true;
  } on BackupException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(backupFailureText(e.failure))),
    );
    return false;
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// The two ways in from Settings.
class BackupCard extends StatelessWidget {
  const BackupCard({super.key, required this.backup, required this.settings});

  final BackupStore backup;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListenableBuilder(
      listenable: backup,
      builder: (context, _) {
        final savedAt = backup.savedAt;
        return Column(
          children: [
            ListTile(
              leading: Icon(
                backup.isOn
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_upload_rounded,
              ),
              title: Text(
                backup.isOn ? AppStrings.backupOnTitle : AppStrings.backupTitle,
              ),
              subtitle: Text(
                !backup.isOn
                    ? AppStrings.backupOffHint
                    : savedAt == null
                    ? AppStrings.backupWaiting
                    : AppStrings.backupSavedAt(savedAt),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BackupScreen(backup: backup),
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.phonelink_setup_rounded),
              title: const Text(AppStrings.transferTitle),
              subtitle: const Text(AppStrings.transferHint),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      TransferScreen(backup: backup, settings: settings),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Asks once whether to back up; yes leads on to the code.
Future<void> showBackupQuestion(
  BuildContext context,
  BackupStore backup,
  SettingsStore settings,
) async {
  final navigator = Navigator.of(context);
  await backup.markAsked();
  if (!context.mounted) return;
  final yes = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(AppStrings.backupAskTitle, style: text.titleLarge),
              const SizedBox(height: 8),
              Text(AppStrings.backupBody, style: text.bodyMedium),
              const SizedBox(height: 8),
              _Quiet(AppStrings.backupPrivacy),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(AppStrings.backupTurnOn),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppStrings.backupNotNow),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (yes != true) return;
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => BackupScreen(backup: backup, turnOn: true),
    ),
  );
}

/// The backup: turning it on, its code, and deleting it.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, required this.backup, this.turnOn = false});

  final BackupStore backup;

  /// The player just said yes: turn it on right away.
  final bool turnOn;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  BackupStore get _backup => widget.backup;

  @override
  void initState() {
    super.initState();
    // The code is about to be used: the backup should hold everything.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.turnOn) {
        _run(_backup.turnOn);
      } else if (_backup.isBehind) {
        _run(_backup.saveNow);
      }
    });
  }

  Future<bool> _run(Future<void> Function() act) async {
    if (_busy || !mounted) return false;
    setState(() => _busy = true);
    final ok = await _try(context, act);
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  Future<void> _renew() async {
    final messenger = ScaffoldMessenger.of(context);
    if (await _run(_backup.renewCode)) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.backupCodeRenewed)),
      );
    }
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final sure = await _confirm(
      context,
      title: AppStrings.backupDeleteTitle,
      body: AppStrings.backupDeleteBody,
      action: AppStrings.backupDelete,
    );
    if (sure && await _run(_backup.turnOff)) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.backupDeleted)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(AppStrings.backupSection)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _backup,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            if (_backup.isOn) ..._on(context) else ..._off(context),
          ],
        ),
      ),
    ),
  );

  List<Widget> _off(BuildContext context) => [
    Text(AppStrings.backupBody, style: Theme.of(context).textTheme.bodyLarge),
    const SizedBox(height: 12),
    const _Quiet(AppStrings.backupPrivacy),
    const SizedBox(height: 20),
    FilledButton.icon(
      onPressed: _busy ? null : () => _run(_backup.turnOn),
      icon: const Icon(Icons.cloud_upload_rounded),
      label: const Text(AppStrings.backupTurnOn),
    ),
  ];

  List<Widget> _on(BuildContext context) {
    final code = _backup.code;
    final savedAt = _backup.savedAt;
    return [
      if (code != null)
        TransferCodeCard(code: code)
      else
        const Card(
          child: ListTile(
            leading: Icon(Icons.cloud_off_rounded),
            title: Text(AppStrings.backupWaiting),
          ),
        ),
      if (savedAt != null) ...[
        const SizedBox(height: 12),
        _Quiet(
          _backup.isBehind && !_busy
              ? '${AppStrings.backupSavedAt(savedAt)}\n${AppStrings.backupBehind}'
              : AppStrings.backupSavedAt(savedAt),
        ),
      ],
      const SizedBox(height: 20),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            if (code != null) ...[
              ListTile(
                leading: const Icon(Icons.autorenew_rounded),
                title: const Text(AppStrings.backupCodeRenew),
                subtitle: const Text(AppStrings.backupCodeRenewHint),
                onTap: _busy ? null : _renew,
              ),
              const Divider(height: 1),
            ],
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text(AppStrings.backupDelete),
              subtitle: const Text(AppStrings.backupDeleteHint),
              onTap: _busy ? null : _delete,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const _Quiet(AppStrings.backupPrivacy),
    ];
  }
}

/// The code, large enough to type from, with the ways to keep it.
class TransferCodeCard extends StatelessWidget {
  const TransferCodeCard({
    super.key,
    required this.code,
    this.save = saveImageToGallery,
  });

  final String code;

  /// Saves the picture of the code; replaceable in tests.
  final Future<bool> Function(Uint8List png, String name) save;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: showTransferCode(code)));
    messenger.showSnackBar(
      const SnackBar(content: Text(AppStrings.backupCodeCopied)),
    );
  }

  /// Into the gallery; where that is not possible (iOS, Android before 10)
  /// the share sheet, which can save the picture too.
  Future<void> _save(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final png = await renderCodeImage(showTransferCode(code));
    if (await save(png, AppStrings.backupCodeFileName)) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.backupCodeSaved)),
      );
    } else if (context.mounted) {
      await SharePlus.instance.share(
        ShareParams(
          sharePositionOrigin: shareOrigin(context),
          files: [
            XFile.fromData(
              png,
              mimeType: 'image/png',
              name: AppStrings.backupCodeFileName,
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.backupCodeTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SelectableText(
                showTransferCode(code),
                maxLines: 1,
                semanticsLabel: code.split('').join(' '),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const _Quiet(AppStrings.backupCodeHint),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _save(context),
              icon: const Icon(Icons.download_rounded),
              label: const Text(AppStrings.backupCodeSave),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_rounded),
              label: const Text(AppStrings.backupCodeCopy),
            ),
          ],
        ),
      ),
    );
  }
}

/// Smaller words that explain.
class _Quiet extends StatelessWidget {
  const _Quiet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
