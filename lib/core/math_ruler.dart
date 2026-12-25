import 'dart:math' as math;

// The number line under a math interval (widgets/math_art.dart): where a
// value sits on it and which values are marked. Pure functions.

/// Where [value] is on an even line that just covers [low] … [high]: 0…1.
double rulerPosition(num value, {required num low, required num high}) =>
    high <= low ? .5 : ((value - low) / (high - low)).clamp(0.0, 1.0);

/// Three to six round values within [low] … [high], evenly apart (1, 2 or
/// 5 × 10ⁿ); fewer when there are not that many whole numbers.
List<int> rulerTicks(int low, int high) {
  final step = _tickStep(high - low);
  return [for (var v = (low / step).ceil() * step; v <= high; v += step) v];
}

/// The unnumbered marks between [ticks], a fifth of the way apart; none
/// when that is not a whole number.
List<int> rulerMinorTicks(List<int> ticks, int low, int high) {
  if (ticks.length < 2) return const [];
  final major = ticks[1] - ticks[0];
  if (major % 5 != 0) return const [];
  final step = major ~/ 5;
  return [
    for (var v = (low / step).ceil() * step; v <= high; v += step)
      if (v % major != 0) v,
  ];
}

int _tickStep(int span) {
  if (span <= 5) return 1;
  final power = math.pow(10, (math.log(span) / math.ln10).floor()).toInt();
  for (final step in [power ~/ 5, power ~/ 2, power, power * 2, power * 5]) {
    if (step >= 1 && span / step <= 5) return step;
  }
  return power * 5;
}
