import 'package:aralik/core/ad_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final installed = DateTime(2026, 12, 1, 9);
  final later = installed.add(const Duration(days: 2));

  InterstitialState rounds(int n, {DateTime? firstSeen}) {
    var s = InterstitialState(firstSeen: firstSeen ?? installed);
    for (var i = 0; i < n; i++) {
      s = s.afterRound();
    }
    return s;
  }

  test('none in the first day after install', () {
    final s = rounds(10);
    expect(s.due(installed.add(const Duration(hours: 23))), isFalse);
    expect(s.due(installed.add(const Duration(hours: 24))), isTrue);
  });

  test('one every third new round', () {
    expect(rounds(1).due(later), isFalse);
    expect(rounds(2).due(later), isFalse);
    expect(rounds(3).due(later), isTrue);
  });

  test('showing starts the count again', () {
    var s = rounds(3).afterShown(later);
    for (var i = 0; i < 2; i++) {
      s = s.afterRound();
      expect(s.due(later.add(const Duration(hours: 1))), isFalse);
    }
    s = s.afterRound();
    expect(s.due(later.add(const Duration(hours: 1))), isTrue);
  });

  test('at least five minutes apart', () {
    final s = rounds(3).afterShown(later).afterRound().afterRound();
    final again = s.afterRound();
    expect(again.due(later.add(const Duration(minutes: 4))), isFalse);
    expect(again.due(later.add(interstitialMinGap)), isTrue);
  });

  test('at most six a day, counted again the next day', () {
    var s = InterstitialState(firstSeen: installed);
    var t = later;
    for (var i = 0; i < interstitialsPerDay; i++) {
      for (var r = 0; r < interstitialEveryRounds; r++) {
        s = s.afterRound();
      }
      expect(s.due(t), isTrue, reason: 'ad ${i + 1}');
      s = s.afterShown(t);
      t = t.add(const Duration(minutes: 10));
    }
    for (var r = 0; r < interstitialEveryRounds; r++) {
      s = s.afterRound();
    }
    expect(s.due(t), isFalse);
    expect(s.due(DateTime(t.year, t.month, t.day + 1, 8)), isTrue);
  });

  test('dayKey is the local date', () {
    expect(dayKey(DateTime(2026, 12, 7, 23, 59)), 20261207);
  });
}
