import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/ranked_client.dart';
import 'core/daily.dart';
import 'data/backup.dart';
import 'data/content_sync.dart';
import 'features/settings/user_name_sheet.dart';
import 'data/invite_links.dart';
import 'data/leaderboard.dart';
import 'data/moderation.dart';
import 'data/pending_match.dart';
import 'data/question_reports.dart';
import 'data/question_repository.dart';
import 'data/reminders.dart';
import 'data/season_clock.dart';
import 'data/settings_store.dart';
import 'data/sound.dart';
import 'data/stats_store.dart';
import 'data/store_link.dart';

/// The math themes' fonts, on the open-source licenses page.
Stream<LicenseEntry> _fontLicenses() async* {
  for (final (file, font) in const [
    ('patrickhand', 'Patrick Hand'),
    ('kalam', 'Kalam'),
    ('alegreya', 'Alegreya'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      font,
    ], await rootBundle.loadString('assets/fonts/OFL-$file.txt'));
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicenses);
  final prefs = await SharedPreferences.getInstance();
  final content = ContentSync(prefs);
  final repository = QuestionRepository(remote: content);
  final settings = SettingsStore(prefs);
  final stats = StatsStore(prefs);
  final leaderboard = LeaderboardStore(
    prefs,
    serviceUri: () => content.leaderboardUri,
    look: () => settings.mascotCode,
    ownProfile: stats.ownProfile,
  );
  // The backup of the progress and its way to another phone. First of all
  // it finds out whether this phone only holds a copy.
  final backup = BackupStore(
    prefs,
    leaderboard: leaderboard,
    summary: () => (
      name: settings.userName,
      streak: stats.streak(dayIndexFor(DateTime.now())),
      days: stats.completedDays.length,
      badges: stats.earnedBadges.length,
    ),
    reload: () {
      stats.reload();
      settings.reload();
      Moderation.instance.reload();
      syncUserName(settings, leaderboard).ignore();
    },
  );
  await backup.start();
  // Warm the bank cache. A failure is retried on play.
  repository.load().ignore();
  // The monthly ranked duel tables and the month-end recap.
  final ranked = RankedService(
    serviceUri: () => leaderboard.serviceUri,
    account: () => leaderboard.account,
    prefs: prefs,
  );
  Sounds.enabled = settings.soundOn;
  settings.addListener(() => Sounds.enabled = settings.soundOn);
  Sounds.preload().ignore();
  // Reporting and blocking other players' names.
  Moderation.instance = Moderation(
    prefs: prefs,
    report: (name, place) => leaderboard.report(name, place.name),
  );
  QuestionReports.instance = QuestionReports(
    send: (id, problem) => leaderboard.reportQuestion(id, problem.name),
  );
  // Invite links (kabaca.app/d/KOD) the app was opened with.
  InviteLinks.instance.start().ignore();
  // The daily reminder, planned on the phone (no server).
  final reminders = Reminders.instance = Reminders(
    settings: settings,
    stats: stats,
    leaderboard: leaderboard,
  );
  reminders.start().ignore();
  // Ramazan and bayram dress the app by the phone's date.
  final season = SeasonClock(calendar: () => content.seasons);
  runApp(
    KabacaApp(
      repository: repository,
      stats: stats,
      settings: settings,
      leaderboard: leaderboard,
      ranked: ranked,
      pending: PendingMatchStore(prefs),
      latestAppBuild: () => content.latestAppBuild,
      openStore: () => openStorePage(appStoreId: content.appStoreId),
      scoringV2Day: () => content.scoringV2Day,
      scoringV3Day: () => content.scoringV3Day,
      invites: InviteLinks.instance,
      season: season,
      backup: backup,
    ),
  );

  // Look for new questions in the background; used from the next launch.
  // The manifest also names the server: on a first launch duels and the
  // leaderboard appear as soon as it arrives.
  Future<void> syncContent() async {
    await content.sync(accept: repository.acceptsContent);
    leaderboard.serviceChanged();
    season.refresh();
  }

  syncContent().ignore();
  // A first launch without network: look again when the app comes back.
  AppLifecycleListener(
    // Whatever changed goes into the backup before the app is left.
    onHide: () => backup.save().ignore(),
    onResume: () {
      season.refresh();
      reminders.refresh().ignore();
      if (!leaderboard.isAvailable) syncContent().ignore();
    },
  );
}
