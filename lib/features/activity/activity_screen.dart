import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../home/home_screen.dart';
import '../tab_page.dart';

/// Everything spent and received, newest first, grouped by day.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final received = state.cycle?.received ?? const <ReceivedIncome>[];
    final days = <String>{for (final x in state.dailySpend) x.date, for (final x in received) x.date}.toList()
      ..sort((a, b) => b.compareTo(a));

    return TabPage(
      children: [
        _WeekPanel(days: spentPerDay(state, store.today)),
        const SizedBox(height: Space.xl),
        if (days.isEmpty)
          EmptyState(
            title: 'No activity yet',
            message: 'Expenses you add and income you record will show here, grouped by day.',
            action: OutlinedButton(
              onPressed: () => context.push('/entry?kind=income'),
              child: const Text('Record income'),
            ),
          ),
        for (final day in days)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.l),
            child: _DayGroup(day: day, state: state, received: received.where((x) => x.date == day).toList()),
          ),
      ],
    );
  }
}

/// The last seven days as bars, today's in citron.
class _WeekPanel extends StatelessWidget {
  const _WeekPanel({required this.days});
  final List<({String date, double total})> days;

  static const _barHeight = 96.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final most = days.fold(0.0, (m, d) => math.max(m, d.total));
    return TabPanel(
      title: 'Activity',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: Space.m,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: Space.xs, bottom: 6),
                    child: Text(
                      'Spent in 7 days',
                      style: Styles.small.copyWith(fontSize: 14, color: c.heroMuted),
                    ),
                  ),
                  MoneyText(
                    sumAmounts(days.map((d) => d.total)),
                    style: money(30),
                    color: c.onHero,
                    symbolColor: c.heroMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.l),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, d) in days.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _Bar(
                        date: d.date,
                        total: d.total,
                        height: most > 0 ? math.max(6, d.total / most * _barHeight) : 6,
                        today: i == days.length - 1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.date, required this.total, required this.height, required this.today});
  final String date;
  final double total;
  final double height;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Styles.small.copyWith(
      fontSize: 12,
      color: c.onHero,
      fontWeight: today ? FontWeight.w700 : FontWeight.w400,
    );
    return Semantics(
      container: true,
      label: '${today ? 'Today' : formatLongDate(date)}, ${formatMoney(total)} spent',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatCompact(total), maxLines: 1, style: style),
          ),
          const SizedBox(height: Space.xs),
          TweenAnimationBuilder<double>(
            tween: Tween(end: height),
            duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (context, h, _) => Container(
              height: h,
              decoration: BoxDecoration(
                color: today ? c.pop : c.onHero.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(math.min(10, h / 2)),
              ),
            ),
          ),
          const SizedBox(height: Space.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(weekdayShort(mondayIndex(date)), maxLines: 1, style: style),
          ),
        ],
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.day, required this.state, required this.received});
  final String day;
  final AppState state;
  final List<ReceivedIncome> received;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final spends = state.dailySpend.where((x) => x.date == day).toList().reversed.toList();
    final total = sumAmounts(spends.map((x) => x.amount));
    final label = formatRelativeDate(day, store.today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          inset: true,
          label == formatShortDate(day) ? formatLongDate(day) : '$label · ${formatShortDate(day)}',
          trailing: spends.isEmpty ? null : 'Spent ${formatMoney(total)}',
        ),
        ListGroup(
          flat: true,
          children: [
            for (final x in received)
              RowTile(
                icon: Icons.south_west_rounded,
                title: x.note.isNotEmpty ? x.note : 'Income received',
                detail: 'Income',
                amount: x.amount,
                amountPrefix: '+ ',
                onTap: () => _showIncome(context, x),
              ),
            for (final x in spends) SpendRow(entry: x, state: state, today: store.today),
          ],
        ),
      ],
    );
  }

  void _showIncome(BuildContext context, ReceivedIncome x) => showObolSheet<void>(
    context,
    title: x.note.isNotEmpty ? x.note : 'Income received',
    eyebrow: 'Income · ${formatLongDate(x.date)}',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(x.amount),
        const SizedBox(height: Space.s),
        Text('Added to your money until payday.', style: Styles.body.copyWith(color: sheet.colors.muted)),
        const SizedBox(height: Space.xl),
        DangerButton(
          onPressed: () {
            final before = sheet.storeRead.deleteIncome(x.id);
            Navigator.pop(sheet);
            showMessage(context, 'Income deleted', onUndo: () => context.storeRead.restore(before));
          },
          child: const Text('Delete income'),
        ),
      ],
    ),
  );
}
