import 'package:flutter/material.dart';

import '../core/mascot_look.dart';
import '../core/strings.dart';
import '../core/season_look.dart';
import 'mascot_portrait.dart';
import 'season_art.dart';

/// The two ways into a match, one card each: [LobbyCard.main] in the home
/// card's indigo with a yellow button, the other plain.
class LobbyCard extends StatelessWidget {
  const LobbyCard({
    super.key,
    required this.title,
    required this.hint,
    required this.children,
  }) : main = false;

  const LobbyCard.main({
    super.key,
    required this.title,
    required this.hint,
    required this.children,
  }) : main = true;

  final String title;
  final String hint;
  final List<Widget> children;
  final bool main;

  /// The main card's button.
  static ButtonStyle mainButton(BuildContext context) => FilledButton.styleFrom(
    backgroundColor: SeasonLook.from(context).button,
    foregroundColor: SeasonLook.from(context).onButton,
    disabledBackgroundColor: Colors.white.withValues(alpha: .16),
    disabledForegroundColor: Colors.white.withValues(alpha: .6),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              color: main ? Colors.white : null,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: main
                  ? Colors.white.withValues(alpha: .85)
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
    if (!main) return Card(child: content);
    final look = SeasonLook.from(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: look.hero,
        ),
      ),
      child: look.art == SeasonArt.none
          ? content
          : Stack(
              children: [
                Positioned.fill(child: SeasonCardArt(look: look)),
                content,
              ],
            ),
    );
  }
}

/// Who plays, in the app bar: the mascot and the name; opens the profile.
class LobbyPlayer extends StatelessWidget {
  const LobbyPlayer({
    super.key,
    required this.look,
    required this.name,
    required this.onTap,
  });

  final MascotLook look;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: AppStrings.profile,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, maxWidth: 132),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: ColoredBox(
                      color: const Color(0xFFDAD6FF),
                      child: MascotPortrait(look: look, size: 30),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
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
