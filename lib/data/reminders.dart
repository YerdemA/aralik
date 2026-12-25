import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/daily.dart';
import '../core/reminder.dart';
import 'leaderboard.dart';
import 'settings_store.dart';
import 'stats_store.dart';

/// What came of asking for the notification permission.
enum ReminderPermission {
  granted,

  /// The player just said no.
  denied,

  /// The phone no longer asks: only its settings can allow it.
  blocked,
}

/// Keeps the phone's planned reminders (core/reminder.dart) in step with
/// the player's sets and settings. Local notifications through a small
/// channel to Reminders.kt / AppDelegate.swift: no package, no server.
class Reminders extends ChangeNotifier {
  Reminders({
    required this.settings,
    required this.stats,
    this.leaderboard,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The app's one instance, set up in main.dart; null in tests.
  static Reminders? instance;

  static const _channel = MethodChannel('com.yerdema.kabaca/reminders');

  final SettingsStore settings;
  final StatsStore stats;
  final LeaderboardStore? leaderboard;
  final DateTime Function() _now;

  bool _allowed = true;
  List<Reminder>? _sent;

  /// Whether the phone lets the app show notifications.
  bool get allowed => _allowed;

  /// Plans now and again after every change.
  Future<void> start() async {
    settings.addListener(_changed);
    stats.addListener(_changed);
    leaderboard?.addListener(_changed);
    await refresh();
  }

  @override
  void dispose() {
    settings.removeListener(_changed);
    stats.removeListener(_changed);
    leaderboard?.removeListener(_changed);
    super.dispose();
  }

  void _changed() => sync().ignore();

  /// The app came to the front: the permission may have changed in the
  /// phone's settings, the day may be another one, and a reminder still
  /// showing has done its work.
  Future<void> refresh() async {
    _sent = null;
    await Future.wait([checkAllowed(), sync()]);
  }

  /// Reads the permission again; true when notifications can be shown.
  Future<bool> checkAllowed() async {
    // No platform side (tests): nothing to complain about.
    final allowed = await _call<bool>('allowed') ?? true;
    if (allowed != _allowed) {
      _allowed = allowed;
      notifyListeners();
    }
    return allowed;
  }

  /// Sends the plan to the phone, replacing the old one.
  Future<void> sync() async {
    final now = _now();
    final today = dayIndexFor(now);
    final plan = !settings.reminderOn
        ? const <Reminder>[]
        : planReminders(
            now: now,
            minutes: settings.reminderMinutes,
            isDone: _isDone,
            answeredToday: stats.dailyResults(today).length,
            streak: stats.streak(today),
          );
    if (listEquals(plan, _sent)) return;
    _sent = plan;
    await _call<void>('schedule', [
      for (final r in plan)
        {'at': _localTime(r.at), 'title': r.title, 'body': r.body},
    ]);
  }

  bool _isDone(int day) =>
      stats.isDayComplete(day) || (leaderboard?.playedOnDevice(day) ?? false);

  /// Shows the phone's permission question (when it still asks).
  Future<ReminderPermission> request() async {
    final answer = await _call<String>('request');
    await checkAllowed();
    return ReminderPermission.values.asNameMap()[answer] ??
        ReminderPermission.granted;
  }

  /// Opens the app's notification page in the phone's settings.
  Future<void> openSystemSettings() => _call<void>('openSettings');

  /// Asks, and opens the phone's settings where asking is not possible.
  Future<void> requestOrOpenSettings() async {
    if (await request() == ReminderPermission.blocked) {
      await openSystemSettings();
    }
  }

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on Object {
      return null;
    }
  }

  /// `2026-12-25T20:00`: a wall-clock time without a zone, so a reminder
  /// stays at the player's hour when they travel.
  static String _localTime(DateTime at) =>
      at.toIso8601String().substring(0, 16);
}
