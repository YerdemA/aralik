import 'package:flutter/material.dart';

import 'mascot_look.dart';
import 'season.dart';
import 'theme.dart';

/// The drawings behind a season's cards (widgets/season_art.dart).
enum SeasonArt { none, mahya, candy }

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
    this.event = const [Color(0xFF3B2A7A), Color(0xFF6B2A6E)],
    required this.round,
    required this.duel,
    required this.math,
    required this.cup,
    required this.button,
    required this.onButton,
    required this.glow,
    this.silhouette = const Color(0xC7071730),
    this.goldOnLight = const Color(0xFFC08A1E),
    this.mascot = MascotLook.philosopher,
  });

  final SeasonArt art;

  /// Seeds the colour scheme: buttons, icons, links on every screen.
  final Color seed;
  final Color surfaceLight;
  final Color surfaceDark;
  final Color containerDark;

  final List<Color> hero;

  /// Ramazan's own daily set.
  final List<Color> event;
  final List<Color> round;
  final List<Color> duel;
  final List<Color> math;
  final List<Color> cup;
  final Color button;
  final Color onButton;

  /// Lights and stars of the drawings.
  final Color glow;

  /// The mosques against the night.
  final Color silhouette;

  /// Like [glow], visible on a light background.
  final Color goldOnLight;

  /// What the app's own philosopher wears on the cards; the players' own
  /// mascots stay as they made them.
  final MascotLook mascot;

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
  static const ramadan = SeasonLook(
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
    mascot: MascotLook(
      hat: MascotHat.takke,
      outfit: MascotOutfit.mahya,
      extra: MascotExtra.lantern,
    ),
  );

  /// Bayram: bunting, wrapped sweets and confetti.
  static const eid = SeasonLook(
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
    mascot: MascotLook(
      glasses: MascotGlasses.candy,
      outfit: MascotOutfit.festive,
      extra: MascotExtra.rooster,
    ),
  );

  static SeasonLook of(Season season) => switch (season) {
    Season.none => classic,
    Season.ramadan => ramadan,
    Season.eid => eid,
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
