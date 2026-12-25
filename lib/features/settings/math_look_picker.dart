import 'package:flutter/material.dart';

import '../../core/math_look.dart';
import '../../core/strings.dart';
import '../../data/settings_store.dart';
import '../../widgets/math_art.dart';
import '../../widgets/math_skin.dart';

/// "Matematik teması": math mode's looks side by side, each as a small
/// picture of itself.
class MathLookPicker extends StatelessWidget {
  const MathLookPicker({super.key, required this.settings});

  final SettingsStore settings;

  static String nameOf(MathLook look) => switch (look) {
    MathLook.chalkboard => AppStrings.mathThemeChalkboard,
    MathLook.notebook => AppStrings.mathThemeNotebook,
    MathLook.sand => AppStrings.mathThemeSand,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppStrings.mathTheme, style: theme.textTheme.titleMedium),
            Text(
              AppStrings.mathThemeHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: settings,
              builder: (context, _) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final look in MathLook.values) ...[
                    if (look != MathLook.values.first)
                      const SizedBox(width: 10),
                    Expanded(
                      child: _Option(
                        look: look,
                        selected: look == settings.mathLook,
                        onTap: () => settings.setMathLook(look),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.look,
    required this.selected,
    required this.onTap,
  });

  final MathLook look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final skin = MathSkin.resolve(look, theme.brightness);
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 84,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  width: selected ? 3 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: MathPagePainter(skin),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('√90', style: skin.style(24, height: 1.2)),
                            Text(
                              '≈ 9,5',
                              style: skin.style(
                                18,
                                color: skin.second,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              MathLookPicker.nameOf(look),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected ? scheme.primary : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
