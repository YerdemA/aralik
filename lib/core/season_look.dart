import 'package:flutter/material.dart';

import 'season.dart';
import 'theme.dart';

/// The drawings behind a season's cards (widgets/season_art.dart).
enum SeasonArt { none, mahya, tile, candy, morning }

/// Colours of the home screen's cards and the seeds of the theme in one
/// season. White text stays readable on both ends of every gradient.
@immutable
class SeasonLook extends ThemeExtension<SeasonLook> {
  const SeasonLook({
    required this.art,
    required this.seed,
    required this.surfaceLight,
    required this.surfaceDark,
    required this.containerDark,
    required this.hero,
    required this.round,
    required this.duel,
    required this.math,
    required this.cup,
    required this.button,
    required this.onButton,
    required this.glow,
  });

  final SeasonArt art;

  /// Seeds the colour scheme: buttons, icons, links on every screen.
  final Color seed;
  final Color surfaceLight;
  final Color surfaceDark;
  final Color containerDark;

  final List<Color> hero;
  final List<Color> round;
  final List<Color> duel;
  final List<Color> math;
  final List<Color> cup;
  final Color button;
  final Color onButton;

  /// Lights and stars of the drawings.
  final Color glow;

  /// The everyday look.
  static const classic = SeasonLook(
    art: SeasonArt.none,
    seed: Palette.indigo,
    surfaceLight: Color(0xFFFFF9F1),
    surfaceDark: Color(0xFF14152B),
    containerDark: Color(0xFF1F2140),
    hero: [Palette.heroTop, Palette.heroBottom],
    round: [Palette.roundStart, Palette.roundEnd],
    duel: [Palette.duelMe, Palette.duelOpponent],
    math: [Palette.mathStart, Palette.mathEnd],
    cup: [Palette.cupStart, Palette.cupEnd],
    button: Palette.sun,
    onButton: Palette.onSun,
    glow: Palette.sun,
  );

  /// Ramazan, a night sky: a mahya between two minarets.
  static const ramadanNight = SeasonLook(
    art: SeasonArt.mahya,
    seed: Color(0xFF0B5D5E),
    surfaceLight: Color(0xFFFBF6E9),
    surfaceDark: Color(0xFF0C1A24),
    containerDark: Color(0xFF15293A),
    hero: [Color(0xFF0B1F44), Color(0xFF14606B)],
    round: [Color(0xFF8A2F3C), Color(0xFF5B1E46)],
    duel: [Color(0xFF1F5FA8), Color(0xFF9C3050)],
    math: [Color(0xFFA8641A), Color(0xFF6E3513)],
    cup: [Color(0xFF17734F), Color(0xFF0B4A56)],
    button: Color(0xFFF6C453),
    onButton: Color(0xFF2B2100),
    glow: Color(0xFFFFD97A),
  );

  /// Ramazan, İznik tiles: cobalt and turquoise, hanging lanterns.
  static const ramadanTile = SeasonLook(
    art: SeasonArt.tile,
    seed: Color(0xFF0E5FA6),
    surfaceLight: Color(0xFFF4FAFA),
    surfaceDark: Color(0xFF0B1B2E),
    containerDark: Color(0xFF142B45),
    hero: [Color(0xFF0B6E8C), Color(0xFF123C8A)],
    round: [Color(0xFFC13A2B), Color(0xFF96243A)],
    duel: [Color(0xFF1B62B5), Color(0xFFB8323F)],
    math: [Color(0xFF2B6F9E), Color(0xFF1D3F7E)],
    cup: [Color(0xFF0B7F78), Color(0xFF0B5B6B)],
    button: Color(0xFFFFC857),
    onButton: Color(0xFF2B2100),
    glow: Color(0xFFFFE0A0),
  );

  /// Bayram: bunting, wrapped sweets and confetti.
  static const eidCandy = SeasonLook(
    art: SeasonArt.candy,
    seed: Color(0xFFB4236B),
    surfaceLight: Color(0xFFFFF6F8),
    surfaceDark: Color(0xFF25101F),
    containerDark: Color(0xFF3A1B31),
    hero: [Color(0xFFC92C78), Color(0xFF7A2BA8)],
    round: [Color(0xFFCB4317), Color(0xFFC02A55)],
    duel: [Color(0xFF2A6BD8), Color(0xFFC93A72)],
    math: [Color(0xFF8A4BC8), Color(0xFF5A2E9E)],
    cup: [Color(0xFF0B7F78), Color(0xFF0B6399)],
    button: Color(0xFFFFD24A),
    onButton: Color(0xFF331A00),
    glow: Color(0xFFFFE28A),
  );

  /// Bayram morning: sunrise over the domes, balloons.
  static const eidMorning = SeasonLook(
    art: SeasonArt.morning,
    seed: Color(0xFF0A6C86),
    surfaceLight: Color(0xFFFFF8EE),
    surfaceDark: Color(0xFF10202B),
    containerDark: Color(0xFF1A3342),
    hero: [Color(0xFF1C6FA8), Color(0xFFC4513F)],
    round: [Color(0xFFC2412D), Color(0xFFA82B5B)],
    duel: [Color(0xFF2367C4), Color(0xFFC63D4F)],
    math: [Color(0xFFB0600F), Color(0xFF8C3A18)],
    cup: [Color(0xFF1B7A4B), Color(0xFF0B6470)],
    button: Color(0xFFFFCF5A),
    onButton: Color(0xFF2B2100),
    glow: Color(0xFFFFE9B0),
  );

  static SeasonLook of(Season season) => switch (season) {
    Season.none => classic,
    Season.ramadan => ramadanNight,
    Season.eid => eidCandy,
  };

  /// The look of the theme around [context].
  static SeasonLook from(BuildContext context) =>
      Theme.of(context).extension<SeasonLook>() ?? classic;

  @override
  SeasonLook copyWith() => this;

  @override
  SeasonLook lerp(SeasonLook? other, double t) =>
      t < .5 || other == null ? this : other;
}
