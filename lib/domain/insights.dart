/// The sums behind the desktop overview: pace, the forecast to payday,
/// comparisons with the last cycle, and habits. Read-only, and always as of
/// the date passed in, which is the backup's date rather than the computer's.
library;

import 'dart:math' as math;

import 'cycle.dart';
import 'dates.dart';
import 'models.dart';
import 'money.dart';

double _total(Iterable<DailySpend> items) => roundMoney(items.fold(0.0, (n, x) => n + x.amount));

double _cost(Iterable<Bill> bills) => roundMoney(bills.fold(0.0, (n, b) => n + b.amount));

/// The payday before [date], the inverse of [nextPayday].
String previousPayday(String date, Frequency frequency) {
  switch (frequency) {
    case Frequency.weekly:
      return addDays(date, -7);
    case Frequency.fortnightly:
      return addDays(date, -14);
    case Frequency.twiceMonthly:
      final d = parseDateKey(date);
      if (d.day > 15) return formatDateKey(d.year, d.month, 15);
      return dateKeyOf(DateTime.utc(d.year, d.month, 0));
    case Frequency.monthly:
      final d = parseDateKey(date);
      final month = DateTime.utc(d.year, d.month - 1, 1);
      return formatDateKey(month.year, month.month, math.min(d.day, daysInMonth(month.year, month.month)));
  }
}

/// Everyday spending inside one cycle, by day number (the first day is 1).
final class CycleSpending {
  CycleSpending({required this.start, required this.length, required this.items});
  final String start;

  /// Days in the whole cycle.
  final int length;
  final List<DailySpend> items;

  /// The day number [x] counts on. Entries dated outside the cycle count on
  /// its nearest day, so nothing goes missing from the totals.
  int dayOf(DailySpend x) => (daysBetween(start, x.date) + 1).clamp(1, length);

  double get total => _total(items);

  Iterable<DailySpend> upTo(int day) => items.where((x) => dayOf(x) <= day);

  /// The total spent by the end of each day, from day 1 to [days].
  List<double> running(int days) {
    final perDay = List.filled(days, 0.0);
    for (final x in items) {
      final day = dayOf(x);
      if (day <= days) perDay[day - 1] += x.amount;
    }
    var sum = 0.0;
    return [for (final x in perDay) sum = roundMoney(sum + x)];
  }
}

/// The running cycle's own spending: what was not already out of its opening
/// balance.
CycleSpending? currentSpending(AppState state, String today) {
  final cycle = state.cycle;
  if (cycle == null) return null;
  return CycleSpending(
    start: cycle.start,
    length: math.max(daysBetween(cycle.start, cycle.nextPayday), daysBetween(cycle.start, today) + 1),
    items: [
      for (final x in state.dailySpend)
        if (!cycle.capturedSpend.containsKey(x.id)) x,
    ],
  );
}

/// Spending in the cycle before the running one, or null when there is not
/// enough to compare with. Without a saved record its dates are worked back
/// from the pay frequency, and only used if spending was being recorded by
/// then: a half-filled cycle would make this one look worse than it is.
CycleSpending? previousSpending(AppState state) {
  final cycle = state.cycle;
  if (cycle == null) return null;
  final saved = state.finishedCycles.lastOrNull;
  final recorded = saved != null && saved.end == cycle.start;
  final start = recorded ? saved.start : previousPayday(cycle.start, cycle.frequency);
  final before = [
    for (final x in state.dailySpend)
      if (cycle.capturedSpend.containsKey(x.id) && _isReal(x)) x,
  ];
  final items = [
    for (final x in before)
      if (x.date.compareTo(start) >= 0) x,
  ];
  if (items.isEmpty) return null;
  if (!recorded && !before.any((x) => x.date.compareTo(addDays(start, 2)) <= 0)) return null;
  return CycleSpending(start: start, length: math.max(1, daysBetween(start, cycle.start)), items: items);
}

/// False for entries whose date was unreadable and fell back to 1970.
bool _isReal(DailySpend x) => x.date.compareTo('2000-01-01') >= 0;

// To payday -------------------------------------------------------------------

/// Changes to try out. Nothing here is ever saved.
final class WhatIf {
  const WhatIf({this.perDay, this.purchase = 0, this.billAmounts = const {}, this.without = const {}});

  /// Everyday spending per day from tomorrow; null keeps the current pace.
  final double? perDay;

  /// A one-off purchase, made tomorrow.
  final double purchase;

  /// New amounts for unpaid bills, by [Bill.key].
  final Map<String, double> billAmounts;

  /// Unpaid bills to leave out, by [Bill.key].
  final Set<String> without;

  bool get isEmpty => perDay == null && purchase == 0 && billAmounts.isEmpty && without.isEmpty;

  WhatIf copyWith({
    double? Function()? perDay,
    double? purchase,
    Map<String, double>? billAmounts,
    Set<String>? without,
  }) => WhatIf(
    perDay: perDay == null ? this.perDay : perDay(),
    purchase: purchase ?? this.purchase,
    billAmounts: billAmounts ?? this.billAmounts,
    without: without ?? this.without,
  );
}

typedef BalanceDay = ({String date, double balance, List<Bill> bills});

/// Where the balance has been and where it is heading.
final class Forecast {
  const Forecast({
    required this.day,
    required this.pace,
    required this.perDay,
    required this.past,
    required this.ahead,
    required this.left,
    required this.runsOut,
    required this.affordable,
  });

  /// Today's day number in the cycle, from 1.
  final int day;

  /// Average everyday spending per day so far, today included.
  final double pace;

  /// The daily spending this forecast uses.
  final double perDay;

  /// The balance at the end of each day so far; the last one is today.
  final List<BalanceDay> past;

  /// The expected balance for each coming day; the last one is payday, before
  /// any pay arrives. Empty once payday has come.
  final List<BalanceDay> ahead;

  /// What should be left at payday once every bill is paid. Below zero when
  /// the money runs short.
  final double left;

  /// The first day the balance is below zero.
  final String? runsOut;

  /// The most that can be spent a day and still reach payday, or null on the
  /// last day.
  final double? affordable;
}

/// Rounds a daily average so it reads well and adds up on screen.
double _roundPace(double value) => value >= 100 ? jsRound(value / 10) * 10 : roundMoney(value);

Forecast? forecast(AppState state, String today, {WhatIf what = const WhatIf()}) {
  final cycle = state.cycle;
  final spending = currentSpending(state, today);
  if (cycle == null || spending == null) return null;
  final a = allowance(state, today);
  final day = math.max(1, daysBetween(cycle.start, today) + 1);

  final pace = _roundPace(spending.total / day);
  final perDay = what.perDay ?? pace;

  final past = <BalanceDay>[
    for (var i = 1; i <= day; i++)
      if (addDays(cycle.start, i - 1) case final date)
        (
          date: date,
          bills: const [],
          balance: roundMoney(
            a.balance +
                _total(spending.items.where((x) => x.date.compareTo(date) > 0)) +
                cycle.payments.where((p) => p.date.compareTo(date) > 0).fold(0.0, (n, p) => n + p.amount) -
                cycle.received.where((r) => r.date.compareTo(date) > 0).fold(0.0, (n, r) => n + r.amount),
          ),
        ),
  ];

  // Bills that were kept out of the balance never come out of it.
  final bills = [
    if (cycle.reserveBills)
      for (final b in a.bills)
        if (!what.without.contains(b.key))
          Bill(
            key: b.key,
            id: b.id,
            kind: b.kind,
            name: b.name,
            amount: what.billAmounts[b.key] ?? b.amount,
            date: b.date,
          ),
  ];

  final ahead = <BalanceDay>[];
  final days = daysBetween(today, cycle.nextPayday);
  var balance = a.balance - what.purchase;
  for (var i = 1; i <= days; i++) {
    final date = addDays(today, i);
    final due = [
      for (final b in bills)
        // Overdue bills and today's go out tomorrow.
        if (b.date == date || (i == 1 && b.date.compareTo(date) < 0)) b,
    ];
    // Payday itself is spent from the next pay.
    balance = roundMoney(balance - _cost(due) - (i < days ? perDay : 0));
    ahead.add((date: date, balance: balance, bills: due));
  }

  final toSpend = a.balance - what.purchase - _cost(bills);
  return Forecast(
    day: day,
    pace: pace,
    perDay: perDay,
    past: past,
    ahead: ahead,
    left: roundMoney(toSpend - perDay * math.max(0, days - 1)),
    runsOut: a.balance < 0 ? today : ahead.where((d) => d.balance < 0).firstOrNull?.date,
    affordable: days > 1 ? math.max(0, (toSpend / (days - 1)).floorToDouble()) : null,
  );
}

// Where it goes ---------------------------------------------------------------

typedef CategoryTotal = ({Category category, double now, double? before});

/// Spending by category, most first, against the same day of the last cycle.
List<CategoryTotal> categoryTotals(AppState state, String today) {
  final current = currentSpending(state, today);
  if (current == null) return const [];
  final previous = previousSpending(state);
  final day = daysBetween(current.start, today) + 1;

  Map<Id, double> byCategory(Iterable<DailySpend> items) {
    final totals = <Id, double>{};
    for (final x in items) {
      final id = state.categoryFor(x.category).id;
      totals[id] = roundMoney((totals[id] ?? 0) + x.amount);
    }
    return totals;
  }

  final now = byCategory(current.items);
  final before = previous == null ? null : byCategory(previous.upTo(day));
  return [
    for (final id in {...now.keys, ...?before?.keys})
      (category: state.categoryFor(id), now: now[id] ?? 0, before: before == null ? null : before[id] ?? 0),
  ]..sort((a, b) {
    final byNow = b.now.compareTo(a.now);
    return byNow != 0 ? byNow : (b.before ?? 0).compareTo(a.before ?? 0);
  });
}

/// This cycle's biggest expenses, all or in one [category].
List<DailySpend> biggestExpenses(AppState state, String today, {Id? category, int count = 8}) {
  final items =
      [
        for (final x in currentSpending(state, today)?.items ?? const <DailySpend>[])
          if (category == null || state.categoryFor(x.category).id == category) x,
      ]..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : b.date.compareTo(a.date);
      });
  return items.take(count).toList();
}

// Trends ----------------------------------------------------------------------

typedef DayTotal = ({String date, double total});

/// Every day up to [today], from the first expense but at most [weeks] weeks
/// back. Quiet days are 0. Empty when nothing was recorded.
List<DayTotal> dailyTotals(AppState state, String today, {int weeks = 26}) {
  final totals = <String, double>{};
  for (final x in state.dailySpend) {
    if (_isReal(x) && x.date.compareTo(today) <= 0) totals[x.date] = (totals[x.date] ?? 0) + x.amount;
  }
  if (totals.isEmpty) return const [];
  final first = totals.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
  final oldest = addDays(today, 1 - weeks * 7);
  final start = first.compareTo(oldest) < 0 ? oldest : first;
  return [
    for (var i = 0; i <= daysBetween(start, today); i++)
      if (addDays(start, i) case final date) (date: date, total: roundMoney(totals[date] ?? 0)),
  ];
}

/// Steps for shading days from 1 (little) to 4 (a lot); 0 is nothing spent.
/// Each step holds about a quarter of the days with spending.
int Function(double total) dayShades(List<DayTotal> days) {
  final spent = [
    for (final d in days)
      if (d.total > 0) d.total,
  ]..sort();
  return (total) {
    if (total <= 0 || spent.isEmpty) return 0;
    final below = spent.where((x) => x < total).length;
    return math.min(4, 1 + below * 4 ~/ spent.length);
  };
}

/// Average spending for Monday to Sunday, quiet days included. Today is left
/// out, because it is not over. Null until every weekday has come up twice.
List<double>? weekdayAverages(List<DayTotal> days) {
  if (days.length < 15) return null;
  final totals = List.filled(7, 0.0), counts = List.filled(7, 0);
  for (final d in days.take(days.length - 1)) {
    totals[mondayIndex(d.date)] += d.total;
    counts[mondayIndex(d.date)]++;
  }
  return [for (var i = 0; i < 7; i++) roundMoney(totals[i] / counts[i])];
}

/// The weekday that clearly costs the most: at least 15% above the average.
int? expensiveWeekday(List<double>? averages) {
  if (averages == null) return null;
  final top = averages.reduce(math.max);
  final mean = averages.reduce((a, b) => a + b) / 7;
  if (top <= 0 || top < mean * 1.15) return null;
  if (averages.where((x) => x == top).length > 1) return null;
  return averages.indexOf(top);
}

/// The one or two weekdays that hold most of the biggest days, the most
/// frequent first. Empty when they are spread out or there are too few.
List<int> biggestWeekdays(List<DayTotal> days) {
  final shade = dayShades(days);
  final big = [
    for (final d in days)
      if (shade(d.total) == 4) mondayIndex(d.date),
  ];
  if (big.length < 6) return const [];
  final counts = List.filled(7, 0);
  for (final day in big) {
    counts[day]++;
  }
  final order = [for (var i = 0; i < 7; i++) i]..sort((a, b) => counts[b].compareTo(counts[a]));
  final [first, second, third, ...] = [for (final day in order) counts[day]];
  // A close second is named too: 9 Saturdays and 8 Fridays are not "mostly Saturdays".
  if (first > big.length / 2 && second * 2 < first) return [order[0]];
  return first + second > big.length / 2 && second > third ? [order[0], order[1]] : const [];
}

// Pay cycles ------------------------------------------------------------------

typedef CycleRow = ({
  String start,
  String end,
  double moneyIn,
  double bills,
  double spent,
  double left,
  bool billsKnown,
  bool isForecast,
});

/// Finished cycles, oldest first, then the running one as it should end.
List<CycleRow> cycleRows(AppState state, String today) {
  final cycle = state.cycle;
  final f = forecast(state, today);
  return [
    for (final c in state.finishedCycles)
      (
        start: c.start,
        end: c.end,
        moneyIn: c.moneyIn,
        bills: roundMoney(c.billsPaid + c.billsCarried),
        spent: c.spent,
        left: c.left,
        billsKnown: c.reserveBills,
        isForecast: false,
      ),
    if (cycle != null && f != null)
      if (cycleSoFar(state, cycle, today) case final c)
        (
          start: c.start,
          end: cycle.nextPayday,
          moneyIn: c.moneyIn,
          bills: roundMoney(c.billsPaid + c.billsCarried),
          spent: roundMoney(c.spent + c.left - f.left),
          left: f.left,
          billsKnown: c.reserveBills,
          isForecast: true,
        ),
  ];
}
