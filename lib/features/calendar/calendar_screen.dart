import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/calendar.dart';
import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/motion.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/done_button.dart';
import '../bills/bill_sheet.dart';
import '../home/home_screen.dart';
import '../tab_page.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late String _selected = context.storeRead.today;
  late int _year = int.parse(_selected.substring(0, 4));
  late int _month = int.parse(_selected.substring(5, 7));

  void _shiftMonth(int delta) => setState(() {
    final d = DateTime.utc(_year, _month + delta);
    _year = d.year;
    _month = d.month;
  });

  void _goToday() => setState(() {
    _selected = context.storeRead.today;
    _year = int.parse(_selected.substring(0, 4));
    _month = int.parse(_selected.substring(5, 7));
  });

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final wide = context.isWide;
    final panel = _MonthPanel(
      year: _year,
      month: _month,
      selected: _selected,
      onSelect: (d) => setState(() => _selected = d),
      onShift: _shiftMonth,
      onToday: _goToday,
    );
    final agenda = _Agenda(date: _selected, state: store.state, today: store.today);

    if (!wide) {
      return TabPage(
        children: [
          panel,
          const SizedBox(height: Space.xl),
          agenda,
        ],
      );
    }
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: Rise(1, child: panel)),
                const SizedBox(width: 40),
                Expanded(flex: 4, child: Rise(2, child: agenda)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The month on its blue panel, with bills, spending and payday marked.
class _MonthPanel extends StatelessWidget {
  const _MonthPanel({
    required this.year,
    required this.month,
    required this.selected,
    required this.onSelect,
    required this.onShift,
    required this.onToday,
  });

  final int year;
  final int month;
  final String selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<int> onShift;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final c = context.colors;
    final first = formatDateKey(year, month, 1);
    final offset = mondayIndex(first);
    final count = daysInMonth(year, month);
    final unpaid = <String>{};
    final paid = <String>{};
    for (final x in dueItemsForRange(state, first, lastDayOfMonth(year, month))) {
      (isPaid(state, x.kind, x.item.id, x.date) ? paid : unpaid).add(x.date);
    }
    final spent = {for (final x in state.dailySpend) x.date};
    final payday = state.cycle?.nextPayday;
    final away = selected != store.today || !store.today.startsWith(first.substring(0, 7));

    Widget arrow(IconData icon, String tooltip, int by) =>
        IconButton(tooltip: tooltip, color: c.onHero, onPressed: () => onShift(by), icon: Icon(icon));

    return TabPanel(
      title: formatMonthYear(first),
      titleActions: [
        arrow(Icons.chevron_left_rounded, 'Previous month', -1),
        arrow(Icons.chevron_right_rounded, 'Next month', 1),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              children: [
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(weekdayShort(i), style: Styles.small.copyWith(color: c.heroMuted)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.xs),
                GridView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisExtent: 48,
                  ),
                  children: [
                    for (var i = 0; i < offset; i++) const SizedBox.shrink(),
                    for (var d = 1; d <= count; d++)
                      if (formatDateKey(year, month, d) case final date)
                        _DayCell(
                          date: date,
                          selected: date == selected,
                          today: date == store.today,
                          past: date.compareTo(store.today) < 0,
                          payday: date == payday,
                          hasUnpaid: unpaid.contains(date),
                          hasPaid: paid.contains(date),
                          hasSpend: spent.contains(date),
                          onTap: onSelect,
                        ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xs),
          // Room for the Today button is kept so the page does not jump.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Wrap(
              alignment: away ? WrapAlignment.spaceBetween : WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.m,
              runSpacing: Space.s,
              children: [
                if (away) HeroPill(label: 'Today', semanticLabel: 'Go to today', onTap: onToday),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: ExcludeSemantics(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Wrap(
                            spacing: 14,
                            runSpacing: Space.xs,
                            children: [
                              _Legend(mark: _Mark(c.pop, bill: true), label: 'Bill'),
                              _Legend(mark: _Mark(c.onHero), label: 'Spent'),
                              if (payday != null)
                                _Legend(
                                  mark: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(color: c.pop, shape: BoxShape.circle),
                                  ),
                                  label: 'Payday',
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.mark, required this.label});
  final Widget mark;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      mark,
      const SizedBox(width: 6),
      Text(label, style: Styles.small.copyWith(color: context.colors.onHero)),
    ],
  );
}

/// A dash for a bill, a dot for spending.
class _Mark extends StatelessWidget {
  const _Mark(this.color, {this.bill = false});
  final Color color;
  final bool bill;

  @override
  Widget build(BuildContext context) => Container(
    width: bill ? 14 : 5,
    height: 5,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.selected,
    required this.today,
    required this.past,
    required this.payday,
    required this.hasUnpaid,
    required this.hasPaid,
    required this.hasSpend,
    required this.onTap,
  });

  final String date;
  final bool selected;
  final bool today;
  final bool past;
  final bool payday;
  final bool hasUnpaid;
  final bool hasPaid;
  final bool hasSpend;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = selected || payday;
    final fg = light ? c.heroTop : (past ? c.heroMuted : c.onHero);
    final notes = [
      if (today) 'today',
      if (payday) 'payday',
      if (hasUnpaid) 'bill due',
      if (hasPaid && !hasUnpaid) 'bills paid',
      if (hasSpend) 'spending recorded',
    ];
    return Semantics(
      button: true,
      selected: selected,
      label: '${formatLongDate(date)}${notes.isEmpty ? '' : ', ${notes.join(', ')}'}',
      excludeSemantics: true,
      onTap: () => onTap(date),
      child: InkResponse(
        onTap: () => onTap(date),
        radius: 24,
        child: Center(
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? c.onHero : (payday ? c.pop : null),
              // Today, or payday while it is the chosen day.
              border: (today && !selected) || (payday && selected)
                  ? Border.all(color: c.pop, width: 2)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${int.parse(date.substring(8))}',
                  style: Styles.bodyStrong.copyWith(
                    height: 1.2,
                    color: fg,
                    fontWeight: today ? FontWeight.w700 : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 5,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (hasUnpaid)
                        _Mark(light ? c.heroMid : c.pop, bill: true)
                      else if (hasPaid)
                        _Mark(fg.withValues(alpha: 0.5), bill: true),
                      if ((hasUnpaid || hasPaid) && hasSpend) const SizedBox(width: 3),
                      if (hasSpend) _Mark(light ? c.heroMid : c.onHero),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What is due, paid and spent on the chosen day.
class _Agenda extends StatelessWidget {
  const _Agenda({required this.date, required this.state, required this.today});
  final String date;
  final AppState state;
  final String today;

  @override
  Widget build(BuildContext context) {
    final due = [for (final x in dueItemsForDate(state, date)) x.toBill()];
    final owed = [
      for (final b in due)
        if (!isPaid(state, b.kind, b.id, b.date)) b,
    ];
    final spends = state.dailySpend.where((x) => x.date == date).toList().reversed.toList();
    final spent = 'Spent ${formatMoney(sumAmounts(spends.map((x) => x.amount)))}';
    final isPayday = state.cycle?.nextPayday == date;
    final label = formatRelativeDate(date, today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: SectionHeader(
            label == formatShortDate(date) ? formatLongDate(date) : '$label · ${formatShortDate(date)}',
            inset: true,
            trailing: owed.isNotEmpty
                ? '${formatMoney(sumAmounts(owed.map((b) => b.amount)))} due'
                : due.isNotEmpty
                ? 'Paid'
                : spends.isNotEmpty
                ? spent
                : null,
          ),
        ),
        ListGroup(
          flat: true,
          empty: spends.isEmpty
              ? Text(_quiet(context), style: Styles.body.copyWith(color: context.colors.muted))
              : null,
          children: [
            if (isPayday)
              RowTile(
                icon: Icons.payments_rounded,
                title: 'Payday',
                detail: 'Expected',
                amount: state.cycle!.expectedIncome,
              ),
            for (final b in due) _DueBill(bill: b, paid: !owed.contains(b), today: today),
          ],
        ),
        if (spends.isNotEmpty) ...[
          if (due.isNotEmpty || isPayday) ...[
            const SizedBox(height: Space.l),
            SectionHeader(
              'Spent',
              inset: true,
              trailing: formatMoney(sumAmounts(spends.map((x) => x.amount))),
            ),
          ],
          ListGroup(
            flat: true,
            children: [for (final x in spends) SpendRow(entry: x, state: state, today: today)],
          ),
        ],
        if (state.recurring.isEmpty && state.debts.isEmpty && state.oneOffs.isEmpty) ...[
          const SizedBox(height: Space.xl),
          EmptyState(
            title: 'No dated items yet',
            message: 'Add bills and repayments with a due day in Plan and they’ll appear on these dates.',
            action: OutlinedButton(onPressed: () => context.go('/plan'), child: const Text('Open Plan')),
          ),
        ],
      ],
    );
  }

  /// For a day with nothing on it.
  String _quiet(BuildContext context) {
    final payday = state.cycle?.nextPayday;
    if (date.compareTo(today) < 0) return 'Nothing recorded on this day.';
    if (date == today) return 'Nothing due or spent today.';
    if (payday != null && date.compareTo(payday) > 0) {
      return 'Nothing due. This day is after your next payday.';
    }
    return 'Nothing due. Whatever you don’t spend rolls into this day.';
  }
}

/// A bill with its own Mark paid button while it belongs to this pay cycle.
/// Others open from the row.
class _DueBill extends StatelessWidget {
  const _DueBill({required this.bill, required this.paid, required this.today});
  final Bill bill;
  final bool paid;
  final String today;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final payable = paid
        ? store.state.cycle?.payments.any((p) => p.key == bill.key) ?? false
        : store.allowanceToday.bills.any((b) => b.key == bill.key);
    void toggle() {
      HapticFeedback.lightImpact();
      paid ? store.unmarkPaid(bill) : store.markPaid(bill);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BillRow(bill: bill, today: today, paid: paid, showDate: false),
        if (payable)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.l, Space.m),
            child: Semantics(
              container: true,
              button: true,
              label: paid ? '${bill.name} is paid. Mark as not paid' : 'Mark ${bill.name} as paid',
              excludeSemantics: true,
              onTap: toggle,
              child: FilledButton.icon(
                style: paid
                    ? FilledButton.styleFrom(backgroundColor: c.surface2, foregroundColor: c.text)
                    : null,
                onPressed: toggle,
                icon: paid ? const DrawnTick() : const Icon(Icons.check_rounded, size: 20),
                label: Text(paid ? 'Paid' : 'Mark paid'),
              ),
            ),
          ),
      ],
    );
  }
}
