import 'package:aralik/core/math_ruler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ticks are round, inside the line and never many', () {
    expect(rulerTicks(40, 170), [50, 100, 150]);
    expect(rulerTicks(10000, 40000), [10000, 20000, 30000, 40000]);
    for (var guess = 1; guess < 1000000000; guess = guess * 3 + 1) {
      final low = guess ~/ 2 == 0 ? 1 : guess ~/ 2, high = guess * 2;
      final ticks = rulerTicks(low, high);
      expect(ticks.length, inInclusiveRange(2, 6), reason: '$low … $high');
      expect(ticks.first, greaterThanOrEqualTo(low));
      expect(ticks.last, lessThanOrEqualTo(high));
    }
  });

  test('a line of one value has one tick', () {
    expect(rulerTicks(7, 7), [7]);
    expect(rulerPosition(7, low: 7, high: 7), .5);
  });

  test('small marks split a step into five whole parts, or are left out', () {
    expect(rulerMinorTicks([50, 100], 40, 110), [40, 60, 70, 80, 90, 110]);
    expect(rulerMinorTicks([1, 2, 3], 1, 3), isEmpty);
    expect(rulerMinorTicks([7], 7, 7), isEmpty);
  });

  test('positions run evenly from the low end to the high end', () {
    expect(rulerPosition(10, low: 10, high: 30), 0);
    expect(rulerPosition(20, low: 10, high: 30), .5);
    expect(rulerPosition(99, low: 10, high: 30), 1);
  });
}
