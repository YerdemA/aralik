import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ad_policy.dart';

/// AdMob ad unit ids.
class AdUnits {
  const AdUnits({
    required this.interstitial,
    required this.rewarded,
    required this.banner,
  });

  final String interstitial;
  final String rewarded;
  final String banner;
}

/// Google's sample units: debug and profile builds always use these, so
/// testing never touches Kabaca's real ads.
const testAdUnits = AdUnits(
  interstitial: 'ca-app-pub-3940256099942544/1033173712',
  rewarded: 'ca-app-pub-3940256099942544/5224354917',
  banner: 'ca-app-pub-3940256099942544/9214589741',
);

/// Kabaca's own units in AdMob (publisher pub-9558348411314966, the app
/// ca-app-pub-9558348411314966~7814512343).
/// Change together with the app id in
/// android/app/build.gradle.kts. The interstitial unit takes text and
/// image ads only, no video: it can be closed right away.
const liveAdUnits = AdUnits(
  interstitial: 'ca-app-pub-9558348411314966/4342171193',
  rewarded: 'ca-app-pub-9558348411314966/4892835538',
  banner: 'ca-app-pub-9558348411314966/6205917202',
);

/// How a rewarded ad ended.
enum RewardResult {
  /// Watched to the reward.
  earned,

  /// Closed before the reward.
  closed,

  /// No ad was ready (or there are no ads here).
  none,
}

/// Ads, on Android only: a channel to Ads.kt (Google's SDK, no Flutter
/// plugin, so the iOS build has none of it). Every call is harmless where
/// there are no ads (iOS, tests, no
/// consent): it shows nothing and answers so.
///
/// When an interstitial may show is [InterstitialState.due]
/// (core/ad_policy.dart).
class Ads {
  Ads._();

  static final instance = Ads._();

  static const _channel = MethodChannel('com.yerdema.kabaca/ads');

  static const _firstSeenKey = 'ads_first_seen';
  static const _roundsKey = 'ads_rounds_since';
  static const _lastShownKey = 'ads_last_shown';
  static const _dayKey = 'ads_day';
  static const _dayCountKey = 'ads_day_count';

  AdUnits get _units => kReleaseMode ? liveAdUnits : testAdUnits;

  bool get _supported => !kIsWeb && Platform.isAndroid && !_inTest;

  static bool get _inTest => Platform.environment.containsKey('FLUTTER_TEST');

  Future<bool>? _starting;
  bool _ready = false;

  /// Whether ads may be requested (consent given or not needed).
  bool get ready => _ready;

  /// Players in the EEA and the UK may change their consent: Ayarlar shows
  /// "Reklam gizlilik seçenekleri" while this is true.
  final privacyOptions = ValueNotifier(false);

  /// Asks for consent where needed (a form, once) and starts the SDK.
  /// Called once the first-launch tour is over; later calls wait for the
  /// first.
  Future<bool> start() => _starting ??= _start().then((ok) {
    if (!_started.isCompleted) _started.complete(ok);
    return ok;
  });

  final _started = Completer<bool>();

  Future<bool> _start() async {
    final units = _units;
    if (!_supported) return false;
    try {
      _ready =
          await _channel.invokeMethod<bool>('start', {
            'interstitial': units.interstitial,
            'rewarded': units.rewarded,
            'banner': units.banner,
          }) ??
          false;
      privacyOptions.value =
          await _channel.invokeMethod<bool>('privacyOptionsRequired') ?? false;
    } on Object {
      _ready = false;
    }
    return _ready;
  }

  /// Ayarlar → "Reklam gizlilik seçenekleri": Google's consent form again.
  Future<void> showPrivacyOptions() async {
    if (!_supported) return;
    try {
      _ready = await _channel.invokeMethod<bool>('showPrivacyOptions') ?? false;
    } on Object {
      // Nothing to show.
    }
  }

  /// Between two rounds, after "Yeni tur": counts the round and shows an
  /// interstitial when one is due. Completes once it is closed.
  Future<void> betweenRounds({DateTime? now}) async {
    if (!_supported) return;
    final prefs = await SharedPreferences.getInstance();
    final at = now ?? DateTime.now();
    final state = _read(prefs, at).afterRound();
    if (!_ready || !state.due(at)) {
      await _write(prefs, state);
      return;
    }
    var shown = false;
    try {
      shown = await _channel.invokeMethod<bool>('showInterstitial') ?? false;
    } on Object {
      shown = false;
    }
    // None ready: the next round tries again.
    await _write(prefs, shown ? state.afterShown(at) : state);
  }

  /// Completes with [ready] once [start] has run (after the first-launch
  /// tour); screens built before that wait for it.
  Future<bool> get started => _started.future;

  /// Whether rewarded ads exist here at all (Android, not in tests). The
  /// offers are hidden elsewhere.
  bool get offersRewards => _supported;

  /// Whether a rewarded ad is loaded and can be shown now. Waits for
  /// [start]; asks the SDK to load one when none is ready.
  Future<bool> rewardedReady() async {
    if (!_supported) return false;
    if (!await started) return false;
    try {
      return await _channel.invokeMethod<bool>('rewardedReady') ?? false;
    } on Object {
      return false;
    }
  }

  /// Shows a rewarded ad; completes when it is closed. [userId] and
  /// [customData] go to the server-side verification callback (AdMob
  /// calls the Worker's /v1/reward).
  Future<RewardResult> showRewarded({
    String? userId,
    String? customData,
  }) async {
    if (!_supported || !_ready) return RewardResult.none;
    try {
      final answer = await _channel.invokeMethod<String>('showRewarded', {
        'userId': ?userId,
        'customData': ?customData,
      });
      return switch (answer) {
        'earned' => RewardResult.earned,
        'closed' => RewardResult.closed,
        _ => RewardResult.none,
      };
    } on Object {
      return RewardResult.none;
    }
  }

  /// Shows the banner; the room it takes at the bottom in logical pixels
  /// (0 without one).
  Future<double> showBanner() async {
    if (!_supported || !_ready) return 0;
    try {
      return (await _channel.invokeMethod<int>('showBanner') ?? 0).toDouble();
    } on Object {
      return 0;
    }
  }

  Future<void> hideBanner() async {
    if (!_supported || !_ready) return;
    try {
      await _channel.invokeMethod<void>('hideBanner');
    } on Object {
      // Nothing shown.
    }
  }

  InterstitialState _read(SharedPreferences prefs, DateTime now) {
    DateTime? time(String key) => switch (prefs.getInt(key)) {
      final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
      null => null,
    };
    return InterstitialState(
      firstSeen: time(_firstSeenKey) ?? now,
      roundsSince: prefs.getInt(_roundsKey) ?? 0,
      lastShown: time(_lastShownKey),
      day: prefs.getInt(_dayKey),
      shownOnDay: prefs.getInt(_dayCountKey) ?? 0,
    );
  }

  Future<void> _write(SharedPreferences prefs, InterstitialState s) async {
    await prefs.setInt(_firstSeenKey, s.firstSeen.millisecondsSinceEpoch);
    await prefs.setInt(_roundsKey, s.roundsSince);
    if (s.lastShown case final last?) {
      await prefs.setInt(_lastShownKey, last.millisecondsSinceEpoch);
    }
    if (s.day case final day?) await prefs.setInt(_dayKey, day);
    await prefs.setInt(_dayCountKey, s.shownOnDay);
  }

  /// Marks the install time on the first start, so the first day has no
  /// interstitials even when its rounds are played before [start].
  Future<void> noteFirstSeen({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_firstSeenKey)) return;
    await prefs.setInt(
      _firstSeenKey,
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }
}
