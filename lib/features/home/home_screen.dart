import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../widgets/math_skin.dart';
import '../../data/backup.dart';
import '../backup/backup_screen.dart';
import '../past/past_days_screen.dart';
import '../math/math_mode_screen.dart';
import '../../widgets/coach_tour.dart';
import '../../core/mascot_parts.dart';
import '../../data/mascot_unlocks.dart';
import '../settings/mascot_screen.dart';
import '../../core/math/math_question.dart';
import '../../core/math/math_problem.dart';
import '../../core/community.dart';
import '../../core/daily.dart';
import '../../core/review_policy.dart';
import '../../core/question_timer.dart';
import '../../core/free_play.dart';
import '../../core/invite_link.dart';
import '../../data/ads.dart';
import '../../data/invite_links.dart';
import '../../core/scoring.dart';
import '../../core/season.dart';
import '../../core/season_look.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/answer_scale.dart';
import '../../core/app_update.dart';
import '../../data/distance_questions.dart';
import '../../data/duel_client.dart';
import '../../data/store_link.dart';
import '../../data/leaderboard.dart';
import '../../data/ranked_client.dart';
import '../../data/pending_match.dart';
import '../../data/question.dart';
import '../../data/question_repository.dart';
import '../../data/reminders.dart';
import '../../data/season_clock.dart';
import '../../data/settings_store.dart';
import '../../data/sound.dart';
import '../../data/answer_history.dart';
import '../../data/stats_store.dart';
import '../../data/store_review.dart';
import '../../data/tournament_client.dart';
import '../../widgets/mascot.dart';
import '../../widgets/reward_button.dart';
import '../../widgets/season_art.dart';
import '../game/game_controller.dart';
import '../game/game_screen.dart';
import '../achievements/achievements_screen.dart';
import '../awards/year_awards_screen.dart';
import '../duel/duel_lobby_screen.dart';
import '../duel/duel_screen.dart';
import '../tournament/tournament_screen.dart';
import '../tournament/tournament_entry_screen.dart';
import '../leaderboard/join_sheet.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../ranked/month_end_screen.dart';
import '../result/summary_screen.dart';
import '../profile/player_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/user_name_sheet.dart';
import '../stats/stats_screen.dart';

/// The main card with the mascot, then streak, last score and calibration.
/// The main card is today's set; once it is done, today shrinks to a strip
/// with the score and share, and free play becomes the main card.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.stats,
    required this.settings,
    this.leaderboard,
    this.ranked,
    this.pending,
    this.latestAppBuild,
    this.openStore = openStorePage,
    this.scoringV2Day,
    this.scoringV3Day,
    this.invites,
    this.season,
    this.backup,
    this.now = DateTime.now,
  });

  /// The backup of the progress; null in tests.
  final BackupStore? backup;

  /// Picks today's set; replaceable in tests and previews.
  final DateTime Function() now;

  /// Today's season, named under the title; null in tests.
  final SeasonClock? season;

  /// Invite links the app was opened with (kabaca.app/d/KOD); each opens
  /// the duel or tournament screen with its code. Null in tests.
  final InviteLinks? invites;

  /// First day of the scaled scoring rule (content manifest), or null.
  final int? Function()? scoringV2Day;

  /// First day of the refined scoring rule (content manifest), or null.
  final int? Function()? scoringV3Day;

  final QuestionRepository repository;
  final StatsStore stats;
  final SettingsStore settings;

  /// Null hides the leaderboard.
  final LeaderboardStore? leaderboard;

  /// The monthly ranked duel tables (and the month-end recap); null in
  /// tests.
  final RankedService? ranked;

  /// A duel or tournament left mid-way (the app closed, or "Çık"): a card
  /// offers to go back to it while the room keeps the seat.
  final PendingMatchStore? pending;

  /// The newest build on Google Play (from the content manifest), or null.
  /// A newer one than this app's is offered once per launch.
  final int? Function()? latestAppBuild;

  /// Opens the Play Store page; replaceable in tests.
  final Future<bool> Function() openStore;

  /// The update notice is shown once per launch (tests reset it).
  @visibleForTesting
  static bool updateOffered = false;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _rng = math.Random();
  bool _loading = false;

  QuestionRepository get _repository => widget.repository;
  StatsStore get _stats => widget.stats;
  LeaderboardStore? get _leaderboard => widget.leaderboard;

  @override
  void initState() {
    super.initState();
    // A finished set that could not be sent earlier (offline) goes now.
    _leaderboard?.submitPending(_today);
    _leaderboard?.refreshFirsts();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerUpdate());
    // One name everywhere: an older app kept the leaderboard nickname
    // apart from the duel name; the account's wins.
    syncUserName(widget.settings, _leaderboard);
    _checkDevice().then((_) => _joinPending());
    _leaderboard?.addListener(_joinPending);
    _leaderboard?.addListener(_serverArrived);
    widget.backup?.addListener(_backupMoment);
    _useShield();
    _resumed = AppLifecycleListener(
      onResume: () {
        _useShield();
        _checkBackup();
        _joinPending();
        _eidGift();
      },
    );
    _loadRamadan();
    _checkPending();
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstLaunchTour());
    _announcements();
    widget.season?.addListener(_eidGift);
    widget.invites?.addListener(_openInvite);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openInvite());
  }

  @override
  void dispose() {
    widget.season?.removeListener(_eidGift);
    widget.invites?.removeListener(_openInvite);
    _leaderboard?.removeListener(_joinPending);
    _leaderboard?.removeListener(_serverArrived);
    widget.backup?.removeListener(_backupMoment);
    _resumed.dispose();
    super.dispose();
  }

  late final AppLifecycleListener _resumed;

  /// Ramazan's own sets, by the day of Ramazan; empty hides their card.
  List<List<Question>> _ramadan = const [];

  Future<void> _loadRamadan() async {
    try {
      final sets = await _repository.ramadanSets();
      if (mounted && sets.isNotEmpty) setState(() => _ramadan = sets);
    } on Object {
      // The app goes on without them.
    }
  }

  /// Today's day of Ramazan when it has a set, else null.
  int? get _ramadanDay => switch (widget.season?.value) {
    SeasonDay(season: Season.ramadan, :final day) when day <= _ramadan.length =>
      day,
    _ => null,
  };

  /// A missed yesterday is covered by the streak's shield, if it has one
  /// (core/rewards.dart), and the player is told.
  Future<void> _useShield() async {
    if (!await _stats.useStreakShield(_today) || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 6),
          content: Text(AppStrings.shieldUsed),
        ),
      );
    });
  }

  /// Back on the home screen after playing: shows the badges just earned
  /// and the mascot parts just opened. Returns whether there were any.
  Future<bool> _showNewBadges() async {
    if (!mounted) return false;
    // Something else is on top (an invite opened a room): badges stay
    // earned and are on their screen; parts wait for the next time.
    final onTop = ModalRoute.of(context)?.isCurrent ?? false;
    final fresh = await _stats.earnBadges(
      _stats.playerRecord(mascotDesigned: widget.settings.mascotCode != null),
    );
    _leaderboard?.syncProfile().ignore();
    final backup = widget.backup;
    backup?.save().whenComplete(() {
      if (backup.place != BackupPlace.here) _backupMoment();
    }).ignore();
    final parts = onTop
        ? await unlockMascotParts(_stats, _leaderboard)
        : const <MascotPart>[];
    if ((fresh.isEmpty && parts.isEmpty) || !mounted) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    Sounds.play(Sfx.good);
    await showNewAchievements(
      context,
      fresh,
      parts: parts,
      look: widget.settings.mascot,
      onSeeAll: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AchievementsScreen(
            record: _stats.playerRecord(
              mascotDesigned: widget.settings.mascotCode != null,
            ),
            earned: _stats.earnedBadges,
          ),
        ),
      ),
      onWear: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MascotScreen(
            settings: widget.settings,
            stats: _stats,
            leaderboard: _leaderboard,
            fresh: {for (final p in parts) p.id},
          ),
        ),
      ),
    );
    return true;
  }

  /// After a finished daily set, now and then: the store's own rating
  /// dialog (core/review_policy.dart).
  void _maybeAskReview(int day) {
    if (!mounted ||
        !shouldAskReview(
          completedDays: _stats.completedDays.length,
          points: totalPoints(_stats.dailyResults(day)),
          today: day,
          lastAsked: _stats.reviewAskedDay,
        )) {
      return;
    }
    _stats.markReviewAsked(day).ignore();
    requestStoreReview().ignore();
  }

  /// [day]'s answers from the history, in the set's order; [late] adds
  /// those given after the day.
  Future<List<RoundAnswer>> _answersOf(int day, {bool late = false}) async {
    final entries = {
      for (final e in _stats.history)
        if (e.mode == AnswerMode.daily || late && e.mode == AnswerMode.past)
          e.questionId: e,
    };
    try {
      return [
        for (final q in await _repository.dailySet(day))
          if (entries[q.id] case final e?) RoundAnswer.fromHistory(e, q),
      ];
    } on Object {
      return const []; // the summary does without
    }
  }

  /// Everyone's results on [day], once this player's own are in.
  Future<DayCommunity?> _communityOf(int day) async {
    await _leaderboard?.submit(day);
    return _leaderboard?.fetchCommunity(day);
  }

  /// Opens the room of an invite link the app was opened with, on top of
  /// whatever is on screen (nothing in play is left).
  void _openInvite() {
    final invites = widget.invites;
    if (!mounted || invites == null || invites.pending == null) return;
    final invite = invites.take()!;
    if (_leaderboard?.isAvailable != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.inviteUnavailable(invite.code))),
      );
      return;
    }
    switch (invite.kind) {
      case InviteKind.duel:
        _openDuel(code: invite.code);
      case InviteKind.tournament:
        _openTournament(code: invite.code);
    }
  }

  /// A match left behind whose time to go back ran out while the app was
  /// closed: forget it, and say so for a duel (the opponent won).
  void _checkPending() {
    final pending = widget.pending;
    final match = pending?.current;
    if (match == null || match.isLive(DateTime.now())) return;
    pending!.clear();
    if (match.kind != PendingKind.duel) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.pendingDuelExpired)),
      );
    });
  }

  /// Back to the match left behind, with the player's secret.
  Future<void> _rejoin(PendingMatch match) async {
    final rule = _ruleOn(_today);
    final again = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => switch (match.kind) {
          PendingKind.duel => DuelScreen(
            service: _duels,
            repository: _repository,
            stats: _stats,
            code: match.code,
            name: match.name,
            rejoin: match.rejoin,
            pending: widget.pending,
            rule: rule,
          ),
          PendingKind.tournament => TournamentScreen(
            service: _tournaments,
            repository: _repository,
            stats: _stats,
            code: match.code,
            name: match.name,
            rejoin: match.rejoin,
            pending: widget.pending,
            rule: rule,
          ),
        },
      ),
    );
    if (again == true && mounted && match.kind == PendingKind.duel) {
      _openDuel();
    } else {
      await _showNewBadges();
    }
  }

  /// Gives the match up: a duel ends now with the opponent winning; a
  /// tournament goes on without the player.
  void _giveUp(PendingMatch match) {
    widget.pending?.clear(rejoin: match.rejoin);
    if (match.kind == PendingKind.duel) {
      _duels
          .resign(code: match.code, rejoin: match.rejoin, name: match.name)
          .ignore();
    }
  }

  /// A cleared app: the server may know this device's account and that
  /// today's set was already played here.
  Future<void> _checkDevice() async {
    final restored = await _leaderboard?.checkDevice(_today) ?? false;
    if (!restored) return;
    await syncUserName(widget.settings, _leaderboard);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.leaderboardRestored(_leaderboard!.account!.nickname),
        ),
      ),
    );
  }

  bool _joining = false;

  /// A new player whose name could not be sent when it was chosen joins
  /// the leaderboard now (see [LeaderboardStore.joinPending]).
  Future<void> _joinPending() async {
    final store = _leaderboard;
    final name = widget.settings.userName;
    if (_joining ||
        !mounted ||
        store == null ||
        name == null ||
        !store.isAvailable ||
        !store.joinPending ||
        store.refusedName == name) {
      return;
    }
    _joining = true;
    String? word;
    try {
      final restored = await store.join(name);
      final nickname = store.account?.nickname ?? name;
      await widget.settings.adoptUserName(nickname);
      store.submitPending(_today).ignore();
      if (restored && nickname != name) {
        word = AppStrings.leaderboardRestored(nickname);
      }
    } on LeaderboardException catch (e) {
      // Offline: the next launch or return to the app tries again.
      if (isNameRefused(e.failure)) {
        await store.joinLater(refused: name);
        await widget.settings.freeNameChange();
        word = AppStrings.joinNameRefused;
      }
    } finally {
      _joining = false;
    }
    if (word == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(word)));
  }

  /// What the new year, then the new month, has to show: one after the
  /// other on 1 January.
  Future<void> _announcements() async {
    await _newYear();
    await _monthEnd();
    await _profileNotice();
    _leaderboard?.syncProfile().ignore();
    await _eidGift();
    await _checkBackup();
  }

  /// On a first launch the server's address comes with the manifest, a
  /// moment after the screen.
  late bool _hadServer = _leaderboard?.isAvailable ?? false;
  void _serverArrived() {
    final has = _leaderboard?.isAvailable ?? false;
    if (has && !_hadServer) _checkBackup();
    _hadServer = has;
  }

  /// Asks whether the progress still lives on this phone, sends what the
  /// backup misses, and shows what there is to say.
  Future<void> _checkBackup() async {
    final backup = widget.backup;
    if (backup == null) return;
    await backup.check();
    await backup.save();
    await _backupMoment();
  }

  bool _inBackupMoment = false;
  bool _copyPutOff = false;

  /// The name and the tour come first; see [_firstLaunchTour].
  bool _firstLaunchDone = false;

  /// One thing at a time, and only on a free home screen: a move that came
  /// through, progress that left or was copied here, a backup this phone
  /// had before, or the one question whether to back up.
  Future<void> _backupMoment() async {
    final backup = widget.backup;
    if (backup == null || _inBackupMoment || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _inBackupMoment = true;
    try {
      if (backup.arrivedLate) {
        backup.arrivedLate = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.transferArrived)),
        );
      }
      switch (backup.place) {
        case BackupPlace.copied when _copyPutOff:
          return;
        case BackupPlace.moved || BackupPlace.copied:
          final answered = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) =>
                  AwayScreen(backup: backup, settings: widget.settings),
            ),
          );
          _copyPutOff = answered != true;
          return;
        case BackupPlace.here:
      }
      final fresh =
          _stats.answered == 0 &&
          _stats.mathAnswered == 0 &&
          _stats.completedDays.isEmpty;
      if (fresh) {
        if (!_firstLaunchDone) return;
        final found = await backup.offer();
        if (found == null || !mounted) return;
        if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
        await _openTransfer(found: found);
      } else if (!backup.asked &&
          !backup.isOn &&
          backup.isAvailable &&
          widget.settings.tourSeen(TourPart.home)) {
        if (!mounted) return;
        await showBackupQuestion(context, backup, widget.settings);
      }
    } finally {
      _inBackupMoment = false;
    }
  }

  Future<void> _openTransfer({BackupPreview? found}) async {
    final backup = widget.backup;
    if (backup == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransferScreen(
          backup: backup,
          settings: widget.settings,
          found: found,
        ),
      ),
    );
    if (!mounted) return;
    _leaderboard?.submitPending(_today).ignore();
    _leaderboard?.refreshFirsts().ignore();
  }

  /// Opening the app during bayram is all its mascot parts ask for. Told at
  /// once on a free screen; otherwise after the next game, or next launch.
  Future<void> _eidGift() async {
    if (widget.season?.value.season != Season.eid) return;
    final first = !_stats.eidVisited;
    await _stats.markEidVisited(_today);
    if (!first) return;
    if (!mounted || !widget.settings.tourSeen(TourPart.home)) return;
    await _showNewBadges();
  }

  /// A player who joined before profiles could be opened hears of it once,
  /// before anything of theirs is sent. Waits for a free screen like
  /// [_monthEnd].
  Future<void> _profileNotice() async {
    final store = _leaderboard;
    if (store == null || !store.profileNoticeDue || !mounted) return;
    final onTop = ModalRoute.of(context)?.isCurrent ?? false;
    if (!onTop || !widget.settings.tourSeen(TourPart.home)) return;
    await showProfileNotice(context, store);
  }

  /// "Yılın Enleri" of the year that just ended, once, to everyone (joined
  /// or not). Waits for a free screen like [_monthEnd].
  Future<void> _newYear() async {
    final store = _leaderboard;
    final awards = await store?.newAwards(DateTime.now());
    if (awards == null || !mounted) return;
    final onTop = ModalRoute.of(context)?.isCurrent ?? false;
    if (!onTop || !widget.settings.tourSeen(TourPart.home)) return;
    await store!.markAwardsSeen(awards.year!);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => YearAwardsScreen(store: store, announcement: awards),
      ),
    );
    // A medal opens a part of the mascot.
    await _showNewBadges();
  }

  /// A month just ended in which the player played ranked duels: their
  /// card and the final table, once. Waits while something else is on
  /// screen (the tour, an update notice) and tries again next launch.
  Future<void> _monthEnd() async {
    final ranked = widget.ranked;
    if (ranked == null) return;
    final tables = await ranked.monthEndRecap();
    if (tables.isEmpty || !mounted) return;
    // Not over the first-launch tour, a dialog or another screen.
    final onTop = ModalRoute.of(context)?.isCurrent ?? false;
    if (!onTop || !widget.settings.tourSeen(TourPart.home)) return;
    await ranked.markRecapShown(tables.first.month);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonthEndScreen(
          tables: tables,
          look: widget.settings.mascot,
          leaderboard: _leaderboard,
        ),
      ),
    );
  }

  /// [day]'s set was played on this device before its data was cleared, or
  /// as an earlier day's set (the phone's date was ahead): its answers are
  /// known, so it cannot count today.
  bool _playedBefore(int day) =>
      _stats.playedLate(day) ||
      (_stats.dailyResults(day).isEmpty &&
          (_leaderboard?.playedOnDevice(day) ?? false));

  /// Earlier days with a set left to play, newest first.
  List<int> _openPastSets(int today) => [
    for (final d in _stats.unplayedDays(today))
      if (!(_leaderboard?.playedOnDevice(d) ?? false)) d,
  ];

  Future<void> _offerUpdate() async {
    if (HomeScreen.updateOffered || !mounted) return;
    if (!updateAvailable(widget.latestAppBuild?.call())) return;
    HomeScreen.updateOffered = true;
    final update = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.system_update_rounded),
        title: const Text(AppStrings.updateTitle),
        content: const Text(AppStrings.updateBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.updateLater),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.updateNow),
          ),
        ],
      ),
    );
    if (update != true || !mounted) return;
    if (!await widget.openStore() && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.updateStoreMissing)),
      );
    }
  }

  /// The scoring rule of [day]'s daily set and duels, from the manifest's
  /// switch days (the leaderboard server reads the same).
  ScoreRule _ruleOn(int day) => ruleOn(
    day,
    v2Day: widget.scoringV2Day?.call(),
    v3Day: widget.scoringV3Day?.call(),
  );

  // Read on every build, so the screen rolls over at midnight on resume.
  int get _today => dayIndexFor(widget.now());

  /// Under the title: what the game is about, or the season's day.
  String get _tagline {
    final today = widget.season?.value ?? SeasonDay.none;
    return switch (today.season) {
      Season.none => AppStrings.taglineHome,
      Season.ramadan => AppStrings.ramadanDay(today.day),
      Season.eid => AppStrings.eidDay(today.day),
    };
  }

  Future<void> _guarded(Future<void> Function() action) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(AppStrings.loadError)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _playDaily() => _guarded(() async {
    final day = _today;
    if (_playedBefore(day)) return;
    final done = _stats.dailyResults(day).length;
    final remaining = (await _repository.dailySet(day)).skip(done).toList();
    if (!mounted || remaining.isEmpty) return;
    final answers = await Navigator.of(context).push<List<RoundAnswer>>(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          settings: widget.settings,
          questions: remaining,
          rule: _ruleOn(day),
          alreadyAnswered: done,
          startQuestion: (position) =>
              _stats.startDailyQuestion(day, position, DateTime.now()),
          hint: DailyHint(
            available: () => _stats.hintAvailable(day),
            usedOn: () => _stats.hintedQuestion(day),
            use: (q) => _stats.useHint(day, q.id).ignore(),
          ),
          onLocked: (a) {
            _stats.recordAnswer(
              questionId: a.question.id,
              category: a.question.category,
              outcome: a.outcome,
              dailyDay: day,
              points: a.points,
              calibrated: _stats.hintedQuestion(day) != a.question.id,
            );
            _stats.addHistory(a.toHistory(AnswerMode.daily));
            // Kept on the device; sent only after joining the leaderboard.
            _leaderboard?.recordDailyInterval(day, (
              questionId: a.question.id,
              low: a.low,
              high: a.high,
            ));
          },
        ),
      ),
    );
    if (!mounted || answers == null || !_stats.isDayComplete(day)) return;
    Sounds.play(Sfx.done);
    await _showDaySummary(day);
    final badges = await _showNewBadges();
    final reminder = await _offerReminder();
    // The rating waits for a day with nothing else to say.
    if (!badges && !reminder) _maybeAskReview(day);
  });

  /// Ramazan's own five questions: timed and resumed like the daily set,
  /// but outside its score, streak and leaderboard. A finished set shows
  /// its summary again.
  Future<void> _playRamadan() => _guarded(() async {
    final ramadanDay = _ramadanDay;
    if (ramadanDay == null) return;
    final day = _today;
    final questions = _ramadan[ramadanDay - 1];
    final done = _stats.ramadanResults(day).length;
    if (done >= questions.length) {
      await _showRamadanSummary(day, ramadanDay);
      return;
    }
    final answers = await Navigator.of(context).push<List<RoundAnswer>>(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          settings: widget.settings,
          questions: questions.skip(done).toList(),
          alreadyAnswered: done,
          startQuestion: (position) =>
              _stats.startRamadanQuestion(day, position, DateTime.now()),
          onLocked: (a) {
            _stats.recordAnswer(
              questionId: a.question.id,
              category: a.question.category,
              outcome: a.outcome,
              points: a.points,
            );
            _stats.recordRamadanAnswer(
              day,
              ramadanDay: ramadanDay,
              points: a.points,
              hit: a.hit,
            );
            _stats.addHistory(a.toHistory(AnswerMode.ramadan));
          },
        ),
      ),
    );
    if (!mounted || answers == null) return;
    Sounds.play(Sfx.done);
    await _showRamadanSummary(day, ramadanDay);
    await _showNewBadges();
  });

  Future<void> _openPastDays() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PastDaysScreen(
        stats: _stats,
        today: _today,
        open: _openPastSets,
        onPlay: _playPast,
      ),
    ),
  );

  /// An earlier [day]'s set: timed, resumed and scored by its day's rule
  /// like the daily set, but outside its score, streak and leaderboard. A
  /// finished one shows its summary again.
  Future<void> _playPast(int day) => _guarded(() async {
    if (day >= _today || _stats.isDayComplete(day)) return;
    final set = await _repository.dailySet(day);
    final done = _stats.pastResults(day).length;
    if (!mounted || set.isEmpty) return;
    if (done < set.length) {
      final answers = await Navigator.of(context).push<List<RoundAnswer>>(
        MaterialPageRoute(
          builder: (_) => GameScreen(
            settings: widget.settings,
            questions: set.skip(done).toList(),
            rule: _ruleOn(day),
            alreadyAnswered: done,
            startQuestion: (position) =>
                _stats.startPastQuestion(day, position, DateTime.now()),
            onLocked: (a) {
              _stats.recordAnswer(
                questionId: a.question.id,
                category: a.question.category,
                outcome: a.outcome,
                points: a.points,
                // Free play or a duel may have shown its answer already.
                calibrated: !_stats.seenIds.contains(a.question.id),
              );
              _stats.recordPastAnswer(day, points: a.points, hit: a.hit);
              _stats.addHistory(a.toHistory(AnswerMode.past));
            },
          ),
        ),
      );
      if (!mounted || answers == null) return;
      Sounds.play(Sfx.done);
    }
    final community = _leaderboard?.fetchCommunity(day);
    final answers = await _answersOf(day, late: true);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<SummaryAction>(
        builder: (_) => SummaryScreen(
          mascot: widget.settings.mascot,
          results: _stats.pastResults(day),
          answers: answers,
          community: community,
          hits: _stats.hits,
          answered: _stats.answered,
          pastDay: day,
          tomorrow: null,
        ),
      ),
    );
  });

  Future<void> _showRamadanSummary(int day, int ramadanDay) async {
    final entries = {
      for (final e in _stats.history)
        // A set may run past midnight; last year's has the same ids.
        if (e.mode == AnswerMode.ramadan &&
            dayIndexFor(e.at) - day >= 0 &&
            dayIndexFor(e.at) - day <= 1)
          e.questionId: e,
    };
    await Navigator.of(context).push(
      MaterialPageRoute<SummaryAction>(
        builder: (_) => SummaryScreen(
          mascot: widget.settings.mascot,
          results: _stats.ramadanResults(day),
          answers: [
            for (final q in _ramadan[ramadanDay - 1])
              if (entries[q.id] case final e?) RoundAnswer.fromHistory(e, q),
          ],
          hits: _stats.hits,
          answered: _stats.answered,
          ramadanDay: ramadanDay,
          tomorrow: ramadanDay < _ramadan.length
              ? AppStrings.ramadanTomorrow
              : null,
        ),
      ),
    );
  }

  /// After the first finished set, once: explains the daily reminder
  /// before the phone's own permission question. Not needed where
  /// notifications are allowed already (Android 12 and older). True when
  /// it was shown.
  Future<bool> _offerReminder() async {
    final reminders = Reminders.instance;
    final settings = widget.settings;
    if (reminders == null || !settings.reminderOn || settings.reminderAsked) {
      return false;
    }
    if (await reminders.checkAllowed()) return false;
    // The leaderboard or another screen is on top: after the next set.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    await settings.markReminderAsked();
    if (!mounted) return true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.notifications_active_rounded),
        title: const Text(AppStrings.reminderOfferTitle),
        content: Text(
          AppStrings.reminderOffer(AppStrings.clock(settings.reminderMinutes)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.reminderOfferNo),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.reminderOfferYes),
          ),
        ],
      ),
    );
    if (yes == true) {
      await reminders.requestOrOpenSettings();
    } else if (yes == false) {
      await settings.setReminderOn(false);
    }
    return true;
  }

  Future<void> _showDaySummary(int day) async {
    // Sends the score too, whatever becomes of the summary.
    final community = _communityOf(day);
    final answers = await _answersOf(day);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<SummaryAction>(
        builder: (_) => SummaryScreen(
          mascot: widget.settings.mascot,
          results: _stats.dailyResults(day),
          answers: answers,
          community: community,
          sent: _leaderboard?.joined ?? false,
          hits: _stats.hits,
          answered: _stats.answered,
          dayIndex: day,
          onLeaderboard: _leaderboard?.isAvailable == true
              ? () => _openLeaderboard(day)
              : null,
        ),
      ),
    );
  }

  void _openLeaderboard(int day) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LeaderboardScreen(
        store: _leaderboard!,
        ranked: widget.ranked,
        settings: widget.settings,
        day: day,
        dayDone: _stats.isDayComplete(day),
      ),
    ),
  );

  Future<void> _playFree() async {
    await _freeRounds();
    await _showNewBadges();
  }

  Future<void> _freeRounds() => _guarded(() async {
    // Free play loops: round → summary → new round, until "Ana ekran".
    while (mounted) {
      final distance = await _repository.distanceQuestions();
      final pool = await _repository.freePlayPool(_today);
      final inBank = DistanceQuestions.pairIdsIn(pool);
      final round = buildFreeRound(
        bankPool: pool,
        generators: [
          (rng, accept) => distance.pick(
            rng,
            accept: (q, _, _) => !inBank.contains(q.id) && accept(q),
          ),
          for (final family in computedBankFamilies)
            bankGenerator(pool, family),
        ],
        seen: _stats.seenIds,
        rng: _rng,
      );
      if (!mounted) return;
      if (round.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppStrings.freePlayEmpty)));
        return;
      }
      final answers = await Navigator.of(context).push<List<RoundAnswer>>(
        MaterialPageRoute(
          builder: (_) => GameScreen(
            settings: widget.settings,
            questions: round,
            onLocked: (a) {
              _stats.recordAnswer(
                questionId: a.question.id,
                category: a.question.category,
                outcome: a.outcome,
                points: a.points,
              );
              _stats.addHistory(a.toHistory(AnswerMode.free));
            },
          ),
        ),
      );
      if (!mounted || answers == null) return;
      _stats.recordFreeRound().ignore();
      Sounds.play(Sfx.done);
      final action = await Navigator.of(context).push<SummaryAction>(
        MaterialPageRoute(
          builder: (_) => SummaryScreen(
            mascot: widget.settings.mascot,
            results: [for (final a in answers) (points: a.points, hit: a.hit)],
            answers: answers,
            hits: _stats.hits,
            answered: _stats.answered,
          ),
        ),
      );
      if (action != SummaryAction.newRound) return;
      // Now and then an interstitial between two rounds (ad_policy.dart).
      await Ads.instance.betweenRounds();
    }
  });

  /// Math mode: basic or further on, then rounds of five generated
  /// questions, 30 s each, until "Ana ekran". Answers count in math's own
  /// calibration only and may come again.
  Future<void> _playMath() async {
    await _mathRounds();
    await _showNewBadges();
  }

  Future<void> _mathRounds() => _guarded(() async {
    final tier = await Navigator.of(context).push<MathTier>(
      MaterialPageRoute(
        builder: (_) => MathModeScreen(look: widget.settings.mathLook),
      ),
    );
    if (tier == null) return;
    while (mounted) {
      final round = [
        for (final p in mathRound(_rng.nextInt(1 << 31), tiers: {tier}))
          mathQuestion(p),
      ];
      if (!mounted) return;
      final answers = await Navigator.of(context).push<List<RoundAnswer>>(
        MaterialPageRoute(
          builder: (_) => MathThemed(
            look: widget.settings.mathLook,
            child: GameScreen(
              settings: widget.settings,
              questions: round,
              startQuestion: (_) => DateTime.now(),
              timeLimit: mathTimeLimit,
              scale: mathScaleOf,
              minPoints: mathMinPoints,
              onLocked: (a) {
                _stats.recordMathAnswer(hit: a.hit);
                _stats.addHistory(a.toHistory(AnswerMode.math));
              },
            ),
          ),
        ),
      );
      if (!mounted || answers == null) return;
      Sounds.play(Sfx.done);
      final action = await Navigator.of(context).push<SummaryAction>(
        MaterialPageRoute(
          builder: (_) => MathThemed(
            look: widget.settings.mathLook,
            child: SummaryScreen(
              mascot: widget.settings.mascot,
              results: [
                for (final a in answers) (points: a.points, hit: a.hit),
              ],
              answers: answers,
              hits: _stats.mathHits,
              answered: _stats.mathAnswered,
              roundLabel: AppStrings.mathRoundLabel,
              calibrationTitle: AppStrings.mathCalibration,
              math: true,
            ),
          ),
        ),
      );
      if (action != SummaryAction.newRound) return;
      // Now and then an interstitial between two rounds (ad_policy.dart).
      await Ads.instance.betweenRounds();
    }
  });

  late final _duels = DuelService(
    serviceUri: () => _leaderboard?.serviceUri,
    look: () => widget.settings.mascotCode,
    // Random opponents' duels count for the monthly table when joined.
    account: () => switch (_leaderboard?.account) {
      final a? => (id: a.id, token: a.token),
      null => null,
    },
  );
  late final _tournaments = TournamentService(
    serviceUri: () => _leaderboard?.serviceUri,
    look: () => widget.settings.mascotCode,
  );

  Future<String?>? _nameAsk;

  /// The player's name, asked for on the spot when there is none. One
  /// sheet at a time: an invite that arrives while it is open waits for
  /// the same answer.
  Future<String?> _askName({
    bool firstLaunch = false,
    VoidCallback? onTransfer,
  }) => _nameAsk ??= askUserName(
    context,
    widget.settings,
    _leaderboard,
    firstLaunch: firstLaunch,
    onTransfer: onTransfer,
  ).whenComplete(() => _nameAsk = null);

  /// Before a duel or a tournament. Without a name the player stays here,
  /// except for an invite: its [code] must not be lost, so the screen
  /// opens with it and waits for a name there.
  Future<bool> _readyToPlay(String? code) async {
    final name = await _askName();
    return mounted && (name != null || code != null);
  }

  Future<void> _openTournament({String? code}) async {
    if (!await _readyToPlay(code) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TournamentEntryScreen(
          code: code,
          service: _tournaments,
          repository: _repository,
          stats: _stats,
          settings: widget.settings,
          leaderboard: _leaderboard,
          pending: widget.pending,
          rule: _ruleOn(_today),
        ),
      ),
    );
    await _showNewBadges();
  }

  Future<void> _openDuel({bool math = false, String? code}) async {
    if (!await _readyToPlay(code) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DuelLobbyScreen(
          code: code,
          math: math,
          service: _duels,
          repository: _repository,
          stats: _stats,
          settings: widget.settings,
          leaderboard: _leaderboard,
          pending: widget.pending,
          rule: _ruleOn(_today),
        ),
      ),
    );
    await _showNewBadges();
  }

  Future<void> _openSettings() async {
    final replay = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          settings: widget.settings,
          leaderboard: _leaderboard,
          onProfile: _openProfile,
          backup: widget.backup,
        ),
      ),
    );
    // "Tanıtımı yeniden oynat": settings closed itself for it.
    if (replay == true && mounted) await _tour();
  }

  /// The profile; designing the mascot there may earn its badge.
  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          settings: widget.settings,
          stats: _stats,
          leaderboard: _leaderboard,
        ),
      ),
    );
    // Back in Settings, when opened from there: the next time home, then.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      await _showNewBadges();
    }
  }

  final _tourDay = GlobalKey();
  final _tourDuel = GlobalKey();
  final _tourFree = GlobalKey();
  final _tourMath = GlobalKey();
  final _tourCup = GlobalKey();
  final _tourProfile = GlobalKey();
  final _tourBoard = GlobalKey();
  final _tourStats = GlobalKey();
  final _tourSettings = GlobalKey();

  /// The first launch asks for a name, then shows the home screen around,
  /// each once. Players from before the tour (they have answers) get
  /// neither.
  Future<void> _firstLaunchTour() async {
    await _firstLaunchName();
    if (!mounted) return;
    await _maybeTour();
    _firstLaunchDone = true;
    _backupMoment().ignore();
    // Ads ask for consent (a form in the EEA and the UK) only after the
    // tour, so the two never cover each other.
    if (mounted) Ads.instance.start().ignore();
  }

  /// Asks a new player for a name, once; it can be put off.
  Future<void> _firstLaunchName() async {
    final settings = widget.settings;
    if (settings.nameAsked ||
        settings.userName != null ||
        settings.tourSeen(TourPart.home) ||
        _stats.answered > 0 ||
        _stats.mathAnswered > 0) {
      return;
    }
    // After the screen's own entrance.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    // Something on top (an invite, the update notice): next launch then.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    await settings.markNameAsked();
    if (!mounted) return;
    var transfer = false;
    await _askName(
      firstLaunch: true,
      onTransfer: widget.backup == null ? null : () => transfer = true,
    );
    if (transfer && mounted) await _openTransfer();
  }

  Future<void> _maybeTour() async {
    final settings = widget.settings;
    Ads.instance.noteFirstSeen().ignore();
    if (settings.tourSeen(TourPart.home)) return;
    if (_stats.answered > 0 || _stats.mathAnswered > 0) {
      await settings.markAllToursSeen();
      return;
    }
    await _tour();
  }

  Future<void> _tour() async {
    // After the screen's own entrance.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    // Something on top (the update notice): next launch then.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    await widget.settings.markTourSeen(TourPart.home);
    if (!mounted) return;
    final outcome = await showCoachTour(context, [
      const CoachStep(
        title: AppStrings.tourWelcomeTitle,
        body: AppStrings.tourWelcome,
      ),
      CoachStep(
        target: _tourDay,
        title: AppStrings.tourDayTitle,
        body: AppStrings.tourDay,
      ),
      CoachStep(
        target: _tourDuel,
        title: AppStrings.tourDuelTitle,
        body: AppStrings.tourDuel,
      ),
      CoachStep(
        target: _tourFree,
        title: AppStrings.tourFreeTitle,
        body: AppStrings.tourFree,
      ),
      CoachStep(
        target: _tourMath,
        title: AppStrings.tourMathTitle,
        body: AppStrings.tourMath,
      ),
      CoachStep(
        target: _tourCup,
        title: AppStrings.tourCupTitle,
        body: AppStrings.tourCup,
      ),
      CoachStep(
        target: _tourProfile,
        title: AppStrings.tourProfileTitle,
        body: AppStrings.tourProfile,
      ),
      CoachStep(
        target: _tourBoard,
        title: AppStrings.tourBoardTitle,
        body: AppStrings.tourBoard,
      ),
      CoachStep(
        target: _tourStats,
        title: AppStrings.tourStatsTitle,
        body: AppStrings.tourStats,
      ),
      CoachStep(
        target: _tourSettings,
        title: AppStrings.tourSettingsTitle,
        body: AppStrings.tourSettings,
      ),
    ], look: widget.settings.mascot);
    // Left: the parts in the game are not shown either.
    if (outcome == CoachOutcome.skipped) {
      await widget.settings.markAllToursSeen();
    }
  }

  Future<void> _openStats() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StatsScreen(
          stats: _stats,
          today: _today,
          repository: _repository,
          onPastDays: _openPastDays,
        ),
      ),
    );
    await _showNewBadges(); // earlier days' sets may have earned some
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            _stats,
            ?_leaderboard,
            ?widget.pending,
            ?widget.season,
          ]),
          builder: (context, _) {
            final today = _today;
            final results = _stats.dailyResults(today);
            final finished = _stats.isDayComplete(today);
            final playedBefore = _playedBefore(today);
            final hasDuel = _leaderboard?.isAvailable == true;
            final streak = _stats.streak(today);
            final shield = _stats.streakShield(today);
            final seasonDay = widget.season?.value ?? SeasonDay.none;
            final mahya = seasonDay.season == Season.ramadan
                ? AppStrings.mahya(seasonDay.day)
                : const <String>[];
            final event = _ramadanDay == null
                ? null
                : _stats.ramadanResults(today);
            final playRamadan = _loading ? null : _playRamadan;
            final eventDone = event != null && event.length >= questionsPerDay;
            final left = widget.pending?.current;
            final pending = left != null && left.isLive(DateTime.now())
                ? left
                : null;
            // Scrolls only when the screen is too short for everything;
            // otherwise the main card takes up the spare height.
            return LayoutBuilder(
              builder: (context, constraints) {
                // Smaller beside Ramazan's card, so everything still fits.
                final mascotSize =
                    (constraints.maxHeight * (event == null ? 0.2 : 0.15))
                        .clamp(96.0, 150.0);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                ProfileButton(
                                  key: _tourProfile,
                                  settings: widget.settings,
                                  onTap: _openProfile,
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 10,
                                      right: 4,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            AppStrings.appName,
                                            style: textTheme.headlineMedium
                                                ?.copyWith(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -1,
                                                  height: 1.1,
                                                ),
                                          ),
                                        ),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _tagline,
                                            softWrap: false,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                                  color: theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_leaderboard?.isAvailable == true) ...[
                                  IconButton.filledTonal(
                                    key: _tourBoard,
                                    onPressed: () => _openLeaderboard(today),
                                    tooltip: AppStrings.leaderboard,
                                    icon: const Icon(
                                      Icons.emoji_events_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                IconButton.filledTonal(
                                  key: _tourStats,
                                  onPressed: _openStats,
                                  tooltip: AppStrings.stats,
                                  icon: const Icon(Icons.bar_chart_rounded),
                                ),
                                const SizedBox(width: 4),
                                IconButton.filledTonal(
                                  key: _tourSettings,
                                  onPressed: _openSettings,
                                  tooltip: AppStrings.settings,
                                  icon: const Icon(Icons.settings_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (pending != null) ...[
                              _PendingMatchCard(
                                match: pending,
                                onJoin: () => _rejoin(pending),
                                onGiveUp: () => _giveUp(pending),
                                onExpired: () => widget.pending?.clear(
                                  rejoin: pending.rejoin,
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_stats.streakSaveDay(today) case final saveDay?)
                              _StreakSaveCard(
                                days: _stats.streak(saveDay),
                                onEarned: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  await _stats.saveStreakDay(saveDay);
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(AppStrings.streakSaved),
                                    ),
                                  );
                                },
                              ),
                            if (finished) ...[
                              if (eventDone)
                                // Both sets done: side by side.
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: _SetDoneTile(
                                          title: AppStrings.todayDoneShort,
                                          results: results,
                                          colors: SeasonLook.from(context).hero,
                                          onShare: _loading
                                              ? null
                                              : () => _showDaySummary(today),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _SetDoneTile(
                                          title: AppStrings.ramadanSetDone,
                                          results: event,
                                          colors: SeasonLook.from(context)
                                              .event,
                                          onShare: playRamadan,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                _TodayDoneStrip(
                                  results: results,
                                  streak: streak,
                                  shield: shield.earned && !shield.used,
                                  onShare: _loading
                                      ? null
                                      : () => _showDaySummary(today),
                                ),
                              if (_openPastSets(today) case final open
                                  when open.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _PastDaysRow(
                                  count: open.length,
                                  onTap: _loading
                                      ? null
                                      : () async {
                                          await _openPastDays();
                                          await _showNewBadges();
                                        },
                                ),
                              ],
                              const SizedBox(height: 12),
                              // The next thing to play is the main card now:
                              // Ramazan's set, then free play; the duel sits
                              // below it.
                              if (event != null && !eventDone) ...[
                                Expanded(
                                  child: _RamadanHero(
                                    results: event,
                                    mahya: mahya,
                                    mascotSize: mascotSize,
                                    onPlay: playRamadan,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _ModeTileRow(
                                  children: [
                                    if (hasDuel) ...[
                                      Expanded(
                                        key: _tourDuel,
                                        child: _DuelTile(
                                          onTap: _loading ? null : _openDuel,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Expanded(
                                      key: _tourFree,
                                      child: _FreePlayTile(
                                        onTap: _loading ? null : _playFree,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                Expanded(
                                  key: _tourFree,
                                  child: _FreePlayHero(
                                    mahya: mahya,
                                    mascotSize: mascotSize,
                                    onPlay: _loading ? null : _playFree,
                                  ),
                                ),
                                if (hasDuel) ...[
                                  const SizedBox(height: 12),
                                  _ModeTileRow(
                                    children: [
                                      Expanded(
                                        key: _tourDuel,
                                        child: _DuelTile(
                                          onTap: _loading ? null : _openDuel,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ] else ...[
                              Expanded(
                                key: _tourDay,
                                child: _TodayCard(
                                  results: results,
                                  today: today,
                                  streak: streak,
                                  mascotSize: mascotSize,
                                  playedBefore: playedBefore,
                                  mahya: mahya,
                                  onPlay: _loading || playedBefore
                                      ? null
                                      : _playDaily,
                                ),
                              ),
                              if (!playedBefore && results.isEmpty)
                                _HintOffer(
                                  ready: _stats.hintAvailable(today),
                                  onEarned: () async {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    await _stats.grantHint(today);
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(AppStrings.hintGranted),
                                      ),
                                    );
                                  },
                                ),
                              if (event != null) ...[
                                const SizedBox(height: 12),
                                _RamadanCard(
                                  results: event,
                                  onPlay: playRamadan,
                                ),
                              ],
                              const SizedBox(height: 12),
                              _ModeTileRow(
                                children: [
                                  if (hasDuel) ...[
                                    Expanded(
                                      key: _tourDuel,
                                      child: _DuelTile(
                                        onTap: _loading ? null : _openDuel,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    key: _tourFree,
                                    child: _FreePlayTile(
                                      onTap: _loading ? null : _playFree,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            _ModeTileRow(
                              children: [
                                Expanded(
                                  key: _tourMath,
                                  child: _MathTile(
                                    onTap: _loading ? null : _playMath,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  key: _tourCup,
                                  // Tournaments need the server, like duels.
                                  child: hasDuel
                                      ? _TournamentTile(
                                          onTap: _loading
                                              ? null
                                              : _openTournament,
                                        )
                                      : const _SoonTile(
                                          icon: Icons.military_tech_rounded,
                                          title: AppStrings.modeTournament,
                                        ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// A big card with the mascot peeking over its main button.
class _MascotCard extends StatelessWidget {
  const _MascotCard({
    required this.colors,
    required this.mascotSize,
    required this.children,
    required this.button,
    this.footer,
    this.mahya = const [],
  });

  /// Lit on the card in Ramazan.
  final List<String> mahya;

  final List<Color> colors;
  final double mascotSize;

  /// Top of the card, never covered by the mascot.
  final List<Widget> children;

  /// Sits to the mascot's left, just above [button].
  final Widget? footer;
  final Widget button;

  static const _padding = 18.0;
  static const _mascotOverlap = 10.0;
  static const _footerHeight = 22.0;

  @override
  Widget build(BuildContext context) {
    final look = SeasonLook.from(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...children,
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (look.art != SeasonArt.none)
                    Positioned.fill(
                      child: SeasonScene(
                        look: look,
                        mascotSize: mascotSize,
                        bleed: _padding,
                        mahya: mahya,
                      ),
                    ),
                  // The toga ends behind the button, painted after it.
                  Positioned(
                    right: -_padding,
                    bottom: -_mascotOverlap,
                    child: Mascot(size: mascotSize),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Spacer(),
                      // Room for the mascot, so he never covers the text.
                      // His bubble starts 16% down his square.
                      SizedBox(
                        height:
                            mascotSize * 0.84 - _mascotOverlap - _footerHeight,
                      ),
                      SizedBox(
                        height: _footerHeight,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: footer,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: double.infinity, child: button),
          ],
        ),
      ),
    );
  }
}

/// The sunny main button of a [_MascotCard].
class _SunButton extends StatelessWidget {
  const _SunButton({
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final look = SeasonLook.from(context);
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: look.button,
        foregroundColor: look.onButton,
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 28),
      label: Text(label),
    );
  }
}

/// The screen's main action until today's set is done: the date, progress
/// and the button that plays or continues it.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.results,
    required this.today,
    required this.streak,
    required this.mascotSize,
    required this.onPlay,
    this.playedBefore = false,
    this.mahya = const [],
  });

  final List<String> mahya;

  final List<QuestionResult> results;
  final int today;
  final int streak;
  final double mascotSize;
  final VoidCallback? onPlay;

  /// Played on this device before its data was cleared: locked till
  /// tomorrow.
  final bool playedBefore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final done = results.length;
    final dressed = SeasonLook.from(context).art != SeasonArt.none;
    return _MascotCard(
      mahya: mahya,
      colors: SeasonLook.from(context).hero,
      mascotSize: mascotSize,
      footer: _ProgressPips(results: results),
      button: _SunButton(
        onPressed: onPlay,
        icon: playedBefore ? Icons.lock_rounded : Icons.play_arrow_rounded,
        label: playedBefore
            ? AppStrings.todayPlayedBefore
            : done == 0
            ? AppStrings.playToday
            : AppStrings.continueToday(done, questionsPerDay),
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _DayPill(label: dayLabelWithWeekday(dateOfDay(today))),
            _StreakPill(days: streak),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          AppStrings.todayTitle,
          style: textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          playedBefore
              ? AppStrings.todayPlayedBeforeHint
              // One line in a season, to leave room for its drawing.
              : dressed
              ? AppStrings.timeLimitHint(dailyTimeLimit.inSeconds)
              : '${AppStrings.todayHint} '
                    '${AppStrings.timeLimitHint(dailyTimeLimit.inSeconds)}',
          style: textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: .85),
          ),
        ),
      ],
    );
  }
}

/// A gradient card with the season's drawing behind its content.
class _DressedCard extends StatelessWidget {
  const _DressedCard({
    required this.colors,
    required this.padding,
    required this.child,
    this.motif = SeasonMotif.none,
    this.border,
  });

  final List<Color> colors;
  final EdgeInsets padding;
  final Widget child;
  final SeasonMotif motif;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final look = SeasonLook.from(context);
    final content = Padding(padding: padding, child: child);
    return Container(
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: border,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: look.art == SeasonArt.none
          ? content
          : Stack(
              children: [
                Positioned.fill(
                  child: SeasonCardArt(look: look, motif: motif),
                ),
                content,
              ],
            ),
    );
  }
}

/// Ramazan's own five questions while today's set still waits above it.
class _RamadanCard extends StatelessWidget {
  const _RamadanCard({required this.results, required this.onPlay});

  final List<QuestionResult> results;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final look = SeasonLook.from(context);
    final done = results.length >= questionsPerDay;
    return GestureDetector(
      onTap: onPlay,
      child: _DressedCard(
        colors: look.event,
        motif: SeasonMotif.event,
        border: Border.all(color: look.glow.withValues(alpha: .55), width: 1.5),
        padding: const EdgeInsets.fromLTRB(74, 12, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.ramadanSet,
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  Text(
                    AppStrings.ramadanSetHint,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: .9),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _ProgressPips(results: results),
                ],
              ),
            ),
            CircleAvatar(
              radius: 24,
              backgroundColor: look.button,
              foregroundColor: look.onButton,
              child: Icon(
                done ? Icons.check_rounded : Icons.play_arrow_rounded,
                size: 30,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ramazan's five questions as the main card, once today's set is done.
class _RamadanHero extends StatelessWidget {
  const _RamadanHero({
    required this.results,
    required this.mahya,
    required this.mascotSize,
    required this.onPlay,
  });

  final List<QuestionResult> results;
  final List<String> mahya;
  final double mascotSize;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _MascotCard(
      colors: SeasonLook.from(context).event,
      mahya: mahya,
      mascotSize: mascotSize,
      footer: _ProgressPips(results: results),
      button: _SunButton(
        onPressed: onPlay,
        icon: Icons.play_arrow_rounded,
        label: AppStrings.ramadanSetPlay,
      ),
      children: [
        Text(
          AppStrings.ramadanSet,
          style: textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          AppStrings.ramadanSetHint,
          style: textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}

/// A finished set at half width, when two of them share the row.
class _SetDoneTile extends StatelessWidget {
  const _SetDoneTile({
    required this.title,
    required this.results,
    required this.colors,
    required this.onShare,
  });

  final String title;
  final List<QuestionResult> results;
  final List<Color> colors;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _DressedCard(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: textTheme.labelLarge?.copyWith(color: Colors.white),
                ),
              ),
              IconButton(
                onPressed: onShare,
                tooltip: AppStrings.share,
                color: Colors.white,
                icon: const Icon(Icons.share_rounded, size: 20),
              ),
            ],
          ),
          Text(
            AppStrings.scoreOutOf(totalPoints(results), maxDailyPoints),
            style: textTheme.titleLarge?.copyWith(
              color: Palette.sun,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          _ProgressPips(results: results),
        ],
      ),
    );
  }
}

/// Today's set once it is done: a slim strip with the score and share.
class _TodayDoneStrip extends StatelessWidget {
  const _TodayDoneStrip({
    required this.results,
    required this.streak,
    required this.shield,
    required this.onShare,
  });

  final List<QuestionResult> results;
  final int streak;

  /// Whether the streak has its shield (core/rewards.dart).
  final bool shield;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _DressedCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      colors: SeasonLook.from(context).hero,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.todayDone,
                  style: textTheme.labelLarge?.copyWith(color: Colors.white),
                ),
                Text(
                  AppStrings.scoreOutOf(totalPoints(results), maxDailyPoints),
                  style: textTheme.headlineSmall?.copyWith(
                    color: Palette.sun,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                _ProgressPips(results: results),
                const SizedBox(height: 10),
                _StreakPill(days: streak, shield: shield),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              backgroundColor: Colors.white.withValues(alpha: .18),
              foregroundColor: Colors.white,
              textStyle: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: onShare,
            icon: const Icon(Icons.share_rounded, size: 20),
            label: const Text(AppStrings.share),
          ),
        ],
      ),
    );
  }
}

/// The way to the earlier days' sets, once today's is done.
class _PastDaysRow extends StatelessWidget {
  const _PastDaysRow({required this.count, required this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 22,
                color: theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.pastDaysLeft(count),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The date and puzzle number on today's card.
class _DayPill extends StatelessWidget {
  const _DayPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// The streak on today's card: a flame and "3 gün seri".
class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.days, this.shield = false});

  final int days;

  /// Shows a shield after the days.
  final bool shield;

  @override
  Widget build(BuildContext context) {
    final on = days > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: on
            ? Palette.sun.withValues(alpha: .2)
            : Colors.white.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 18,
            color: on ? Palette.sun : Colors.white70,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              AppStrings.streakPill(days),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: on ? Palette.sun : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (shield) ...[
            const SizedBox(width: 6),
            const Icon(
              Icons.shield_rounded,
              size: 16,
              color: Palette.sun,
              semanticLabel: AppStrings.shieldReady,
            ),
          ],
        ],
      ),
    );
  }
}

/// One pip per question of the day, coloured by result like the share
/// squares. The button's "2 / 5" says the same to screen readers.
class _ProgressPips extends StatelessWidget {
  const _ProgressPips({required this.results});

  final List<QuestionResult> results;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < questionsPerDay; i++)
              Container(
                width: 22,
                height: 8,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: i < results.length
                      ? GameColors.dark.forTier(
                          ResultTier.of(
                            points: results[i].points,
                            hit: results[i].hit,
                          ),
                        )
                      : Colors.white.withValues(alpha: .22),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Free play as the main card, once today's set is done.
class _FreePlayHero extends StatelessWidget {
  const _FreePlayHero({
    required this.mascotSize,
    required this.onPlay,
    this.mahya = const [],
  });

  final List<String> mahya;
  final double mascotSize;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _MascotCard(
      mahya: mahya,
      colors: SeasonLook.from(context).round,
      mascotSize: mascotSize,
      button: _SunButton(
        onPressed: onPlay,
        icon: Icons.play_arrow_rounded,
        label: AppStrings.newRound,
      ),
      children: [
        Text(
          AppStrings.freePlay,
          style: textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppStrings.freePlayHint,
          style: textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}

/// Free play: the whole tile starts a round.
class _FreePlayTile extends StatelessWidget {
  const _FreePlayTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _ModeTile(
    colors: SeasonLook.from(context).round,
    motif: SeasonMotif.free,
    icon: Icons.all_inclusive_rounded,
    title: AppStrings.freePlay,
    hint: AppStrings.freePlayHint,
    onTap: onTap,
  );
}

/// The duel, in its players' colours: blue against red.
class _DuelTile extends StatelessWidget {
  const _DuelTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _ModeTile(
    colors: SeasonLook.from(context).duel,
    motif: SeasonMotif.duel,
    icon: Icons.bolt_rounded,
    title: AppStrings.duel,
    hint: AppStrings.duelHomeHint,
    onTap: onTap,
  );
}

/// A gradient tile whose whole surface is one button: icon and arrow on
/// top, title and hint below, the icon again large and faint in the
/// corner.
/// A duel or tournament left mid-way: go back to it, or give it up. A
/// duel counts down the time the room keeps the seat.
class _PendingMatchCard extends StatefulWidget {
  const _PendingMatchCard({
    required this.match,
    required this.onJoin,
    required this.onGiveUp,
    required this.onExpired,
  });

  final PendingMatch match;
  final VoidCallback onJoin;
  final VoidCallback onGiveUp;
  final VoidCallback onExpired;

  @override
  State<_PendingMatchCard> createState() => _PendingMatchCardState();
}

class _PendingMatchCardState extends State<_PendingMatchCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!widget.match.isLive(DateTime.now())) {
        _timer?.cancel();
        widget.onExpired();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final match = widget.match;
    final duel = match.kind == PendingKind.duel;
    final seconds = match.until
        .difference(DateTime.now())
        .inSeconds
        .clamp(0, 999);
    final color = duel ? Palette.duelOpponent : theme.colorScheme.tertiary;
    return Card(
      color: Color.alphaBlend(
        color.withValues(alpha: 0.12),
        theme.colorScheme.surface,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  duel ? Icons.bolt_rounded : Icons.emoji_events_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    duel
                        ? AppStrings.pendingDuelTitle
                        : AppStrings.pendingTournamentTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              duel
                  ? AppStrings.pendingDuelBody(match.code, seconds)
                  : AppStrings.pendingTournamentBody(match.code),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onGiveUp,
                    child: Text(
                      duel
                          ? AppStrings.duelResign
                          : AppStrings.pendingLeaveTournament,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: widget.onJoin,
                    child: const Text(AppStrings.pendingJoin),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of mode tiles, all rows of the same height; taller only when large
/// text needs it.
class _ModeTileRow extends StatelessWidget {
  const _ModeTileRow({required this.children});

  static const double _height = 132;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _height),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// A mode as a gradient tile; the whole tile opens it.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.colors,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    required this.motif,
  });

  /// What the season draws on it.
  final SeasonMotif motif;

  final List<Color> colors;
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(24);
    final look = SeasonLook.from(context);
    return AnimatedOpacity(
      opacity: onTap == null ? .6 : 1,
      duration: const Duration(milliseconds: 150),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  if (look.art == SeasonArt.none)
                    Positioned(
                      right: -18,
                      bottom: -22,
                      child: Icon(
                        icon,
                        size: 100,
                        color: Colors.white.withValues(alpha: .13),
                      ),
                    )
                  else
                    Positioned.fill(
                      child: SeasonCardArt(look: look, motif: motif),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.white.withValues(
                                alpha: .22,
                              ),
                              foregroundColor: Colors.white,
                              child: Icon(icon, size: 22),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ],
                        ),
                        const Spacer(),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hint,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: .92),
                            height: 1.25,
                          ),
                        ),
                      ],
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

/// Tournaments with friends.
class _TournamentTile extends StatelessWidget {
  const _TournamentTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _ModeTile(
    onTap: onTap,
    motif: SeasonMotif.cup,
    icon: Icons.military_tech_rounded,
    title: AppStrings.tournament,
    hint: AppStrings.tournamentHomeHint,
    colors: SeasonLook.from(context).cup,
  );
}

/// Math mode: basic or further on, 30 s a question.
class _MathTile extends StatelessWidget {
  const _MathTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _ModeTile(
    onTap: onTap,
    motif: SeasonMotif.math,
    icon: Icons.calculate_rounded,
    title: AppStrings.categoryMath,
    hint: AppStrings.mathHomeHint,
    colors: SeasonLook.from(context).math,
  );
}

/// A mode that needs the server while its address is not known yet (a
/// first launch without internet): muted, not tappable.
class _SoonTile extends StatelessWidget {
  const _SoonTile({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant.withValues(alpha: .8);
    return Semantics(
      enabled: false,
      label: '$title ${AppStrings.needsInternet}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: .45),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: muted.withValues(alpha: .14),
              foregroundColor: muted,
              child: Icon(icon, size: 22),
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: muted,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              AppStrings.needsInternet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A missed yesterday that a rewarded ad can save (core/rewards.dart).
/// Shows nothing where there are no ads.
class _StreakSaveCard extends StatelessWidget {
  const _StreakSaveCard({required this.days, required this.onEarned});

  /// The streak that ended the day before yesterday.
  final int days;
  final Future<void> Function() onEarned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<bool>(
      future: Ads.instance.offersRewards
          ? Ads.instance.started
          : Future.value(false),
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppStrings.streakSaveTitle(days),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppStrings.streakSaveBody,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  RewardButton(
                    label: AppStrings.streakSaveButton,
                    filled: true,
                    onEarned: onEarned,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Before the daily set: a rewarded ad for one hint, or that it is ready.
/// Shows nothing where there are no ads.
class _HintOffer extends StatelessWidget {
  const _HintOffer({required this.ready, required this.onEarned});

  final bool ready;
  final Future<void> Function() onEarned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!ready) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: RewardButton(label: AppStrings.hintGet, onEarned: onEarned),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(Icons.lightbulb_rounded, color: theme.colorScheme.tertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppStrings.hintReady,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
