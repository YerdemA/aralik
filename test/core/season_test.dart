import 'package:aralik/core/season.dart';
import 'package:aralik/core/season_look.dart';
import 'package:aralik/core/theme.dart';
import 'package:aralik/data/season_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SeasonDay at(DateTime t) => SeasonCalendar.bundled.at(t);

  test('Ramazan 2027 runs from the first to the last fast', () {
    expect(at(DateTime(2027, 2, 7, 23, 59)), SeasonDay.none);
    expect(at(DateTime(2027, 2, 8)), const SeasonDay(Season.ramadan, 1));
    expect(
      at(DateTime(2027, 3, 8, 23, 59)),
      const SeasonDay(Season.ramadan, 29),
    );
  });

  test('then three days of bayram, then the everyday look', () {
    expect(at(DateTime(2027, 3, 9)), const SeasonDay(Season.eid, 1));
    expect(at(DateTime(2027, 3, 11, 23, 59)), const SeasonDay(Season.eid, 3));
    expect(at(DateTime(2027, 3, 12)), SeasonDay.none);
    expect(SeasonLook.of(Season.none), SeasonLook.classic);
  });

  test('reads the manifest; an empty list turns the seasons off', () {
    final parsed = SeasonCalendar.tryParse([
      {'season': 'ramadan', 'from': 454, 'to': 482},
      {'season': 'somethingNew', 'from': 1, 'to': 2},
    ])!;
    expect(parsed.on(454), const SeasonDay(Season.ramadan, 1));
    expect(parsed.on(1), SeasonDay.none);
    expect(SeasonCalendar.tryParse(<Object>[])!.on(99), SeasonDay.none);
  });

  test('a missing or broken list keeps the bundled dates', () {
    for (final bad in [
      null,
      'x',
      ['x'],
      [
        {'season': 'eid', 'from': 5, 'to': 4},
      ],
      [
        {'season': 'eid', 'from': '5', 'to': 6},
      ],
    ]) {
      expect(SeasonCalendar.tryParse(bad), isNull, reason: '$bad');
    }
  });

  testWidgets('an open app changes at midnight by itself', (tester) async {
    final start = DateTime(2027, 2, 7, 23, 59, 30);
    var elapsed = Duration.zero;
    final clock = SeasonClock(clock: () => start.add(elapsed));
    Future<void> pass(Duration d) async {
      elapsed += d;
      await tester.pump(d);
    }

    expect(clock.value, SeasonDay.none);
    await pass(const Duration(seconds: 31));
    expect(clock.value, const SeasonDay(Season.ramadan, 1));
    for (var i = 0; i < 29; i++) {
      await pass(const Duration(days: 1));
    }
    expect(clock.value, const SeasonDay(Season.eid, 1));
    for (var i = 0; i < 3; i++) {
      await pass(const Duration(days: 1));
    }
    expect(clock.value, SeasonDay.none);
    clock.dispose();
  });

  test('white text is readable on every seasonal card', () {
    for (final look in const [
      SeasonLook.ramadanNight,
      SeasonLook.ramadanTile,
      SeasonLook.eidCandy,
      SeasonLook.eidMorning,
    ]) {
      for (final c in [
        ...look.hero,
        ...look.round,
        ...look.duel,
        ...look.math,
        ...look.cup,
      ]) {
        final contrast = 1.05 / (c.computeLuminance() + .05);
        // Large, bold titles and 14 px hints.
        expect(contrast, greaterThan(4.3), reason: '${look.art} $c');
      }
    }
  });

  test('the theme carries its look', () {
    expect(AppTheme.light.extension<SeasonLook>(), SeasonLook.classic);
    expect(
      AppTheme.of(
        Brightness.dark,
        SeasonLook.ramadanNight,
      ).scaffoldBackgroundColor,
      SeasonLook.ramadanNight.surfaceDark,
    );
  });
}
