import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/math_look.dart';
import '../core/theme.dart';
import 'math_art.dart';

/// The colours and shapes of a [MathLook]. It rides on the theme, so the
/// shared game widgets (question card, clock, pad, slider) can tell a math
/// round from the rest: [of] is null outside [MathThemed].
@immutable
class MathSkin extends ThemeExtension<MathSkin> {
  const MathSkin({
    required this.look,
    required this.brightness,
    required this.font,
    required this.weight,
    required this.paper,
    required this.grid,
    required this.panel,
    required this.line,
    required this.ink,
    required this.soft,
    required this.accent,
    required this.onAccent,
    required this.mark,
    required this.second,
    required this.done,
    required this.current,
    required this.todo,
  });

  final MathLook look;
  final Brightness brightness;

  /// For titles and numbers. Long texts keep the system font, which reads
  /// more easily.
  final String font;
  final FontWeight weight;

  /// The page and the lines or patches on it.
  final Color paper;
  final Color grid;

  /// Cards and keys, and their borders (or the shade under them).
  final Color panel;
  final Color line;

  final Color ink;
  final Color soft;

  /// The main button.
  final Color accent;
  final Color onAccent;

  /// Highlighter, coloured chalk or clay: the interval and filled shapes.
  final Color mark;

  /// The second drawing colour.
  final Color second;

  /// The round's progress segments.
  final Color done;
  final Color current;
  final Color todo;

  static MathSkin? of(BuildContext context) =>
      Theme.of(context).extension<MathSkin>();

  /// The skin of [look] under the app's [brightness].
  static MathSkin resolve(MathLook look, Brightness brightness) =>
      switch (look) {
        MathLook.chalkboard => _chalkboard,
        MathLook.notebook =>
          brightness == Brightness.light ? _notebook : _notebookDark,
        MathLook.sand => brightness == Brightness.light ? _sand : _sandDark,
      };

  static const _chalkboard = MathSkin(
    look: MathLook.chalkboard,
    brightness: Brightness.dark,
    font: 'PatrickHand',
    weight: FontWeight.w400,
    paper: Color(0xFF29463C),
    grid: Color(0xFF315247),
    panel: Color(0xFF345046),
    line: Color(0xFF8FA398),
    ink: Color(0xFFF0F1E8),
    soft: Color(0xFFC3D0C6),
    accent: Color(0xFFF0D98A),
    onAccent: Color(0xFF22352E),
    mark: Color(0xFFE9A9A0),
    second: Color(0xFFF0D98A),
    done: Color(0xFFF0F1E8),
    current: Color(0xFFF0D98A),
    todo: Color(0xFF55716A),
  );

  static const _notebook = MathSkin(
    look: MathLook.notebook,
    brightness: Brightness.light,
    font: 'Kalam',
    weight: FontWeight.w700,
    paper: Color(0xFFF7F5EC),
    grid: Color(0xFFDDE5E8),
    panel: Color(0xFFFFFEF8),
    line: Color(0xFFC9D3DA),
    ink: Color(0xFF25324A),
    soft: Color(0xFF56627A),
    accent: Color(0xFF2F5D9B),
    onAccent: Color(0xFFFFFFFF),
    mark: Color(0xFFF4DC5E),
    second: Color(0xFFB94A40),
    done: Color(0xFF2F5D9B),
    current: Color(0xFFE3B93C),
    todo: Color(0xFFD3DADD),
  );

  static const _notebookDark = MathSkin(
    look: MathLook.notebook,
    brightness: Brightness.dark,
    font: 'Kalam',
    weight: FontWeight.w700,
    paper: Color(0xFF1C222E),
    grid: Color(0xFF273040),
    panel: Color(0xFF262E3D),
    line: Color(0xFF465368),
    ink: Color(0xFFE8EBF2),
    soft: Color(0xFFB2BCCD),
    accent: Color(0xFF9CC1F0),
    onAccent: Color(0xFF14243C),
    mark: Color(0xFF8A7A2C),
    second: Color(0xFFF0A098),
    done: Color(0xFF9CC1F0),
    current: Color(0xFFE9C65A),
    todo: Color(0xFF3B475A),
  );

  static const _sand = MathSkin(
    look: MathLook.sand,
    brightness: Brightness.light,
    font: 'Alegreya',
    weight: FontWeight.w800,
    paper: Color(0xFFE9DAB9),
    grid: Color(0xFFCBB588),
    panel: Color(0xFFF8F0DE),
    line: Color(0xFFC9B48A),
    ink: Color(0xFF46321F),
    soft: Color(0xFF604A32),
    accent: Color(0xFF9A4226),
    onAccent: Color(0xFFFFF8EA),
    mark: Color(0xFFC98A5E),
    second: Color(0xFF55602D),
    done: Color(0xFF9A4226),
    current: Color(0xFF5F6B34),
    todo: Color(0xFFCDB88F),
  );

  static const _sandDark = MathSkin(
    look: MathLook.sand,
    brightness: Brightness.dark,
    font: 'Alegreya',
    weight: FontWeight.w800,
    paper: Color(0xFF2A2119),
    grid: Color(0xFF493A2A),
    panel: Color(0xFF3A2E22),
    line: Color(0xFF1C150F),
    ink: Color(0xFFF2E6CF),
    soft: Color(0xFFCDBC9E),
    accent: Color(0xFFE59A72),
    onAccent: Color(0xFF34170B),
    mark: Color(0xFF9C5A3A),
    second: Color(0xFFB9C583),
    done: Color(0xFFE59A72),
    current: Color(0xFFB9C583),
    todo: Color(0xFF57483A),
  );

  bool get isLight => brightness == Brightness.light;

  /// Titles and numbers. Alegreya's own digits hang below the line; these
  /// are the straight, equally wide ones.
  TextStyle style(double? size, {Color? color, double? height}) => TextStyle(
    fontFamily: font,
    fontWeight: weight,
    fontSize: size,
    height: height,
    color: color ?? ink,
    letterSpacing: 0,
    fontFeatures: const [
      FontFeature.liningFigures(),
      FontFeature.tabularFigures(),
    ],
  );

  BorderRadius get cardRadius => switch (look) {
    MathLook.chalkboard => const BorderRadius.only(
      topLeft: Radius.circular(16),
      topRight: Radius.circular(13),
      bottomRight: Radius.circular(18),
      bottomLeft: Radius.circular(12),
    ),
    MathLook.notebook => const BorderRadius.horizontal(
      left: Radius.circular(6),
      right: Radius.circular(18),
    ),
    MathLook.sand => BorderRadius.circular(26),
  };

  BorderRadius get buttonRadius => switch (look) {
    MathLook.chalkboard => cardRadius,
    MathLook.notebook => BorderRadius.circular(14),
    MathLook.sand => BorderRadius.circular(40),
  };

  ShapeBorder get cardShape => RoundedRectangleBorder(
    borderRadius: cardRadius,
    side: switch (look) {
      MathLook.chalkboard => BorderSide(color: line, width: 2),
      MathLook.notebook => BorderSide(color: line, width: 1.5),
      MathLook.sand => BorderSide(color: line),
    },
  );

  /// The number pad's keys.
  OutlinedBorder get keyShape => RoundedRectangleBorder(
    borderRadius: switch (look) {
      MathLook.chalkboard => cardRadius,
      MathLook.notebook => BorderRadius.circular(12),
      MathLook.sand => BorderRadius.circular(40),
    },
    side: look == MathLook.sand
        ? BorderSide.none
        : BorderSide(color: line.withValues(alpha: isLight ? 1 : .55)),
  );

  /// The frame of the typed guess.
  BoxDecoration display({required bool active}) => switch (look) {
    MathLook.chalkboard => BoxDecoration(
      color: Colors.black.withValues(alpha: .14),
      borderRadius: cardRadius,
      border: Border.all(color: active ? accent : line, width: 2),
    ),
    MathLook.notebook => BoxDecoration(
      color: panel,
      border: Border(
        bottom: BorderSide(color: active ? accent : line, width: 3),
      ),
    ),
    MathLook.sand => BoxDecoration(
      color: Color.lerp(paper, isLight ? grid : line, .4),
      borderRadius: BorderRadius.circular(40),
      border: Border.all(color: active ? accent : grid, width: 1.5),
    ),
  };

  /// The app's theme in this skin, with the system font and platform of
  /// [app].
  ThemeData theme(ThemeData app) {
    final base = isLight ? AppTheme.light : AppTheme.dark;
    final system = app.textTheme.bodyMedium;
    final scheme = base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: Color.lerp(panel, accent, .25),
      onPrimaryContainer: ink,
      secondaryContainer: Color.lerp(panel, accent, .2),
      onSecondaryContainer: ink,
      tertiary: second,
      tertiaryContainer: Color.lerp(panel, mark, .35),
      onTertiaryContainer: ink,
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: soft,
      surfaceContainerLowest: panel,
      surfaceContainerLow: panel,
      surfaceContainer: panel,
      surfaceContainerHigh: panel,
      surfaceContainerHighest: todo,
      outline: soft,
      outlineVariant: line,
    );
    final text = base.textTheme.apply(
      bodyColor: ink,
      displayColor: ink,
      fontFamily: system?.fontFamily,
      fontFamilyFallback: system?.fontFamilyFallback,
    );
    // (The sizes come later, with the locale's text geometry.)
    TextStyle? big(TextStyle? s) => s?.merge(style(null));
    final label = style(21, color: onAccent);
    return base.copyWith(
      platform: app.platform,
      colorScheme: scheme,
      // [MathThemed] paints the page behind the screen.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: paper,
      textTheme: text.copyWith(
        displayLarge: big(text.displayLarge),
        displayMedium: big(text.displayMedium),
        displaySmall: big(text.displaySmall),
        headlineLarge: big(text.headlineLarge),
        headlineMedium: big(text.headlineMedium),
      ),
      iconTheme: IconThemeData(color: ink),
      appBarTheme: base.appBarTheme.copyWith(
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        foregroundColor: ink,
        iconTheme: IconThemeData(color: ink),
        titleTextStyle: style(20),
      ),
      cardTheme: base.cardTheme.copyWith(color: panel, shape: cardShape),
      filledButtonTheme: FilledButtonThemeData(
        style: base.filledButtonTheme.style!.copyWith(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: buttonRadius),
          ),
          textStyle: WidgetStatePropertyAll(label),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: base.outlinedButtonTheme.style!.copyWith(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: buttonRadius),
          ),
          textStyle: WidgetStatePropertyAll(label),
          backgroundColor: WidgetStatePropertyAll(panel),
          side: WidgetStatePropertyAll(BorderSide(color: line, width: 1.5)),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 8,
        activeTrackColor: accent,
        inactiveTrackColor: todo,
        thumbShape: MathThumb(this),
      ),
      extensions: [isLight ? GameColors.light : GameColors.dark, this],
    );
  }

  @override
  MathSkin copyWith() => this;

  @override
  MathSkin lerp(MathSkin? other, double t) =>
      other == null || t < .5 ? this : other;
}

/// [child] (a screen) in the look of math mode, with its page behind it.
class MathThemed extends StatelessWidget {
  const MathThemed({super.key, required this.look, required this.child});

  final MathLook look;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = Theme.of(context);
    final skin = MathSkin.resolve(look, app.brightness);
    return Theme(
      data: skin.theme(app),
      // For the screens without an app bar, such as the result.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: skin.isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: MathPage(skin: skin, child: child),
      ),
    );
  }
}

/// The board, the squared paper or the sand.
class MathPage extends StatelessWidget {
  const MathPage({super.key, required this.skin, required this.child});

  final MathSkin skin;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: MathPagePainter(skin)),
        ),
      ),
      child,
    ],
  );
}
