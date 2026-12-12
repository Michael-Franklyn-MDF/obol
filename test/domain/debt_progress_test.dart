import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/backup.dart';
import 'package:obol/domain/calendar.dart';
import 'package:obol/domain/migrate.dart';
import 'package:obol/domain/models.dart';

Debt debt({double? start, String? end = '2027-02-22', DayOfMonth? day = const DayOfMonth.day(22)}) =>
    Debt(id: 'd', name: 'Loan', amount: 4000, dayOfMonth: day, endDate: end, startingBalance: start);

AppState withDebt(Debt d, {List<String> paid = const []}) => AppState(
  debts: [d],
  paidOccurrences: [for (final date in paid) PaidOccurrence(kind: DueKind.debt, itemId: d.id, date: date)],
);

void main() {
  group('debtProgress', () {
    test('no starting balance means no progress', () {
      final d = debt();
      expect(debtProgress(withDebt(d), d, '2026-12-12'), isNull);
    });

    test('with an end date, what is left is the repayments still to come', () {
      // 3 payments of 4,000 left (Dec, Jan, Feb) on a 20,000 loan.
      final d = debt(start: 20000);
      final p = debtProgress(withDebt(d), d, '2026-12-12')!;
      expect(p.left, 12000);
      expect(p.paid, 8000);
      expect(p.fraction, closeTo(0.4, 1e-9));
    });

    test('a finished debt is fully paid', () {
      final d = debt(start: 20000, end: '2026-11-22');
      final p = debtProgress(withDebt(d), d, '2026-12-12')!;
      expect(p.left, 0);
      expect(p.fraction, 1);
    });

    test('a starting balance below the scheduled amount shows no progress, not a negative', () {
      final d = debt(start: 5000);
      final p = debtProgress(withDebt(d), d, '2026-12-12')!;
      expect(p.left, 5000);
      expect(p.fraction, 0);
    });

    test('without an end date, payments marked paid count toward it', () {
      final d = debt(start: 20000, end: null);
      final state = withDebt(d, paid: ['2026-10-22', '2026-11-22']);
      final p = debtProgress(state, d, '2026-12-12')!;
      expect(p.left, 12000);
      expect(p.fraction, closeTo(0.4, 1e-9));
    });

    test('other items’ payments do not count', () {
      final d = debt(start: 20000, end: null);
      final state = AppState(
        debts: [d],
        paidOccurrences: const [
          PaidOccurrence(kind: DueKind.recurring, itemId: 'd', date: '2026-11-22'),
          PaidOccurrence(kind: DueKind.debt, itemId: 'other', date: '2026-11-22'),
        ],
      );
      expect(debtProgress(state, d, '2026-12-12')!.left, 20000);
    });
  });

  group('starting balance in saved data', () {
    test('older debts without one load unchanged and save in the same shape', () {
      final state = migrateState({
        'version': 4,
        'debts': [
          {'id': 'd', 'name': 'Loan', 'amount': 4000, 'dayOfMonth': 22, 'endDate': '2027-02-22', 'note': ''},
        ],
      });
      final d = state.debts.single;
      expect(d.startingBalance, isNull);
      expect(d.name, 'Loan');
      expect(d.endDate, '2027-02-22');
      expect(d.toJson().containsKey('startingBalance'), isFalse);
    });

    test('round trips through a backup', () {
      final restored = importBackup(exportBackup(withDebt(debt(start: 120000))));
      expect(restored.debts.single.startingBalance, 120000);
    });

    test('a missing, zero or broken value reads as not set', () {
      for (final value in [null, 0, -50, 'abc', double.nan]) {
        final state = migrateState({
          'version': 4,
          'debts': [
            {'id': 'd', 'name': 'Loan', 'amount': 4000, 'startingBalance': value},
          ],
        });
        expect(state.debts.single.startingBalance, isNull, reason: '$value');
      }
    });

    test('the field is written as a plain number', () {
      final json = jsonDecode(exportBackup(withDebt(debt(start: 120000)))) as Map<String, Object?>;
      final debts = json['debts']! as List<Object?>;
      expect((debts.single! as Map)['startingBalance'], 120000);
    });
  });
}
