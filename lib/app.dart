import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/season.dart';
import 'core/season_look.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'data/backup.dart';
import 'data/invite_links.dart';
import 'data/leaderboard.dart';
import 'data/ranked_client.dart';
import 'data/pending_match.dart';
import 'data/question_repository.dart';
import 'data/season_clock.dart';
import 'data/settings_store.dart';
import 'data/stats_store.dart';
import 'data/store_link.dart';
import 'features/home/home_screen.dart';
import 'features/intro/intro_screen.dart';
import 'widgets/ad_banner.dart';
import 'widgets/season_art.dart';
import 'widgets/tap_sounds.dart';

class KabacaApp extends StatelessWidget {
  const KabacaApp({
    super.key,
    required this.repository,
    required this.stats,
    required this.settings,
    this.leaderboard,
    this.ranked,
    this.pending,
    this.latestAppBuild,
    this.openStore,
    this.scoringV2Day,
    this.scoringV3Day,
    this.invites,
    this.season,
    this.backup,
  });

  /// The backup of the progress; null in tests.
  final BackupStore? backup;

  /// Today's season, which dresses the whole app; null keeps the everyday
  /// look (tests).
  final SeasonClock? season;

  /// Invite links the app was opened with; null in tests.
  final InviteLinks? invites;

  /// A duel or tournament left mid-way, to go back to; null in tests.
  final PendingMatchStore? pending;

  /// First day of the scaled scoring rule (content manifest), or null.
  final int? Function()? scoringV2Day;

  /// First day of the refined scoring rule (content manifest), or null.
  final int? Function()? scoringV3Day;

  final QuestionRepository repository;
  final StatsStore stats;
  final SettingsStore settings;

  /// Null hides the leaderboard (tests).
  final LeaderboardStore? leaderboard;

  /// The monthly ranked duel tables; null in tests.
  final RankedService? ranked;

  /// The newest build in the store (content manifest), or null.
  final int? Function()? latestAppBuild;

  /// Opens the app's store page; null uses [openStorePage] as it is.
  final Future<bool> Function()? openStore;

  static final _pageSounds = PageSounds();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([settings, ?season]),
      builder: (context, _) => _app(season?.value ?? SeasonDay.none),
    );
  }

  Widget _app(SeasonDay today) {
    final look = SeasonLook.of(today.season);
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      // Every tap on an enabled button, card or key clicks softly.
      theme: AppTheme.of(
        Brightness.light,
        look,
      ).copyWith(splashFactory: TapSoundSplash.splashFactory),
      darkTheme: AppTheme.of(
        Brightness.dark,
        look,
      ).copyWith(splashFactory: TapSoundSplash.splashFactory),
      themeMode: settings.themeMode,
      navigatorObservers: [_pageSounds, adRouteObserver],
      // Status bar icons follow the theme (dark icons on the light
      // theme); the intro sets its own light icons on navy.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child!,
      ),
      home: IntroScreen(
        // Not a themed page route, so it brings its own backdrop.
        next: SeasonBackdrop(
          child: HomeScreen(
            repository: repository,
            stats: stats,
            settings: settings,
            leaderboard: leaderboard,
            ranked: ranked,
            pending: pending,
            latestAppBuild: latestAppBuild,
            openStore: openStore ?? openStorePage,
            scoringV2Day: scoringV2Day,
            scoringV3Day: scoringV3Day,
            invites: invites,
            season: season,
            backup: backup,
          ),
        ),
      ),
    );
  }
}
