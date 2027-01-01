import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/question.dart';
import 'scoring.dart';
import 'season_look.dart';
import '../widgets/season_art.dart';

/// Brand colours. The indigo seeds the theme; the terracotta matches the
/// philosopher's toga. The last group colours the result burst.
abstract final class Palette {
  static const indigo = Color(0xFF4338CA);

  /// Today's card on the home screen, the same in both themes.
  static const heroTop = Color(0xFF5140E6);
  static const heroBottom = Color(0xFF2C209E);

  /// The main button on that card, with dark text.
  static const sun = Color(0xFFFFC53D);
  static const onSun = Color(0xFF2B2100);

  /// The free play card; white text stays readable on both ends.
  static const roundStart = Color(0xFFCF3F1A);
  static const roundEnd = Color(0xFFC22F66);

  /// The tournament tile on the home screen; white text stays readable.
  static const cupStart = Color(0xFF0E8A6A);
  static const cupEnd = Color(0xFF0B5F7A);

  /// Math mode: amber to burnt orange.
  static const mathStart = Color(0xFFD97706);
  static const mathEnd = Color(0xFF9A3412);

  /// Duel: this player in blue, the opponent in red.
  static const duelMe = Color(0xFF2F6FED);
  static const duelOpponent = Color(0xFFE5484D);

  static const sky = Color(0xFF8EC5FF);
  static const terracotta = Color(0xFFD9825B);
  static const green = Color(0xFF8BCB72);
  static const pink = Color(0xFFF6A5C6);
}

/// App-wide light and dark themes (Material 3, system font).
abstract final class AppTheme {
  static ThemeData get light => of(Brightness.light);
  static ThemeData get dark => of(Brightness.dark);

  /// The theme in a season's colours (core/season_look.dart).
  static ThemeData of(
    Brightness brightness, [
    SeasonLook look = SeasonLook.classic,
  ]) {
    final isLight = brightness == Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: look.seed,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          // Warm accents, like the toga in the app icon.
          tertiary: isLight ? const Color(0xFFC2410C) : const Color(0xFFFFB590),
          tertiaryContainer: isLight
              ? const Color(0xFFFFDBCB)
              : const Color(0xFF6E3218),
          onTertiaryContainer: isLight
              ? const Color(0xFF3A1100)
              : const Color(0xFFFFDBCB),
          surface: isLight ? look.surfaceLight : look.surfaceDark,
          surfaceContainer: isLight ? null : look.containerDark,
        );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    const largeTarget = Size(64, 58);
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
    );
    const buttonText = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
    const tabular = [FontFeature.tabularFigures()];
    final text = base.textTheme;

    final dressed = look.art != SeasonArt.none;

    return base.copyWith(
      // A season draws behind every page itself (SeasonBackdrop).
      scaffoldBackgroundColor: dressed ? Colors.transparent : scheme.surface,
      pageTransitionsTheme: dressed ? SeasonPageTransitions.theme : null,
      textTheme: text.copyWith(
        // Big numbers (guess, interval, score) use tabular figures so they
        // don't jitter while the slider moves.
        displayLarge: text.displayLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -2,
          fontFeatures: tabular,
        ),
        displayMedium: text.displayMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          fontFeatures: tabular,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: tabular,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        // A transparent app bar cannot guess the icon colour from its
        // background, so set it from the theme: dark icons when light.
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: text.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: isLight ? Colors.white : scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: largeTarget,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: largeTarget,
          shape: buttonShape,
          textStyle: buttonText,
          backgroundColor: isLight ? Colors.white : scheme.surfaceContainer,
          side: BorderSide(color: scheme.outlineVariant, width: 1.5),
        ),
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 10,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 14),
      ),
      extensions: [isLight ? GameColors.light : GameColors.dark, look],
    );
  }
}

/// Result colors, matching the share card emojis (🟩 🟨 ⬛).
@immutable
class GameColors extends ThemeExtension<GameColors> {
  const GameColors({
    required this.good,
    required this.partial,
    required this.miss,
    required this.streak,
  });

  /// ≥70 points.
  final Color good;

  /// 1–69 points.
  final Color partial;

  /// Interval missed the answer.
  final Color miss;

  /// The streak flame.
  final Color streak;

  Color forTier(ResultTier tier) => switch (tier) {
    ResultTier.good => good,
    ResultTier.partial => partial,
    ResultTier.miss => miss,
  };

  static const light = GameColors(
    good: Color(0xFF2E9E5B),
    partial: Color(0xFFD9A400),
    miss: Color(0xFF5F6368),
    streak: Color(0xFFE0662B),
  );

  static const dark = GameColors(
    good: Color(0xFF5CCB8A),
    partial: Color(0xFFF2C94C),
    miss: Color(0xFF9AA0A6),
    streak: Color(0xFFFF9A5C),
  );

  @override
  GameColors copyWith({
    Color? good,
    Color? partial,
    Color? miss,
    Color? streak,
  }) => GameColors(
    good: good ?? this.good,
    partial: partial ?? this.partial,
    miss: miss ?? this.miss,
    streak: streak ?? this.streak,
  );

  @override
  GameColors lerp(GameColors? other, double t) {
    if (other == null) return this;
    return GameColors(
      good: Color.lerp(good, other.good, t)!,
      partial: Color.lerp(partial, other.partial, t)!,
      miss: Color.lerp(miss, other.miss, t)!,
      streak: Color.lerp(streak, other.streak, t)!,
    );
  }
}

/// Icon and colour of a question category.
extension CategoryStyle on QuestionCategory {
  IconData get icon => switch (this) {
    QuestionCategory.geography => Icons.terrain_rounded,
    QuestionCategory.history => Icons.account_balance_rounded,
    QuestionCategory.turkey => Icons.flag_rounded,
    QuestionCategory.science => Icons.science_rounded,
    QuestionCategory.sports => Icons.sports_soccer_rounded,
    QuestionCategory.everyday => Icons.local_cafe_rounded,
    QuestionCategory.animals => Icons.pets_rounded,
    QuestionCategory.companies => Icons.business_rounded,
    QuestionCategory.ottoman => Icons.mosque_rounded,
    QuestionCategory.architecture => Icons.apartment_rounded,
    QuestionCategory.art => Icons.palette_rounded,
    QuestionCategory.body => Icons.accessibility_new_rounded,
    QuestionCategory.food => Icons.restaurant_rounded,
    QuestionCategory.transport => Icons.directions_car_rounded,
    QuestionCategory.space => Icons.rocket_launch_rounded,
    QuestionCategory.islam => Icons.nightlight_round,
    QuestionCategory.math => Icons.calculate_rounded,
    QuestionCategory.other => Icons.category_rounded,
  };

  Color color(Brightness brightness) {
    final light = brightness == Brightness.light;
    return switch (this) {
      QuestionCategory.geography =>
        light ? const Color(0xFF2F8A4E) : const Color(0xFF7FD69B),
      QuestionCategory.history =>
        light ? const Color(0xFFB4532A) : const Color(0xFFFFB590),
      QuestionCategory.turkey =>
        light ? const Color(0xFFC62E3A) : const Color(0xFFFF9A9F),
      QuestionCategory.science =>
        light ? const Color(0xFF6A4BC4) : const Color(0xFFC3B1FF),
      QuestionCategory.sports =>
        light ? const Color(0xFF2E6BD9) : const Color(0xFF9DC0FF),
      QuestionCategory.everyday =>
        light ? const Color(0xFFB03F70) : const Color(0xFFF6A5C6),
      QuestionCategory.animals =>
        light ? const Color(0xFF8A6A1F) : const Color(0xFFE6C77A),
      QuestionCategory.companies =>
        light ? const Color(0xFF00796B) : const Color(0xFF7FD8CB),
      QuestionCategory.ottoman =>
        light ? const Color(0xFF7A3E9D) : const Color(0xFFDDB0F5),
      QuestionCategory.architecture =>
        light ? const Color(0xFF4A6572) : const Color(0xFFA9C4D1),
      QuestionCategory.art =>
        light ? const Color(0xFFD1495B) : const Color(0xFFFFADB8),
      QuestionCategory.body =>
        light ? const Color(0xFFC2185B) : const Color(0xFFFF9FC4),
      QuestionCategory.food =>
        light ? const Color(0xFF9E6B00) : const Color(0xFFFFCB6B),
      QuestionCategory.transport =>
        light ? const Color(0xFF1565C0) : const Color(0xFF90C2FF),
      QuestionCategory.space =>
        light ? const Color(0xFF3949AB) : const Color(0xFFAAB4FF),
      QuestionCategory.islam =>
        light ? const Color(0xFF14606B) : const Color(0xFF8AD3DD),
      QuestionCategory.math =>
        light ? const Color(0xFFB45309) : const Color(0xFFFBBF6A),
      QuestionCategory.other =>
        light ? const Color(0xFF5F6368) : const Color(0xFFB0B6BE),
    };
  }
}
