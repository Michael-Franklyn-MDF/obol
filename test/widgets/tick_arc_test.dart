import 'package:flutter_test/flutter_test.dart';
import 'package:obol/ui/widgets/tick_arc.dart';

void main() {
  test('the arc is empty only when nothing is left', () {
    expect(TickArc.lit(0), 0);
    expect(TickArc.lit(-0.4), 0);
    expect(TickArc.lit(0.001), 1);
  });

  test('the arc is full at the whole amount and never past it', () {
    expect(TickArc.lit(1), TickArc.ticks);
    expect(TickArc.lit(1.8), TickArc.ticks);
    expect(TickArc.lit(double.infinity), TickArc.ticks);
  });

  test('the arc follows the share in between', () {
    expect(TickArc.lit(0.5), closeTo(TickArc.ticks / 2, 0.6));
    expect(TickArc.lit(double.nan), 0);
  });
}
