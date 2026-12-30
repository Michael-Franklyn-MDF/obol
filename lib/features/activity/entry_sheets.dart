import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';

/// What an expense was, to read. Changing it is one step further, on the
/// keypad.
Future<void> showSpendSheet(BuildContext context, DailySpend entry) {
  final store = context.storeRead;
  final category = store.state.categoryFor(entry.category);
  return showObolSheet<void>(
    context,
    title: entry.note.isNotEmpty ? entry.note : category.name,
    eyebrow: 'Expense',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(entry.amount, style: Styles.display),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            RowTile(icon: iconForCategory(category), title: 'Category', detail: category.name),
            RowTile(icon: Icons.event_rounded, title: 'Date', detail: _day(entry.date, store.today)),
          ],
        ),
        const SizedBox(height: Space.xl),
        DangerButton(
          onPressed: () {
            final before = store.deleteSpend(entry.id);
            Navigator.pop(sheet);
            showMessage(
              context,
              'Expense of ${formatMoney(entry.amount)} deleted',
              onUndo: () => store.restore(before),
            );
          },
          child: const Text('Delete expense'),
        ),
        const SizedBox(height: Space.s),
        TextButton(
          onPressed: () {
            Navigator.pop(sheet);
            context.push('/entry?id=${Uri.encodeQueryComponent(entry.id)}');
          },
          child: const Text('Edit expense'),
        ),
      ],
    ),
  );
}

/// Income received this pay cycle, to read or delete.
Future<void> showIncomeSheet(BuildContext context, ReceivedIncome income) {
  final store = context.storeRead;
  return showObolSheet<void>(
    context,
    title: income.note.isNotEmpty ? income.note : 'Income received',
    eyebrow: 'Income',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(income.amount, style: Styles.display),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            RowTile(icon: Icons.event_rounded, title: 'Date', detail: _day(income.date, store.today)),
            const RowTile(
              icon: Icons.south_west_rounded,
              title: 'Income',
              detail: 'Added to your money until payday.',
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        DangerButton(
          onPressed: () {
            final before = store.deleteIncome(income.id);
            Navigator.pop(sheet);
            showMessage(
              context,
              'Income of ${formatMoney(income.amount)} deleted',
              onUndo: () => store.restore(before),
            );
          },
          child: const Text('Delete income'),
        ),
      ],
    ),
  );
}

/// "Tuesday 10 November · Today", or just the date when it is further off.
String _day(String date, String today) {
  final near = formatRelativeDate(date, today);
  return near == formatShortDate(date) ? formatLongDate(date) : '${formatLongDate(date)} · $near';
}
