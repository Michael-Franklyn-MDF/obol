import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../plan/plan_item_sheet.dart';

/// Details of one bill occurrence, with Mark paid / Mark unpaid and Edit.
Future<void> showBillSheet(BuildContext context, Bill bill) => showObolSheet<void>(
  context,
  title: bill.name,
  eyebrow: '${labelForKind(bill.kind)} bill',
  builder: (sheetContext) => _BillDetails(bill: bill, hostContext: context),
);

/// Records [bill] as paid and says what is safe now, with Undo.
void markBillPaid(BuildContext context, Bill bill) {
  final store = context.storeRead;
  final before = store.markPaid(bill);
  showMessage(
    context,
    '${bill.name} paid · ${formatMoney(store.allowanceToday.safe)} safe today',
    onUndo: () => store.restore(before),
  );
}

/// Takes back [markBillPaid].
void markBillUnpaid(BuildContext context, Bill bill) {
  context.storeRead.unmarkPaid(bill);
  showMessage(context, '${bill.name} marked as not paid');
}

class _BillDetails extends StatelessWidget {
  const _BillDetails({required this.bill, required this.hostContext});
  final Bill bill;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final paid = store.isPaidBill(bill);
    final overdue = !paid && bill.date.compareTo(store.today) < 0;
    final item = _findItem(store.state, bill);
    final cycle = store.state.cycle;
    final reserved =
        cycle != null && cycle.reserveBills && store.allowanceToday.bills.any((b) => b.key == bill.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(bill.amount, style: Styles.display),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            RowTile(
              icon: Icons.event_rounded,
              title: 'Due',
              detail: '${formatLongDate(bill.date)} · ${formatRelativeDate(bill.date, store.today)}',
            ),
            RowTile(
              icon: paid
                  ? Icons.check_circle_rounded
                  : (overdue ? Icons.error_outline_rounded : Icons.schedule_rounded),
              title: paid ? 'Paid' : (overdue ? 'Overdue' : 'Not paid yet'),
              detail: paid
                  ? 'Recorded as paid.'
                  : reserved
                  ? 'Set aside from your money until payday.'
                  : 'Not set aside from your allowance.',
            ),
            if (item != null && item.note.isNotEmpty)
              RowTile(icon: Icons.notes_rounded, title: 'Note', detail: item.note),
          ],
        ),
        const SizedBox(height: Space.xl),
        if (paid)
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              markBillUnpaid(hostContext, bill);
            },
            child: const Text('Mark as not paid'),
          )
        else
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              markBillPaid(hostContext, bill);
            },
            child: const Text('Mark as paid'),
          ),
        if (item != null) ...[
          const SizedBox(height: Space.s),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showPlanItemSheet(hostContext, kind: item.kind, item: item);
            },
            child: Text(
              'Edit ${labelForKind(bill.kind).toLowerCase()} item',
              style: Styles.label.copyWith(color: c.text),
            ),
          ),
        ],
      ],
    );
  }
}

PlanItem? _findItem(AppState state, Bill bill) {
  final Iterable<PlanItem> items = switch (bill.kind) {
    DueKind.recurring => state.recurring,
    DueKind.oneOff => state.oneOffs,
    DueKind.debt => state.debts,
  };
  for (final x in items) {
    if (x.id == bill.id) return x;
  }
  return null;
}

/// A bill row for lists.
class BillRow extends StatelessWidget {
  const BillRow({
    super.key,
    required this.bill,
    required this.today,
    this.paid = false,
    this.dateBadge = false,
    this.showDate = true,
  });
  final Bill bill;
  final String today;
  final bool paid;

  /// Lead with a date badge, with how far off the bill is in the detail.
  final bool dateBadge;

  /// Leave the date out under a heading that already gives it.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final overdue = !paid && bill.date.compareTo(today) < 0;
    final days = daysBetween(today, bill.date);
    return RowTile(
      icon: iconForName(bill.name),
      leading: dateBadge
          ? DateBadge(
              weekday: weekdayShort(mondayIndex(bill.date)),
              day: parseDateKey(bill.date).day,
              alert: overdue,
            )
          : null,
      title: bill.name,
      detail: [
        if (!dateBadge && showDate) formatRelativeDate(bill.date, today),
        labelForKind(bill.kind),
        if (paid) 'Paid',
        if (overdue)
          'Overdue'
        else if (dateBadge)
          switch (days) {
            0 => 'Due today',
            1 => 'Due tomorrow',
            _ => 'In $days days',
          },
      ].join(' · '),
      amount: bill.amount,
      strike: paid,
      amountColor: overdue ? context.colors.danger : null,
      onTap: () => showBillSheet(context, bill),
    );
  }
}
