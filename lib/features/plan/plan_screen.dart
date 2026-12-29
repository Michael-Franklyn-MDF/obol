import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/calendar.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/motion.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../shell.dart';
import 'plan_item_sheet.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DueKind _kind = DueKind.recurring;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final cycle = state.cycle;
    final c = context.colors;
    final List<PlanItem> items = switch (_kind) {
      DueKind.recurring => state.recurring,
      DueKind.oneOff => state.oneOffs,
      DueKind.debt => state.debts,
    };
    final total = sumAmounts(items.map((x) => x.amount));
    final undated = items.where(_isUndated).length;

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: context.isWide ? AlignmentDirectional.topStart : AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.content + 80),
          child: ListView(
            padding: context.isWide
                ? const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40)
                : const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, dockClearance),
            children: _rising([
              const PageTitle(eyebrow: 'Plan', title: 'A plan for your pay'),
              const SizedBox(height: Space.xl),
              if (cycle != null)
                ObolCard(
                  soft: true,
                  onTap: () => context.push('/settings/cycle'),
                  child: Row(
                    children: [
                      const IconTile(Icons.payments_rounded),
                      const SizedBox(width: Space.m),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pay: ${formatMoney(cycle.expectedIncome)} · ${cycle.frequency.label}',
                              style: Styles.bodyStrong,
                            ),
                            Text(
                              'Next payday ${formatShortDate(cycle.nextPayday)}',
                              style: Styles.small.copyWith(color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                    ],
                  ),
                ),
              const SizedBox(height: Space.xl),
              // Desktop: a compact switch at its own width, like a Mac
              // segmented control; phones keep it full width.
              Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: context.isWide ? null : 1,
                child: SizedBox(
                  width: context.isWide ? null : double.infinity,
                  child: SegmentedButton<DueKind>(
                    showSelectedIcon: false,
                    segments: [
                      for (final k in DueKind.values)
                        ButtonSegment(
                          value: k,
                          label: Text(
                            '${_tabLabel(k)} ${_count(state, k)}',
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                          ),
                        ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() => _kind = s.first),
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              Text(
                items.isEmpty
                    ? _emptyHint(_kind)
                    : '${plural(items.length, 'item')} · ${formatMoney(total)}${_kind == DueKind.oneOff ? ' in total' : ' a month'}',
                style: Styles.small.copyWith(color: c.muted),
              ),
              if (undated > 0) ...[
                const SizedBox(height: Space.xs),
                Text(
                  '${plural(undated, 'item')} without a due ${_kind == DueKind.oneOff ? 'date' : 'day'} '
                  '${undated == 1 ? 'isn’t' : 'aren’t'} set aside or shown on the calendar.',
                  style: Styles.small.copyWith(color: c.danger),
                ),
              ],
              const SizedBox(height: Space.m),
              if (_kind == DueKind.debt && items.isNotEmpty) ...[
                _DebtFreeCard(state: state, today: store.today),
                const SizedBox(height: Space.m),
                for (final d in state.debts) ...[
                  _DebtCard(debt: d, progress: debtProgress(state, d, store.today), today: store.today),
                  const SizedBox(height: Space.s + 2),
                ],
              ] else if (items.isNotEmpty)
                ListGroup(
                  children: [
                    for (final item in items)
                      RowTile(
                        icon: iconForName(item.name),
                        title: item.name.isEmpty ? 'Unnamed' : item.name,
                        detail: _detail(item),
                        amount: item.amount,
                        onTap: () => showPlanItemSheet(context, kind: _kind, item: item),
                      ),
                  ],
                ),
              const SizedBox(height: Space.l),
              OutlinedButton.icon(
                onPressed: () => showPlanItemSheet(context, kind: _kind),
                icon: const Icon(Icons.add_rounded),
                label: Text('Add ${kindNoun(_kind)}'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Sections with the spacers between them, rising in pairs.
List<Widget> _rising(List<Widget> children) => [
  for (final (i, child) in children.indexed) Rise(i ~/ 2, child: child),
];

String _tabLabel(DueKind k) => switch (k) {
  DueKind.recurring => 'Recurring',
  DueKind.oneOff => 'One-off',
  DueKind.debt => 'Debts',
};

int _count(AppState s, DueKind k) => switch (k) {
  DueKind.recurring => s.recurring.length,
  DueKind.oneOff => s.oneOffs.length,
  DueKind.debt => s.debts.length,
};

String _emptyHint(DueKind k) => switch (k) {
  DueKind.recurring => 'Bills that repeat every month, like rent, internet or school fees.',
  DueKind.oneOff => 'Costs that happen once, like a car service or a wedding contribution.',
  DueKind.debt => 'Monthly repayments for loans, credit cards or SACCO advances.',
};

bool _isUndated(PlanItem item) => switch (item) {
  RecurringExpense(:final dayOfMonth) || Debt(:final dayOfMonth) => dayOfMonth == null,
  OneOffCost(:final date) => date == null,
};

String _detail(PlanItem item) {
  final parts = <String>[
    switch (item) {
      RecurringExpense(:final dayOfMonth) => dayOfMonth == null ? 'Add a due day' : describeDay(dayOfMonth),
      Debt(:final dayOfMonth, :final endDate) => [
        dayOfMonth == null ? 'Add a due day' : describeDay(dayOfMonth),
        if (endDate != null) 'until ${formatShortDate(endDate)}',
      ].join(' '),
      OneOffCost(:final date) => date == null ? 'Add a due date' : formatLongDate(date),
    },
    if (item.note.isNotEmpty) item.note,
  ];
  return parts.join(' · ');
}

/// When the debts with an end date will all be paid off, the next one to
/// go and, for debts with a starting balance, how much is paid off. Amounts
/// left come from the monthly repayment and the payments left.
class _DebtFreeCard extends StatelessWidget {
  const _DebtFreeCard({required this.state, required this.today});
  final AppState state;
  final String today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final debts = state.debts;
    final left = {for (final d in debts) d: paymentsLeft(d, today)};
    final dated = [
      for (final MapEntry(key: d, value: n) in left.entries)
        if (n != null) (debt: d, payments: n, last: lastPaymentDate(d)!),
    ];
    final open = dated.where((x) => x.payments > 0).toList()..sort((a, b) => a.last.compareTo(b.last));
    final allDated = dated.length == debts.length;
    final remaining = sumAmounts([for (final x in open) x.debt.amount * x.payments]);
    final tracked = [for (final d in debts) ?debtProgress(state, d, today)];
    final start = sumAmounts([for (final p in tracked) p.start]);
    final paid = sumAmounts([for (final p in tracked) p.paid]);
    final share = start > 0 ? (paid / start).clamp(0.0, 1.0) : 0.0;

    final String label;
    final String headline;
    if (open.isEmpty && allDated) {
      label = 'Debt-free';
      headline = 'All cleared';
    } else if (allDated) {
      label = 'Debt-free by';
      headline = formatMonthYear(open.last.last);
    } else {
      label = 'Debt-free date';
      headline = 'Not set yet';
    }

    return Semantics(
      container: true,
      child: HeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HeroLabel(label),
            const SizedBox(height: Space.s),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(headline, style: lora(40, letterSpacing: -1).copyWith(color: c.onHero)),
            ),
            const SizedBox(height: Space.xs),
            Text(
              [
                if (open.isNotEmpty)
                  'About ${formatMoney(remaining)} left on ${plural(open.length, 'debt')}'
                      '${allDated ? '' : ' with an end date'}.',
                if (!allDated) 'Add an end date to each debt to see when you’ll be debt-free.',
              ].join(' '),
              style: Styles.small.copyWith(color: c.heroMuted),
            ),
            if (tracked.isNotEmpty) ...[
              const SizedBox(height: Space.l),
              ProgressBar(value: share, semanticLabel: 'Paid off', color: c.pop, track: c.heroTrack),
              const SizedBox(height: Space.s),
              Text(
                '${(share * 100).floor()}% paid off · ${formatMoney(paid)} of ${formatMoney(start)}'
                '${tracked.length < debts.length ? ' on ${tracked.length} of ${debts.length} debts' : ''}',
                style: Styles.small.copyWith(color: c.onHero, fontWeight: FontWeight.w600),
              ),
            ],
            if (open.isNotEmpty) ...[
              const SizedBox(height: Space.l),
              HeroTile(
                label: 'Next win',
                value:
                    '${open.first.debt.name.isEmpty ? 'A debt' : open.first.debt.name} cleared in '
                    '${_shortMonth(open.first.last)}',
                valueColor: c.pop,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One debt as its own card: what is left, how much is paid off and when
/// it clears.
class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.debt, required this.progress, required this.today});
  final Debt debt;
  final DebtProgress? progress;
  final String today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final payments = paymentsLeft(debt, today);
    final day = debt.dayOfMonth;
    final progress = this.progress;
    final schedule =
        '${formatMoney(debt.amount)} a month'
        '${day == null ? ' · no due day yet' : (day.isLast ? ' on the last day' : ' on the ${ordinal(day.day!)}')}';
    final finish = switch (payments) {
      0 => 'Paid off',
      final int n => 'Clears ${_shortMonth(lastPaymentDate(debt)!)} · ${plural(n, 'payment')} left',
      null when debt.endDate != null => null,
      null when progress != null => 'No end date · counts repayments you mark paid',
      null => 'No end date',
    };
    final double? leftAmount = switch ((progress, payments)) {
      (final p?, _) when p.left > 0 => p.left,
      (null, final int n) when n > 0 => debt.amount * n,
      _ => null,
    };
    return TapSource(
      color: c.surface,
      radius: context.isWide ? Radii.desktopCard : 18,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.isWide ? Radii.desktopCard : 18),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showPlanItemSheet(context, kind: DueKind.debt, item: debt),
          child: Padding(
            padding: const EdgeInsets.all(Space.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(debt.name.isEmpty ? 'Unnamed' : debt.name, style: Styles.bodyStrong),
                    ),
                    if (leftAmount != null) ...[
                      const SizedBox(width: Space.m),
                      Text('${formatMoney(leftAmount)} left', style: lora(18).copyWith(color: c.text)),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(schedule, style: Styles.small.copyWith(color: c.muted)),
                if (finish != null) Text(finish, style: Styles.small.copyWith(color: c.muted)),
                const SizedBox(height: Space.m),
                if (progress != null) ...[
                  ProgressBar(
                    value: progress.fraction,
                    semanticLabel: '${debt.name.isEmpty ? 'Debt' : debt.name} paid off',
                    color: c.pop,
                    track: c.heroTrack,
                    height: 8,
                  ),
                  const SizedBox(height: Space.s),
                  Text(
                    '${(progress.fraction * 100).floor()}% paid off · '
                    '${formatMoney(progress.paid)} of ${formatMoney(progress.start)}',
                    style: Styles.small.copyWith(color: c.text, fontWeight: FontWeight.w600),
                  ),
                ] else
                  Text(
                    'Add a starting balance to see your progress',
                    style: Styles.small.copyWith(color: c.accent, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `Feb 2027`
String _shortMonth(String date) {
  final full = formatMonthYear(date);
  return '${full.substring(0, 3)}${full.substring(full.indexOf(' '))}';
}
