import 'dart:math' as math;

import 'dates.dart';
import 'models.dart';

/// A plan item falling due on a specific date.
final class DueItem {
  const DueItem(this.item, this.date);
  final PlanItem item;
  final String date;

  DueKind get kind => item.kind;
  String get key => Bill.keyFor(kind, item.id, date);

  Bill toBill() => Bill(key: key, id: item.id, kind: kind, name: item.name, amount: item.amount, date: date);
}

bool isPaid(AppState state, DueKind kind, Id itemId, String date) =>
    state.paidOccurrences.any((p) => p.kind == kind && p.itemId == itemId && p.date == date);

int? _dayForMonth(DayOfMonth? dayOfMonth, int year, int month) {
  if (dayOfMonth == null) return null;
  final length = daysInMonth(year, month);
  return dayOfMonth.isLast ? length : math.min(dayOfMonth.day!, length);
}

bool _matchesMonthlyDay(DayOfMonth? dayOfMonth, String date) {
  final d = parseDateKey(date);
  return _dayForMonth(dayOfMonth, d.year, d.month) == d.day;
}

bool _isDue(PlanItem item, String date) => switch (item) {
  OneOffCost(date: final dueDate) => dueDate == date,
  RecurringExpense(:final dayOfMonth) => _matchesMonthlyDay(dayOfMonth, date),
  Debt(:final dayOfMonth, :final endDate) =>
    (endDate == null || date.compareTo(endDate) <= 0) && _matchesMonthlyDay(dayOfMonth, date),
};

/// All plan items in the order the v2 app uses: recurring, debts, one-offs.
Iterable<PlanItem> _allItems(AppState state) => [...state.recurring, ...state.debts, ...state.oneOffs];

List<DueItem> dueItemsForDate(AppState state, String date) {
  if (!isValidDateString(date)) return const [];
  return [
    for (final item in _allItems(state))
      if (_isDue(item, date)) DueItem(item, date),
  ];
}

List<DueItem> dueItemsForRange(AppState state, String from, String to) {
  if (!isValidDateString(from) || !isValidDateString(to) || from.compareTo(to) > 0) return const [];
  final results = <DueItem>[];
  for (var date = from; date.compareTo(to) <= 0; date = addDays(date, 1)) {
    results.addAll(dueItemsForDate(state, date));
  }
  return results;
}

/// Unpaid due items in a range, as bills.
List<Bill> unpaidBills(AppState state, String from, String to) => [
  for (final due in dueItemsForRange(state, from, to))
    if (!isPaid(state, due.kind, due.item.id, due.date)) due.toBill(),
];

/// The date of a debt's last payment: its due day in the end date's month,
/// or the month before when the end date comes before that due day. Null
/// when the debt has no due day or no end date.
String? lastPaymentDate(Debt debt) {
  final endDate = debt.endDate;
  if (debt.dayOfMonth == null || endDate == null || !isValidDateString(endDate)) return null;
  final end = parseDateKey(endDate);
  var (y, m) = (end.year, end.month);
  var date = formatDateKey(y, m, _dayForMonth(debt.dayOfMonth, y, m)!);
  if (date.compareTo(endDate) > 0) {
    m--;
    if (m < 1) {
      m = 12;
      y--;
    }
    date = formatDateKey(y, m, _dayForMonth(debt.dayOfMonth, y, m)!);
  }
  return date;
}

/// Repayments of [debt] still to come from [today] up to its end date, or
/// null when it has no due day or no end date (no fixed finish).
int? paymentsLeft(Debt debt, String today) {
  final endDate = debt.endDate;
  if (debt.dayOfMonth == null || endDate == null || !isValidDateString(today)) return null;
  final start = parseDateKey(today);
  final end = parseDateKey(endDate);
  var count = 0;
  for (var y = start.year, m = start.month; y < end.year || (y == end.year && m <= end.month);) {
    final date = formatDateKey(y, m, _dayForMonth(debt.dayOfMonth, y, m)!);
    if (date.compareTo(today) >= 0 && date.compareTo(endDate) <= 0) count++;
    m++;
    if (m > 12) {
      m = 1;
      y++;
    }
  }
  return count;
}

/// How far a debt is paid off, from its starting balance.
final class DebtProgress {
  const DebtProgress({required this.start, required this.left});

  /// What was owed when repayments started.
  final double start;

  /// What is still owed.
  final double left;

  double get paid => start - left;

  /// Share paid off, from 0 to 1.
  double get fraction => start > 0 ? (paid / start).clamp(0.0, 1.0) : 0;
}

/// Progress on [debt], or null when it has no starting balance.
///
/// With a due day and an end date, what is left is the repayments still to
/// come, as on the debt card. Without them there is no schedule, so what is
/// left is the starting balance less the repayments marked paid in Obol.
DebtProgress? debtProgress(AppState state, Debt debt, String today) {
  final start = debt.startingBalance;
  if (start == null || start <= 0) return null;
  final payments = paymentsLeft(debt, today);
  final double left;
  if (payments != null) {
    left = math.min(start, debt.amount * payments);
  } else {
    final paidCount = state.paidOccurrences
        .where((p) => p.kind == DueKind.debt && p.itemId == debt.id)
        .length;
    left = math.max(0, start - debt.amount * paidCount);
  }
  return DebtProgress(start: start, left: left);
}
