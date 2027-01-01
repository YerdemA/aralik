import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/season.dart';
import 'net.dart';

/// Fetches a URL as text; throws on any failure.
typedef HttpGet = Future<String> Function(Uri uri);

/// Downloaded content that replaces the bundled assets once validated.
abstract interface class RemoteContent {
  /// questions.json text, or null if nothing was downloaded yet.
  String? get questionsJson;

  /// places.json text, or null if nothing was downloaded yet.
  String? get placesJson;

  /// schedule.json text, or null if nothing was downloaded yet.
  String? get scheduleJson;
}

/// One downloaded release: the files are only valid together, because the
/// schedule refers to questions of the bank.
typedef ContentFiles = ({String questions, String places, String schedule});

enum SyncResult { skipped, upToDate, updated, rejected, failed }

/// Keeps the question bank fresh without an app update.
///
/// The content lives as static files on GitHub Pages (`docs/content/`, see
/// tools/publish_content.py). At most every [checkInterval] the app reads
/// the small manifest; when its version is newer it downloads the files,
/// lets the caller validate them and stores them in shared_preferences.
/// They are used from the next launch on, so a running game never changes
/// under the player. Offline, nothing happens.
class ContentSync implements RemoteContent {
  ContentSync(
    this._prefs, {
    HttpGet? httpGet,
    Uri? baseUri,
    DateTime Function()? clock,
  }) : _get = httpGet ?? defaultHttpGet,
       _base = baseUri ?? defaultBaseUri,
       _now = clock ?? DateTime.now;

  static final defaultBaseUri = Uri.parse(
    'https://yerdema.github.io/aralik/content/',
  );
  static const checkInterval = Duration(hours: 6);

  static const _versionKey = 'content_version';
  static const _checkedKey = 'content_checked_at';
  static const _questionsKey = 'content_questions';
  static const _placesKey = 'content_places';
  static const _scheduleKey = 'content_schedule';
  static const _leaderboardKey = 'leaderboard_url';
  static const _appBuildKey = 'latest_app_build';
  static const _iosBuildKey = 'latest_ios_build';
  static const _appStoreIdKey = 'app_store_id';
  static const _seasonsKey = 'seasons';
  static const _scoringDayKey = 'scoring_v2_day';
  static const _scoringV3DayKey = 'scoring_v3_day';

  final SharedPreferences _prefs;
  final HttpGet _get;
  final Uri _base;
  final DateTime Function() _now;

  @override
  String? get questionsJson => _prefs.getString(_questionsKey);

  @override
  String? get placesJson => _prefs.getString(_placesKey);

  @override
  String? get scheduleJson => _prefs.getString(_scheduleKey);

  int get version => _prefs.getInt(_versionKey) ?? 0;

  /// The leaderboard server named by the manifest (`"leaderboard"`), or
  /// null while there is none. Kept separate from the content version, so
  /// the server can move without republishing the questions.
  Uri? get leaderboardUri {
    final url = _prefs.getString(_leaderboardKey);
    return url == null ? null : Uri.tryParse(url);
  }

  /// The newest app build in this platform's store, as the manifest
  /// announces it, or null: `"app_build"` for Google Play, `"ios_build"`
  /// for the App Store. Read on every manifest check like the leaderboard
  /// address.
  int? get latestAppBuild => _prefs.getInt(
    defaultTargetPlatform == TargetPlatform.iOS ? _iosBuildKey : _appBuildKey,
  );

  /// The app's numeric App Store id (`"app_store_id"`), or null before it
  /// is published there; the update notice opens its page.
  String? get appStoreId => _prefs.getString(_appStoreIdKey);

  /// The first day the daily sets and duels use the scaled rule
  /// (`"scoring_v2_day"`, see answer_scale.dart), or null. The server reads
  /// the same field, so the app's points match the leaderboard's.
  int? get scoringV2Day => _prefs.getInt(_scoringDayKey);

  /// The first day the daily sets and duels use the refined rule
  /// (`"scoring_v3_day"`, the bank's own scales), or null; like
  /// [scoringV2Day], the server reads the same field.
  int? get scoringV3Day => _prefs.getInt(_scoringV3DayKey);

  /// The days of the seasonal looks: the manifest's (`"seasons"`), or the
  /// app's own while it names none.
  SeasonCalendar get seasons {
    final stored = _prefs.getString(_seasonsKey);
    return stored == null
        ? SeasonCalendar.bundled
        : SeasonCalendar.tryParse(jsonDecode(stored)) ?? SeasonCalendar.bundled;
  }

  /// Checks for new content. [accept] decides whether the downloaded files
  /// may replace the current ones; they are stored all together or not at
  /// all.
  Future<SyncResult> sync({
    required FutureOr<bool> Function(ContentFiles files) accept,
    bool force = false,
  }) async {
    final now = _now();
    final last = _prefs.getInt(_checkedKey);
    if (!force &&
        last != null &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(last)) <
            checkInterval) {
      return SyncResult.skipped;
    }
    try {
      final manifest = jsonDecode(await _get(_base.resolve('manifest.json')));
      final remoteVersion = manifest['version'] as int;
      await _prefs.setInt(_checkedKey, now.millisecondsSinceEpoch);
      await _storeLeaderboard(manifest['leaderboard']);
      await _storeDay(_scoringDayKey, manifest['scoring_v2_day']);
      await _storeDay(_scoringV3DayKey, manifest['scoring_v3_day']);
      final seasons = manifest['seasons'];
      if (SeasonCalendar.tryParse(seasons) != null) {
        await _prefs.setString(_seasonsKey, jsonEncode(seasons));
      } else {
        await _prefs.remove(_seasonsKey);
      }
      await _storeBuild(_appBuildKey, manifest['app_build']);
      await _storeBuild(_iosBuildKey, manifest['ios_build']);
      final storeId = manifest['app_store_id'];
      if (storeId is String && RegExp(r'^\d{6,12}$').hasMatch(storeId)) {
        await _prefs.setString(_appStoreIdKey, storeId);
      } else {
        await _prefs.remove(_appStoreIdKey);
      }
      if (remoteVersion <= version) return SyncResult.upToDate;

      final questions = await _get(
        _base.resolve(manifest['questions'] as String),
      );
      final places = await _get(_base.resolve(manifest['places'] as String));
      final schedule = await _get(
        _base.resolve(manifest['schedule'] as String),
      );
      final files = (questions: questions, places: places, schedule: schedule);
      if (!await accept(files)) return SyncResult.rejected;
      await _prefs.setString(_questionsKey, questions);
      await _prefs.setString(_placesKey, places);
      await _prefs.setString(_scheduleKey, schedule);
      await _prefs.setInt(_versionKey, remoteVersion);
      return SyncResult.updated;
    } catch (_) {
      return SyncResult.failed; // offline, timeout, bad JSON: try later
    }
  }

  /// Stores an https leaderboard URL; anything else turns it off.
  Future<void> _storeDay(String key, Object? day) async {
    if (day is int) {
      await _prefs.setInt(key, day);
    } else {
      await _prefs.remove(key);
    }
  }

  Future<void> _storeBuild(String key, Object? build) async {
    if (build is int && build > 0) {
      await _prefs.setInt(key, build);
    } else {
      await _prefs.remove(key);
    }
  }

  Future<void> _storeLeaderboard(Object? url) async {
    final uri = url is String ? Uri.tryParse(url) : null;
    if (uri != null && uri.isScheme('https') && uri.host.isNotEmpty) {
      await _prefs.setString(_leaderboardKey, uri.toString());
    } else {
      await _prefs.remove(_leaderboardKey);
    }
  }
}

/// Plain GET with short timeouts, UTF-8 body. No package needed.
Future<String> defaultHttpGet(Uri uri) async {
  final client = await newHttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    return await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 30));
  } finally {
    client.close(force: true);
  }
}
