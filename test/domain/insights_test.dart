import 'package:flutter_test/flutter_test.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/dates.dart';
import 'package:obol/domain/headlines.dart';
import 'package:obol/domain/insights.dart';
import 'package:obol/domain/models.dart';

const today = '2026-11-10';
const _now = [820, 1450, 560, 2100, 740, 690, 410, 640, 380, 1150, 900, 300, 2400, 470];
const _last = [
  1200, 640, 2350, 410, 1850, 760, 980, 2900, 520, 610, 1480, 930, 900, 710, 560, //
  1320, 2100, 480, 390, 1240, 870, 1750, 640, 300, 1150, 980, 1420, 760, 1080, 680,
];

DailySpend spend(String id, num amount, String date, [String category = 'cat-food']) =>
    DailySpend(id: id, amount: amount.toDouble(), category: category, date: date);

AppState start(
  String date, {
  double balance = 97440,
  bool reserve = true,
  List<DailySpend> before = const [],
}) => configureCycle(
  AppState(
    dailySpend: before,
    recurring: const [
      RecurringExpense(id: 'net', name: 'Home internet', amount: 3500, dayOfMonth: DayOfMonth.day(15)),
      RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
    ],
    oneOffs: const [OneOffCost(id: 'wed', name: 'Wedding', amount: 5000, date: '2026-11-21')],
    debts: const [Debt(id: 'sacco', name: 'SACCO', amount: 8000, dayOfMonth: DayOfMonth.day(25))],
  ),
  CycleSetup(
    nextPayday: '2026-11-28',
    frequency: Frequency.monthly,
    expectedIncome: 95000,
    balance: balance,
    reserveBills: reserve,
  ),
  date,
);

/// The mockup's sample money.
AppState sample({List<int> now = _now, List<int> last = _last}) {
  final s = start(
    '2026-10-28',
    before: [for (final (i, x) in last.indexed) spend('l$i', x, addDays('2026-09-28', i))],
  );
  return s.copyWith(
    dailySpend: [
      ...s.dailySpend,
      for (final (i, x) in now.indexed) spend('n$i', x, addDays('2026-10-28', i)),
    ],
  );
}

void main() {
  test('previous paydays undo the next ones', () {
    for (final f in Frequency.values) {
      for (final date in ['2026-11-15', '2026-11-30', '2026-06-30']) {
        expect(nextPayday(previousPayday(date, f), f), date, reason: '$f $date');
      }
    }
    expect(previousPayday('2026-03-31', Frequency.monthly), '2026-02-28');
    expect(previousPayday('2026-01-15', Frequency.twiceMonthly), '2025-12-31');
  });

  group('forecast', () {
    test('matches the sample: 930 a day leaves 7,120', () {
      final f = forecast(sample(), today)!;
      expect((f.day, f.pace, f.left, f.runsOut, f.affordable), (14, 930, 7120, null, 1348));
      expect(f.past.first, (date: '2026-10-28', balance: 96620.0, bills: const <Bill>[]));
      expect((f.past.last.date, f.past.last.balance), (today, 84430));
      expect((f.ahead.first.date, f.ahead.last.date), ('2026-11-11', '2026-11-28'));
      expect(f.ahead.last.balance, f.left);
      expect(f.ahead.expand((d) => d.bills).map((b) => b.name), [
        'Home internet',
        'Rent',
        'Wedding',
        'SACCO',
      ]);
      expect(f.past.last.balance, allowance(sample(), today).balance);
    });

    test('past days undo payments and income made after them', () {
      var s = start('2026-10-28', balance: 50000);
      s = payBill(s, allowance(s, today).bills.first, '2026-11-05');
      s = s.copyWith(
        cycle: () => s.cycle!.copyWith(
          received: const [ReceivedIncome(id: 'r', amount: 700, date: '2026-11-07')],
        ),
      );
      final byDate = {for (final d in forecast(s, today)!.past) d.date: d.balance};
      expect(
        [
          for (final d in ['2026-11-04', '2026-11-05', '2026-11-06', '2026-11-07']) byDate[d],
        ],
        [50000, 46500, 46500, 47200],
      );
    });

    test('what if: spending, a purchase, a dearer bill, one left out', () {
      final s = sample();
      final bills = {for (final b in allowance(s, today).bills) b.name: b.key};
      expect(forecast(s, today, what: const WhatIf(perDay: 1000))!.left, 5930);
      final short = forecast(s, today, what: const WhatIf(perDay: 1500, purchase: 6000))!;
      expect((short.left, short.runsOut), (-8570, '2026-11-25'));
      expect(forecast(s, today, what: WhatIf(billAmounts: {bills['Rent']!: 50000}))!.left, 2120);
      final without = forecast(s, today, what: WhatIf(without: {bills['Wedding']!}))!;
      expect((without.left, without.affordable), (12120, 1642));
      expect(allowance(s, today).balance, 84430, reason: 'nothing real changes');
    });

    test('overdue bills leave tomorrow; bills kept out of the balance never do', () {
      var s = start('2026-11-10', balance: 60000);
      s = s.copyWith(
        cycle: () => s.cycle!.copyWith(
          carried: const [
            Bill(key: 'k', id: 'w', kind: DueKind.recurring, name: 'Water', amount: 900, date: '2026-10-30'),
          ],
        ),
      );
      final f = forecast(s, today)!;
      expect(f.ahead.first.bills.single.name, 'Water');
      expect((f.ahead.first.balance, f.runsOut), (59100, '2026-11-25'));

      final open = forecast(start('2026-11-10', balance: 60000, reserve: false), today)!;
      expect(open.left, 60000);
      expect(open.ahead.expand((d) => d.bills), isEmpty);
    });

    test('the day before payday, payday and after', () {
      final s = sample();
      final eve = forecast(s, '2026-11-27')!;
      expect((eve.ahead.length, eve.affordable, eve.left), (1, null, 22930));
      for (final date in ['2026-11-28', '2026-12-02']) {
        final f = forecast(s, date)!;
        expect(f.ahead, isEmpty, reason: date);
        expect(f.left, 22930, reason: date);
        expect(f.past.last.date, date);
      }
      expect(forecast(const AppState(), today), isNull);
    });
  });

  group('the last cycle', () {
    test('is worked back from the pay frequency, up to the same day', () {
      final p = previousSpending(sample())!;
      expect((p.start, p.length, p.total), ('2026-09-28', 30, 31960));
      expect(p.running(14).last, 16240);
      expect(currentSpending(sample(), today)!.running(14).last, 13010);
    });

    test('is not used when recording began part-way through it', () {
      final half = start('2026-10-28', before: [spend('a', 500, '2026-10-15')]);
      expect(previousSpending(half), isNull);
      expect(previousSpending(start('2026-10-28')), isNull);
    });

    test('takes its dates from the saved record when there is one', () {
      var s = start('2026-11-10', before: [spend('old', 100, '2026-11-02')]);
      s = s.copyWith(dailySpend: [...s.dailySpend, spend('a', 500, '2026-11-20')]);
      s = rollover(s, 95000, '2026-11-28');
      final p = previousSpending(s)!;
      expect((p.start, p.length, p.total, p.dayOf(p.items.single)), ('2026-11-10', 18, 500, 11));
    });
  });

  test('categories compare by the same day and fold unknown ones into Other', () {
    final s = sample(now: const [], last: const []);
    final before = [
      spend('a', 1000, '2026-09-28', 'cat-transport'),
      spend('b', 300, '2026-09-30'),
      spend('c', 9999, '2026-10-20'), // After day 14.
    ];
    final started = start('2026-10-28', before: before);
    final state = started.copyWith(
      dailySpend: [
        ...before,
        spend('d', 400, '2026-10-29'),
        spend('e', 900, '2026-11-01', 'gone'),
        spend('f', 50, '2026-11-02', otherCategoryId),
      ],
    );
    expect(
      [for (final c in categoryTotals(state, today)) (c.category.id, c.now, c.before)],
      [(otherCategoryId, 950, 0), ('cat-food', 400, 300), ('cat-transport', 0, 1000)],
    );
    expect([for (final x in biggestExpenses(state, today)) x.id], ['e', 'd', 'f']);
    expect([for (final x in biggestExpenses(state, today, category: otherCategoryId, count: 1)) x.id], ['e']);
    expect(categoryTotals(s, today), isEmpty);
  });

  group('habits', () {
    test('daily totals fill quiet days, stop at 26 weeks and skip unreadable dates', () {
      final s = AppState(
        dailySpend: [
          spend('x', 9, '1970-01-01'),
          spend('a', 10, '2026-11-07'),
          spend('b', 5, '2026-11-07'),
          spend('future', 5, '2026-11-12'),
        ],
      );
      expect([for (final d in dailyTotals(s, today)) d.total], [15, 0, 0, 0]);
      expect(dailyTotals(const AppState(), today), isEmpty);
      expect(dailyTotals(AppState(dailySpend: [spend('a', 1, '2025-01-01')]), today), hasLength(26 * 7));
    });

    test('shades split the spending days in four', () {
      final shade = dayShades([for (var i = 0; i <= 8; i++) (date: '', total: i * 10.0)]);
      expect([for (var i = 0; i <= 8; i++) shade(i * 10)], [0, 1, 1, 2, 2, 3, 3, 4, 4]);
      expect(dayShades(const [])(5), 0);
    });

    test('the expensive weekday must be clear, and today does not count', () {
      List<DayTotal> days(int n, double Function(int weekday) f) => [
        for (var i = n - 1; i >= 0; i--)
          if (addDays(today, -i) case final d) (date: d, total: i == 0 ? 99999 : f(mondayIndex(d))),
      ];
      final saturdays = weekdayAverages(days(22, (w) => w == 5 ? 1500 : 1000));
      expect(saturdays, [1000, 1000, 1000, 1000, 1000, 1500, 1000]);
      expect(expensiveWeekday(saturdays), 5);
      expect(expensiveWeekday(weekdayAverages(days(22, (w) => w == 5 ? 1100 : 1000))), isNull);
      expect(expensiveWeekday(weekdayAverages(days(22, (w) => w > 4 ? 1500 : 500))), isNull);
      expect(weekdayAverages(days(14, (_) => 1)), isNull);
    });
  });

  test('the biggest days are named only when one or two weekdays hold most of them', () {
    List<DayTotal> days(double Function(int i, int weekday) f) => [
      for (var i = 0; i < 70; i++)
        if (addDays('2026-06-01', i) case final d) (date: d, total: f(i, mondayIndex(d))),
    ];
    expect(biggestWeekdays(days((i, w) => w == 4 || w == 5 ? 2000.0 + i : 500.0 + i)), [5, 4]);
    expect(biggestWeekdays(days((i, w) => w == 5 ? 2000.0 + i : (i % 3) * 100.0 + 1)), [5]);
    expect(
      biggestDaysTitle(days((i, w) => w == 4 || w == 5 ? 2000.0 + i : 500.0 + i)),
      'Your biggest days are mostly Fridays and Saturdays',
    );
    expect(biggestDaysTitle(days((i, w) => w == 5 ? 2000.0 + i : 0)), isNull, reason: 'too few big days');
    expect(biggestDaysTitle(days((i, _) => 500.0 + i)), isNull);
    expect(biggestDaysTitle(const []), isNull);
  });

  test('cycle rows end with this one as forecast, and every row adds up', () {
    final s = sample().copyWith(
      finishedCycles: const [
        FinishedCycle(
          start: '2026-09-28',
          end: '2026-10-28',
          moneyIn: 96900,
          billsPaid: 60000,
          billsCarried: 2500,
          spent: 31960,
          left: 2440,
          reserveBills: true,
        ),
      ],
    );
    final [last, now] = cycleRows(s, today);
    expect((last.bills, last.left, last.isForecast), (62500, 2440, false));
    expect((now.moneyIn, now.bills, now.spent, now.left, now.isForecast), (97440, 61500, 28820, 7120, true));
    for (final r in [last, now, ...cycleRows(start(today), today)]) {
      expect(r.bills + r.spent + r.left, r.moneyIn);
    }
  });

  group('headlines', () {
    FinishedCycle done(String start, String end, double left) => FinishedCycle(
      start: start,
      end: end,
      moneyIn: left,
      billsPaid: 0,
      billsCarried: 0,
      spent: 0,
      left: left,
      reserveBills: true,
    );

    test('good news, as in the mockup', () {
      final s = sample();
      expect(overviewHeadline(s, today).title, 'Fourteen days in, you’re ahead of last time.');
      expect(paydayHeadline(s, today).title, 'Keep this up and you reach payday with about KSh 7,120.');
      expect(paydayHeadline(s, today).text, contains('Rent is the biggest bill to come'));
      expect(trendsHeadline(s, today).title, 'You’ve spent KSh 3,230 less than last time.');
      final two = s.copyWith(
        finishedCycles: [done('2026-08-28', '2026-09-28', 1900), done('2026-09-28', '2026-10-28', 2440)],
      );
      expect(cyclesHeadline(two, today).title, 'This could be your best finish since September 2026.');
    });

    test('bad news is said plainly', () {
      final fast = sample(now: [for (final x in _now) x * 2]);
      expect(overviewHeadline(fast, today).title, 'Fourteen days in, you’re heading for a shortfall.');
      expect(paydayHeadline(fast, today).title, 'You’d run out on Sat 21 Nov.');
      expect(paydayHeadline(fast, today).text, contains('Keep it to KSh 583'));
      expect(trendsHeadline(fast, today).title, 'You’ve spent KSh 9,780 more than last time.');
      expect(
        cyclesHeadline(fast.copyWith(finishedCycles: [done('2026-09-28', '2026-10-28', 5)]), today).title,
        'This cycle needs some care.',
      );
      final broke = sample(now: [for (final x in _now) x * 9]);
      expect(overviewHeadline(broke, today).title, 'You’ve spent more than you had.');
      expect(paydayHeadline(broke, today).title, startsWith('You’re already KSh 19,650 short.'));
    });

    test('level with last time', () {
      final s = sample(now: [for (final x in _last.take(14)) x * 97 ~/ 100]);
      expect(overviewHeadline(s, today).title, contains('level with last time'));
      expect(trendsHeadline(s, today).title, 'You’re spending about the same as last time.');
    });

    test('what if follows the plan being tried', () {
      final s = sample();
      expect(
        paydayHeadline(s, today, what: const WhatIf(perDay: 1500, purchase: 6000)).title,
        'You’d run out on Wed 25 Nov.',
      );
      final less = paydayHeadline(s, today, what: const WhatIf(perDay: 500));
      expect(less.title, 'You’d reach payday with KSh 14,430.');
      expect(less.text, contains('KSh 7,310 more'));
    });

    test('spending: the top one, the biggest move, or the one picked', () {
      final before = [spend('a', 1000, '2026-09-28', 'cat-transport'), spend('b', 400, '2026-09-30')];
      final s = start('2026-10-28', before: before).copyWith(
        dailySpend: [
          ...before,
          spend('c', 600, '2026-10-29'),
          spend('d', 200, '2026-10-30', 'cat-transport'),
        ],
      );
      expect(
        spendingHeadline(s, today).title,
        'Food & Groceries takes the most. Transport fell the furthest.',
      );
      final picked = spendingHeadline(s, today, category: 'cat-food');
      expect(picked.title, 'Food & Groceries took KSh 600.');
      expect(
        picked.text,
        'That is 75% of this cycle’s spending, and KSh 200 more than by this day last time.',
      );
    });

    test('too little to say never compares, on any day, with nothing recorded', () {
      final s = start('2026-10-28');
      for (var i = 0; i < 36; i++) {
        final date = addDays('2026-10-28', i);
        for (final h in [
          overviewHeadline(s, date),
          paydayHeadline(s, date),
          spendingHeadline(s, date),
          trendsHeadline(s, date),
          cyclesHeadline(s, date),
        ]) {
          expect(
            '${h.title} ${h.text}',
            isNot(matches(RegExp('last time|than last|-\\d|null|NaN'))),
            reason: date,
          );
        }
      }
      expect(overviewHeadline(s, '2026-10-28').title, 'A new pay cycle starts today.');
      expect(overviewHeadline(s, '2026-10-30').title, 'Three days in, you’ve spent KSh 0.');
      expect(spendingHeadline(s, today).title, 'Nothing spent yet.');
      expect(cyclesHeadline(s, today).title, 'Your first pay cycle on record.');
    });
  });
}
