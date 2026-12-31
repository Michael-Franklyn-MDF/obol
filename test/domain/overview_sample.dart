import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/dates.dart';
import 'package:obol/domain/models.dart';

const _now = [820, 1450, 560, 2100, 740, 690, 410, 640, 380, 1150, 900, 300, 2400, 470];
const _last = [
  1200, 640, 2350, 410, 1850, 760, 980, 2900, 520, 610, 1480, 930, 900, 710, 560, //
  1320, 2100, 480, 390, 1240, 870, 1750, 640, 300, 1150, 980, 1420, 760, 1080, 680,
];
const _notes = {1: 'Shoes', 3: 'Supper with friends', 9: 'Bus home', 10: 'Haircut', 12: 'Groceries'};
const _categories = [
  'cat-food',
  'cat-shopping',
  'cat-transport',
  'cat-food',
  'cat-entertainment',
  'cat-other',
];

/// A pay cycle from 28 October with money, bills and expenses like the ones
/// the desktop overview was designed with, seen best on 10 November.
/// Without [history] it is the first cycle; [days] and [spendMore] change how
/// long and how much was spent.
/// [long] adds spending back to June, heaviest on Fridays and Saturdays.
AppState overviewSample({bool history = true, int days = 14, int spendMore = 1, bool long = false}) {
  List<DailySpend> spending(String id, List<int> amounts, String from, int times) => [
    for (final (i, x) in amounts.indexed)
      DailySpend(
        id: '$id$i',
        amount: (x * times).toDouble(),
        category: _categories[(i * 5 + x ~/ 100) % _categories.length],
        date: addDays(from, i),
        note: id == 'n' ? _notes[i] ?? '' : '',
      ),
  ];
  final s = configureCycle(
    AppState(
      dailySpend: [
        if (long)
          ...spending(
            'e',
            [
              for (var i = 0; i < 119; i++)
                400 + i * 37 % 500 + (i % 7 == 4 || i % 7 == 5 ? 1300 : 0) - (i % 11 == 3 ? 400 : 0),
            ],
            '2026-06-01',
            1,
          ),
        if (history) ...spending('l', _last, '2026-09-28', 1),
      ],
      recurring: const [
        RecurringExpense(id: 'net', name: 'Home internet', amount: 3500, dayOfMonth: DayOfMonth.day(15)),
        RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
      ],
      oneOffs: const [OneOffCost(id: 'wed', name: 'Wedding', amount: 5000, date: '2026-11-21')],
      debts: const [Debt(id: 'sacco', name: 'SACCO', amount: 8000, dayOfMonth: DayOfMonth.day(25))],
    ),
    const CycleSetup(
      nextPayday: '2026-11-28',
      frequency: Frequency.monthly,
      expectedIncome: 95000,
      balance: 97440,
      reserveBills: true,
    ),
    '2026-10-28',
  );
  return s.copyWith(
    dailySpend: [...s.dailySpend, ...spending('n', _now.take(days).toList(), '2026-10-28', spendMore)],
    finishedCycles: [
      if (history)
        for (final (month, bills, left) in [
          (6, 58000, 1300),
          (7, 59500, 1400),
          (8, 56000, 3200),
          (9, 61500, 1900),
          (10, 62000, 2440),
        ])
          FinishedCycle(
            start: formatDateKey(2026, month - 1, 28),
            end: formatDateKey(2026, month, 28),
            moneyIn: 97000,
            billsPaid: bills.toDouble(),
            billsCarried: 0,
            spent: (97000 - bills - left).toDouble(),
            left: left.toDouble(),
            reserveBills: true,
          ),
    ],
  );
}

/// [state] with [count] finished cycles of [days] days, one of them short and
/// one with bills kept out of the balance.
AppState withCycles(AppState state, int count, {int days = 30}) => state.copyWith(
  finishedCycles: [
    for (var i = count; i > 0; i--)
      FinishedCycle(
        start: addDays('2026-10-28', -days * i),
        end: addDays('2026-10-28', -days * (i - 1)),
        moneyIn: 97000,
        billsPaid: i == 3 ? 0 : 60000,
        billsCarried: 0,
        spent: i == 3 ? 95000 : (i == 2 ? 38200 : 35000 - i * 100),
        left: i == 3 ? 2000 : (i == 2 ? -1200 : 2000 + i * 100),
        reserveBills: i != 3,
      ),
  ],
);
