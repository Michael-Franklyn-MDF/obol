import 'package:flutter_test/flutter_test.dart';
import 'package:obol/domain/calendar.dart';
import 'package:obol/domain/models.dart';

Debt debt({DayOfMonth? day = const DayOfMonth.day(22), String? end}) =>
    Debt(id: 'd', name: 'Loan', amount: 4000, dayOfMonth: day, endDate: end);

void main() {
  test('counts repayments from today to the end date, inclusive', () {
    // 22 Dec 2026, 22 Jan and 22 Feb 2027.
    expect(paymentsLeft(debt(end: '2027-02-22'), '2026-12-12'), 3);
  });

  test('skips this month once its due day has passed', () {
    expect(paymentsLeft(debt(end: '2027-02-22'), '2026-12-23'), 2);
  });

  test('an end date before the due day leaves out that month', () {
    expect(paymentsLeft(debt(end: '2027-02-10'), '2026-12-12'), 2);
  });

  test('last-day debts land on each month’s last day', () {
    expect(paymentsLeft(debt(day: const DayOfMonth.last(), end: '2027-02-28'), '2026-12-31'), 3);
  });

  test('a finished debt has none left', () {
    expect(paymentsLeft(debt(end: '2026-11-22'), '2026-12-12'), 0);
  });

  test('no end date or no due day means no fixed finish', () {
    expect(paymentsLeft(debt(), '2026-12-12'), isNull);
    expect(paymentsLeft(debt(day: null, end: '2027-02-22'), '2026-12-12'), isNull);
  });
}
