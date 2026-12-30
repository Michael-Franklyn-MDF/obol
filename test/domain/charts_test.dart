import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/calc.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/format.dart';
import 'package:obol/domain/models.dart';

void main() {
  group('spentPerDay', () {
    test('covers seven days across a month end, with 0 for quiet days', () {
      final store = AppStore(store: MemoryStore(), clock: () => '2026-12-02')
        ..saveSpend(amount: 100, category: 'cat-food', date: '2026-11-26')
        ..saveSpend(amount: 40.5, category: 'cat-food', date: '2026-11-30')
        ..saveSpend(amount: 9.5, category: 'cat-food', date: '2026-11-30')
        ..saveSpend(amount: 70, category: 'cat-food', date: '2026-12-02')
        // Too old to show.
        ..saveSpend(amount: 999, category: 'cat-food', date: '2026-11-25');
      expect(spentPerDay(store.state, '2026-12-02'), [
        (date: '2026-11-26', total: 100.0),
        (date: '2026-11-27', total: 0.0),
        (date: '2026-11-28', total: 0.0),
        (date: '2026-11-29', total: 0.0),
        (date: '2026-11-30', total: 50.0),
        (date: '2026-12-01', total: 0.0),
        (date: '2026-12-02', total: 70.0),
      ]);
    });
  });

  test('formatCompact keeps figures short', () {
    expect(formatCompact(0), '0');
    expect(formatCompact(2400.4), '2,400');
    expect(formatCompact(99999.6), '100k');
    expect(formatCompact(125400), '125k');
    expect(formatCompact(999600), '1M');
    expect(formatCompact(1234567), '1.2M');
  });

  group('balanceSteps', () {
    const today = '2026-11-10';
    late AppStore store;

    void cycle({double balance = 100000, bool reserve = true}) => store.saveCycle(
      CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: balance,
        reserveBills: reserve,
      ),
    );
    void bill(String id, double amount, int day) => store.savePlanItem(
      RecurringExpense(id: id, name: id, amount: amount, dayOfMonth: DayOfMonth.day(day)),
    );
    List<(String, int, double)> steps() => [
      for (final s in balanceSteps(
        store.allowanceToday,
        store.today,
        reserveBills: store.state.cycle!.reserveBills,
      ))
        (s.date, s.bills.length, s.balance),
    ];

    setUp(() => store = AppStore(store: MemoryStore(), clock: () => today));

    test('no bills, no steps', () {
      cycle();
      expect(steps(), isEmpty);
    });

    test('bills on one day are one step, and the last step is what is free', () {
      bill('rent', 45000, 20);
      bill('net', 3500, 15);
      bill('gas', 1500, 20);
      cycle();
      expect(steps(), [('2026-11-15', 1, 96500.0), ('2026-11-20', 2, 50000.0)]);
      expect(steps().last.$3, store.allowanceToday.free);
    });

    test('a paid bill is no longer a step', () {
      bill('rent', 45000, 20);
      bill('net', 3500, 15);
      cycle();
      store.markPaid(store.allowanceToday.bills.first);
      expect(steps(), [('2026-11-20', 1, 51500.0)]);
    });

    test('bills carried over or overdue count as due today', () {
      bill('rent', 45000, 20);
      bill('net', 3500, 10);
      cycle();
      final later = AppStore(store: MemoryStore(), clock: () => '2026-11-12', initial: store.state);
      final s = balanceSteps(later.allowanceToday, later.today, reserveBills: true);
      expect(s.map((x) => x.date), ['2026-11-12', '2026-11-20']);
      expect(s.first.balance, 96500);
    });

    test('money running out before payday goes below zero', () {
      bill('rent', 45000, 20);
      bill('net', 3500, 15);
      cycle(balance: 40000);
      expect(steps(), [('2026-11-15', 1, 36500.0), ('2026-11-20', 1, -8500.0)]);
    });

    test('stays level when bills are not set aside', () {
      bill('rent', 45000, 20);
      cycle(reserve: false);
      expect(steps(), [('2026-11-20', 1, 100000.0)]);
      expect(store.allowanceToday.free, 100000);
    });
  });
}
