import 'package:flutter_test/flutter_test.dart';
import 'package:obol/features/desktop/charts.dart';

void main() {
  test('axis ticks are round, few, and cover the figures', () {
    expect(axisTicks(7120, 96620), [0, 25000, 50000, 75000, 100000]);
    expect(axisTicks(-8570, 20000), [-10000, 0, 10000, 20000]);
    expect(axisTicks(0, 0), [0, 25, 50, 75, 100]);
    for (final (low, high) in [(0.0, 1.0), (0.0, 999.0), (-3e6, -10.0), (0.0, 4.2e7), (-1.0, 100001.0)]) {
      final ticks = axisTicks(low, high);
      expect(ticks.first, lessThanOrEqualTo(low));
      expect(ticks.last, greaterThanOrEqualTo(high));
      expect(ticks.length, inInclusiveRange(3, 7));
      expect(ticks, contains(0));
    }
  });

  test('axis labels are short', () {
    expect([0, 500, 2500, 100000, -50000, 1500000].map((v) => axisLabel(v.toDouble())), [
      '0', '500', '2.5k', '100k', '-50k', '1.5M', //
    ]);
  });
}
