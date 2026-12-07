import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../data/ads.dart';

/// A button that shows a rewarded ad and calls [onEarned] when the player
/// watched it to the reward. Takes no room where there are no ads (iOS,
/// tests, no consent), so callers can place it unconditionally.
class RewardButton extends StatefulWidget {
  const RewardButton({
    super.key,
    required this.label,
    required this.onEarned,
    this.userId,
    this.customData,
    this.filled = false,
  });

  final String label;

  /// Runs after the ad was watched to the reward.
  final Future<void> Function() onEarned;

  /// Sent to AdMob's server-side verification (see [Ads.showRewarded]).
  final String? userId;
  final String? customData;

  /// A filled button (a card's main action) instead of an outlined one.
  final bool filled;

  @override
  State<RewardButton> createState() => _RewardButtonState();
}

class _RewardButtonState extends State<RewardButton> {
  late final Future<bool> _available = Ads.instance.offersRewards
      ? Ads.instance.started
      : Future.value(false);
  bool _busy = false;

  /// Why the last try gave nothing, shown under the button (a snack bar
  /// would hide behind a bottom sheet).
  String? _note;

  Future<void> _watch() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    final result = await Ads.instance.showRewarded(
      userId: widget.userId,
      customData: widget.customData,
    );
    if (result == RewardResult.earned) await widget.onEarned();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = switch (result) {
        RewardResult.earned => null,
        RewardResult.closed => AppStrings.rewardClosed,
        RewardResult.none => AppStrings.rewardNone,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _available,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        final onPressed = _busy ? null : _watch;
        const icon = Icon(Icons.smart_display_rounded);
        final label = Text(widget.label, textAlign: TextAlign.center);
        final note = _note;
        final button = SizedBox(
          width: double.infinity,
          height: 52,
          child: widget.filled
              ? FilledButton.icon(
                  onPressed: onPressed,
                  icon: icon,
                  label: label,
                )
              : OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: icon,
                  label: label,
                ),
        );
        if (note == null) return button;
        final theme = Theme.of(context);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            button,
            const SizedBox(height: 6),
            Text(
              note,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }
}
