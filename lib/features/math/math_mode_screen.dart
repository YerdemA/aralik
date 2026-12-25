import 'package:flutter/material.dart';

import '../../core/math/math_problem.dart';
import '../../core/math_look.dart';
import '../../core/strings.dart';
import '../../widgets/math_art.dart';
import '../../widgets/math_skin.dart';

/// Math mode's start in the player's [look]: the rules in one line, then
/// basic or further on. Pops with the chosen [MathTier].
class MathModeScreen extends StatelessWidget {
  const MathModeScreen({super.key, this.look = MathLook.chalkboard});

  final MathLook look;

  @override
  Widget build(BuildContext context) => MathThemed(
    look: look,
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final skin = MathSkin.of(context)!;
        final board = look == MathLook.chalkboard;
        return Scaffold(
          appBar: AppBar(title: const Text(AppStrings.modeMath)),
          bottomNavigationBar: board ? const _ChalkTray() : null,
          body: SafeArea(
            bottom: !board,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Text(AppStrings.mathChoose, style: skin.style(34, height: 1.2)),
                const SizedBox(height: 6),
                Text(
                  AppStrings.mathRules,
                  style: theme.textTheme.bodyLarge?.copyWith(color: skin.soft),
                ),
                const SizedBox(height: 20),
                _TierCard(
                  skin: skin,
                  tier: MathTier.basic,
                  title: AppStrings.mathBasic,
                  hint: AppStrings.mathBasicHint,
                ),
                // The board has no cards, only a chalk line in between.
                if (board)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Divider(
                      height: 3,
                      thickness: 3,
                      radius: BorderRadius.circular(2),
                      color: skin.line,
                    ),
                  )
                else
                  const SizedBox(height: 16),
                _TierCard(
                  skin: skin,
                  tier: MathTier.advanced,
                  title: AppStrings.mathAdvanced,
                  hint: AppStrings.mathAdvancedHint,
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TierCard extends StatelessWidget {
  const _TierCard({
    required this.skin,
    required this.tier,
    required this.title,
    required this.hint,
  });

  final MathSkin skin;
  final MathTier tier;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final content = InkWell(
      borderRadius: skin.cardRadius,
      onTap: () => Navigator.of(context).pop(tier),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full size on a phone, no larger on a tablet.
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: TierArt(skin: skin, advanced: tier == MathTier.advanced),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: skin.style(30, height: 1.2)),
                      Text(
                        hint,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: skin.soft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: skin.accent,
                    borderRadius: skin.buttonRadius,
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: skin.onAccent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (skin.look == MathLook.chalkboard) {
      return Material(type: MaterialType.transparency, child: content);
    }
    return MathMargin(
      skin: skin,
      child: Card(clipBehavior: Clip.antiAlias, child: content),
    );
  }
}

/// The wooden ledge under the board, with chalk and the eraser on it.
class _ChalkTray extends StatelessWidget {
  const _ChalkTray();

  @override
  Widget build(BuildContext context) {
    Widget piece(double width, Color color, {double height = 11}) => Container(
      width: width,
      height: height,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF8A6242),
        border: Border(top: BorderSide(color: Color(0xFFA67A55), width: 5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(36, 6, 24, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              piece(58, const Color(0xFFF4F3EA)),
              piece(40, const Color(0xFFF0D98A)),
              piece(32, const Color(0xFFE9A9A0)),
              const Spacer(),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 78,
                    height: 11,
                    color: const Color(0xFF5B3F2A),
                  ),
                  Container(
                    width: 78,
                    height: 8,
                    color: const Color(0xFFD8D5C6),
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
