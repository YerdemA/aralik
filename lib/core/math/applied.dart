/// Math mode, word problems (2026-12-06): motion, work and pools, clocks,
/// counting arrangements (basic), physics and expected values (further
/// on). Same rules as math_problem.dart: everything the answer needs is in
/// the text, the answer is at least 1 and below a trillion, percentages
/// stay within 1–99.
///
/// The duel server makes the same answers (server/leaderboard/src/math.js):
/// every draw happens in the same order there.
library;

import 'dart:math' as math;

import '../number_format.dart';
import '../strings.dart';
import 'math_problem.dart';
import 'seeded_random.dart';

String _n(num v, [int decimals = 0]) => formatNumber(v, maxDecimals: decimals);

/// Words whose letters are rearranged (dizilim, hard). Never reorder: the
/// seed picks by index.
const arrangementWords = [
  'KABACA',
  'ANKARA',
  'BAKLAVA',
  'KARAKOL',
  'ANANAS',
  'PAPATYA',
  'KELEBEK',
  'MATEMATİK',
  'KARADENİZ',
  'ABRAKADABRA',
];

/// How many different orders the letters of [word] have.
int arrangements(String word) {
  final counts = <String, int>{};
  for (final c in word.split('')) {
    counts[c] = (counts[c] ?? 0) + 1;
  }
  var result = factorial(word.length);
  for (final k in counts.values) {
    result ~/= factorial(k);
  }
  return result;
}

/// 1 + 1/2 + … + 1/[n].
double harmonic(int n) {
  var h = 0.0;
  for (var k = 1; k <= n; k++) {
    h += 1 / k;
  }
  return h;
}

/// The smaller angle between the hands of a clock at [hour]:[minute].
double clockAngle(int hour, int minute) {
  final a = (30 * hour - 5.5 * minute).abs() % 360;
  return math.min(a, 360 - a);
}

String _clock(int hour, int minute) =>
    '$hour:${minute.toString().padLeft(2, '0')}';

const _g = 9.81;

MathMade mathMotion(SeededRandom r, int level) {
  switch (level) {
    case 1:
      final d = r.stepped(100, 600, 10);
      final v1 = r.stepped(40, 120, 5);
      final v2 = r.stepped(40, 120, 5);
      final answer = roundTo(d / (v1 + v2) * 60, 1);
      return (
        AppStrings.mathMeeting(d, v1, v2),
        answer,
        AppStrings.mathMinutes,
        '$d ÷ ($v1 + $v2) × 60 ≈ ${_n(answer, 1)}',
      );
    case 2:
      final v1 = r.stepped(30, 80, 5);
      final v2 = v1 + r.stepped(5, 40, 5);
      final head = r.stepped(10, 90, 5);
      final answer = roundTo(v1 * head / (v2 - v1), 1);
      return (
        AppStrings.mathCatchUp(v1, head, v2),
        answer,
        AppStrings.mathMinutes,
        '$v1 × $head ÷ ($v2 − $v1) ≈ ${_n(answer, 1)}',
      );
    default:
      final v1 = r.stepped(30, 120, 5);
      int v2;
      do {
        v2 = r.stepped(30, 120, 5);
      } while (v2 == v1);
      final answer = roundTo(2 * v1 * v2 / (v1 + v2), 1);
      return (
        AppStrings.mathRoundTrip(v1, v2),
        answer,
        'km/sa',
        '2 × $v1 × $v2 ÷ ($v1 + $v2) ≈ ${_n(answer, 1)}',
      );
  }
}

MathMade mathWork(SeededRandom r, int level) {
  switch (level) {
    case 1:
      final w1 = r.between(2, 8);
      final days = r.between(6, 30);
      final w2 = r.between(w1 + 1, w1 * 4);
      final answer = roundTo(w1 * days / w2, 1);
      return (
        AppStrings.mathWorkers(w1, days, w2),
        answer,
        AppStrings.mathDays,
        '$w1 × $days ÷ $w2 ≈ ${_n(answer, 1)}',
      );
    case 2:
      final a = r.between(2, 12);
      final b = r.between(2, 12);
      final answer = roundTo(60 * a * b / (a + b), 1);
      return (
        AppStrings.mathTwoTaps(a, b),
        answer,
        AppStrings.mathMinutes,
        '1 ÷ (1/$a + 1/$b) × 60 ≈ ${_n(answer, 1)}',
      );
    default:
      final a = r.between(2, 8);
      final c = r.between(a + 1, 20);
      final answer = roundTo(a * c / (c - a), 1);
      return (
        AppStrings.mathTapAndDrain(a, c),
        answer,
        AppStrings.mathHours,
        '1 ÷ (1/$a − 1/$c) ≈ ${_n(answer, 1)}',
      );
  }
}

MathMade mathClock(SeededRandom r, int level) {
  switch (level) {
    case 1:
      int hour, minute;
      double angle;
      do {
        hour = r.between(1, 12);
        minute = r.stepped(0, 55, 5);
        angle = clockAngle(hour, minute);
      } while (angle < 1);
      return (
        AppStrings.mathClockAngle(_clock(hour, minute)),
        angle,
        '°',
        '|30 × $hour − 5,5 × $minute| → ${_n(angle, 1)}°',
      );
    case 2:
      final hour = r.between(1, 11);
      final answer = roundTo(60 * hour / 11, 1);
      return (
        AppStrings.mathHandsMeet(_clock(hour, 0)),
        answer,
        AppStrings.mathMinutes,
        '30 × $hour ÷ 5,5 = 60 × $hour ÷ 11 ≈ ${_n(answer, 1)}',
      );
    default:
      final late = r.between(1, 15);
      final answer = roundTo(720 / late, 1);
      return (
        AppStrings.mathSlowClock(late),
        answer,
        AppStrings.mathDays,
        '12 × 60 ÷ $late ≈ ${_n(answer, 1)}',
      );
  }
}

MathMade mathArrangement(SeededRandom r, int level) {
  switch (level) {
    case 1:
      final shirts = r.between(3, 12);
      final trousers = r.between(2, 10);
      final shoes = r.between(2, 8);
      final answer = shirts * trousers * shoes;
      return (
        AppStrings.mathOutfits(shirts, trousers, shoes),
        answer,
        '',
        '$shirts × $trousers × $shoes = ${_n(answer)}',
      );
    case 2:
      final east = r.between(3, 9);
      final north = r.between(3, 9);
      final answer = choose(east + north, east);
      return (
        AppStrings.mathGridPaths(east, north),
        answer,
        '',
        'C(${east + north}, $east) = ${_n(answer)}',
      );
    default:
      final word = r.pick(arrangementWords);
      final answer = arrangements(word);
      return (
        AppStrings.mathAnagrams(word),
        answer,
        '',
        AppStrings.mathAnagramsWorking(word.length, _n(answer)),
      );
  }
}

MathMade mathPhysics(SeededRandom r, int level) {
  switch (level) {
    case 1:
      final h = r.stepped(10, 500, 10);
      final answer = roundTo(math.sqrt(2 * h / _g), 1);
      return (
        AppStrings.mathFreeFall(h),
        answer,
        AppStrings.mathSeconds,
        '√(2 × $h ÷ 9,81) ≈ ${_n(answer, 1)}',
      );
    case 2:
      final mass = r.stepped(800, 2500, 100);
      final kmh = r.stepped(30, 150, 10);
      final ms = kmh / 3.6;
      final answer = roundTo(mass * ms * ms / 2 / 1000, 1);
      return (
        AppStrings.mathKineticEnergy(_n(mass), kmh),
        answer,
        'kJ',
        '½ × ${_n(mass)} × (${_n(ms, 2)})² ÷ 1.000 ≈ ${_n(answer, 1)}',
      );
    default:
      final length = r.between(1, 30);
      final answer = roundTo(2 * math.pi * math.sqrt(length / _g), 1);
      return (
        AppStrings.mathPendulum(length),
        answer,
        AppStrings.mathSeconds,
        '2π × √($length ÷ 9,81) ≈ ${_n(answer, 1)}',
      );
  }
}

MathMade mathExpected(SeededRandom r, int level) {
  switch (level) {
    case 1:
      final sum = r.between(2, 12);
      final ways = 6 - (sum - 7).abs();
      final answer = roundTo(ways / 36 * 100, 1);
      return (
        AppStrings.mathDiceSum(sum),
        answer,
        '%',
        '$ways ÷ 36 ≈ %${_n(answer, 1)}',
      );
    case 2:
      int n, k;
      double p;
      do {
        n = r.between(4, 12);
        k = r.between(1, n - 1);
        p = choose(n, k) / math.pow(2, n) * 100;
      } while (p < 1);
      final answer = roundTo(p, 1);
      return (
        AppStrings.mathCoinHeads(n, k),
        answer,
        '%',
        'C($n, $k) ÷ 2${superscript(n)} ≈ %${_n(answer, 1)}',
      );
    default:
      final faces = r.between(4, 30);
      final answer = roundTo(faces * harmonic(faces), 1);
      return (
        AppStrings.mathAllFaces(faces),
        answer,
        '',
        '$faces × (1 + 1/2 + … + 1/$faces) ≈ ${_n(answer, 1)}',
      );
  }
}
