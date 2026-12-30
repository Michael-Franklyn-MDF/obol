import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/motion.dart';
import '../../ui/splash_scope.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../../ui/widgets/obol_mark.dart';
import '../../ui/widgets/tick_arc.dart';
import '../bills/bill_sheet.dart';
import '../shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final a = store.allowanceToday;
    final name = store.state.cycle?.name ?? '';
    final greeting = name.isEmpty ? 'Hello' : 'Hello, $name';
    final wide = context.isWide;

    final panel = Rise(
      wide ? 1 : 0,
      splashTarget: true,
      child: SplashTarget(
        child: HeroPanel(
          padding: EdgeInsets.all(wide ? Space.xl : Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide) _PanelHeader(greeting: greeting, date: formatLongDate(store.today)),
              if (a.expired) const _Payday() else _Allowance(a: a, cycle: store.state.cycle!),
            ],
          ),
        ),
      ),
    );
    final leftover = a.expired ? Rise(2, child: _LeftoverCard(a: a)) : null;
    final todayList = Rise(
      wide ? 5 : 3,
      child: _Today(state: store.state, today: store.today, spent: a.spentToday),
    );
    final upcoming = Rise(
      4,
      child: _ComingUp(a: a, today: store.today),
    );

    return SafeArea(
      bottom: false,
      child: wide
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Rise(
                        0,
                        child: PageTitle(eyebrow: formatLongDate(store.today), title: greeting),
                      ),
                      const SizedBox(height: Space.xxl),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                panel,
                                if (leftover != null) ...[const SizedBox(height: Space.l), leftover],
                                const SizedBox(height: Space.xxl),
                                upcoming,
                              ],
                            ),
                          ),
                          const SizedBox(width: 40),
                          Expanded(child: todayList),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Space.content),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, dockClearance),
                  children: [
                    panel,
                    if (leftover != null) ...[const SizedBox(height: Space.l), leftover],
                    const SizedBox(height: Space.xl),
                    todayList,
                    const SizedBox(height: Space.xl),
                    upcoming,
                  ],
                ),
              ),
            ),
    );
  }
}

/// The mark, greeting and Settings at the top of the panel on phones.
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.greeting, required this.date});
  final String greeting;
  final String date;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        ObolMark(size: 38, coin: c.onHero, slice: c.pop),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(greeting, style: Styles.headline.copyWith(color: c.onHero)),
              ),
              Text(date, style: Styles.small.copyWith(color: c.heroMuted)),
            ],
          ),
        ),
        const SizedBox(width: Space.s),
        HeroIconButton(
          icon: Icons.settings_outlined,
          tooltip: 'Settings',
          onPressed: () => context.push('/settings'),
        ),
      ],
    );
  }
}

class _Payday extends StatelessWidget {
  const _Payday();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.s, context.isWide ? 0 : Space.xl, Space.s, Space.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('It’s payday', style: Styles.title.copyWith(color: c.onHero)),
          const SizedBox(height: Space.s),
          Text(
            'Confirm what you were paid to start your next cycle. Until then, these numbers are from the cycle that just ended.',
            style: Styles.body.copyWith(color: c.heroMuted),
          ),
          const SizedBox(height: Space.xl),
          PopButton(onPressed: () => context.push('/payday'), child: const Text('Start next cycle')),
        ],
      ),
    );
  }
}

/// On payday, before the next cycle starts: what is left, without a daily
/// figure (it would be the whole balance as one day's allowance).
class _LeftoverCard extends StatelessWidget {
  const _LeftoverCard({required this.a});
  final Allowance a;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ObolCard(
      soft: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Left from this cycle', style: Styles.label),
          const SizedBox(height: Space.s),
          MoneyText(a.balance, style: Styles.displaySmall, color: a.balance < 0 ? c.danger : c.text),
          if (a.bills.isNotEmpty)
            Text(
              '${plural(a.bills.length, 'unpaid bill')} (${formatMoney(a.reserved)}) will carry over.',
              style: Styles.small.copyWith(color: c.muted),
            ),
        ],
      ),
    );
  }
}

/// Today's amount in its gauge, the everyday actions, and what is free and
/// set aside until payday.
class _Allowance extends StatelessWidget {
  const _Allowance({required this.a, required this.cycle});
  final Allowance a;
  final PayCycle cycle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final over = a.safe < 0;
    final message = !over
        ? null
        : a.free < 0
        ? 'Your bills are more than the money you have until payday. Review your plan or balance.'
        : 'Tomorrow’s amount will adjust.';
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final short = MediaQuery.sizeOf(context).height < 700;

    final number = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          over ? 'Over today’s amount' : 'Safe to spend today',
          textAlign: TextAlign.center,
          style: Styles.small.copyWith(fontSize: 14, color: c.heroMuted),
        ),
        // A very long amount shrinks by itself, not the words with it.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: large ? double.infinity : (short ? 160 : 200)),
          child: CountingMoney(
            a.safe,
            absolute: true,
            symbol: false,
            alignment: Alignment.center,
            style: short ? money(58) : Styles.hero,
            color: over ? c.heroDanger : c.onHero,
          ),
        ),
        if (a.daily > 0)
          Text(
            '${over ? 'past' : 'of'} ${formatMoney(a.daily)}',
            textAlign: TextAlign.center,
            style: Styles.body.copyWith(color: c.heroMuted),
          ),
      ],
    );
    final share = a.daily > 0 ? a.safe / a.daily : 0.0;

    final gauge = Semantics(
      container: true,
      button: true,
      label:
          'Safe to spend today, ${formatMoney(a.safe)}, of ${formatMoney(a.daily)} for today. '
          'Spent ${formatMoney(a.spentToday)} today. Payday ${formatShortDate(cycle.nextPayday)}, '
          '${plural(a.days, 'day')} away. ${message ?? ''} Show how it works.',
      excludeSemantics: true,
      onTap: () => showBreakdownSheet(context),
      child: InkWell(
        key: const ValueKey('safe-to-spend'),
        borderRadius: BorderRadius.circular(Radii.card),
        onTap: () => showBreakdownSheet(context),
        // The ring needs room that very large text does not leave.
        child: large
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    number,
                    const SizedBox(height: Space.m),
                    ProgressBar(value: share, color: c.onHero, track: c.heroTrack),
                  ],
                ),
              )
            : SizedBox(
                height: short ? 196 : 240,
                child: TickArc(value: share, child: number),
              ),
      ),
    );

    final tiles = [
      HeroTile(
        label: 'Free until ${formatDayMonth(cycle.nextPayday)}',
        amount: a.free,
        color: a.free < 0 ? c.heroDanger : null,
        note: a.days == 1 ? 'Payday tomorrow' : '${plural(a.days, 'day')} to payday',
        onTap: () => showBreakdownSheet(context),
      ),
      HeroTile(
        label: cycle.reserveBills ? 'Set aside for bills' : 'Bills before payday',
        amount: cycle.reserveBills ? a.reserved : a.bills.fold<double>(0, (sum, b) => sum + b.amount),
        note: a.bills.isEmpty ? 'Nothing due' : plural(a.bills.length, 'bill'),
        onTap: () => context.go('/calendar'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.m),
        gauge,
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: ExcludeSemantics(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: Styles.small.copyWith(color: c.heroDanger, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        const SizedBox(height: Space.m),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            // The desktop toolbar carries this one.
            if (!context.isWide)
              HeroPill(
                icon: Icons.south_west_rounded,
                label: 'Income',
                semanticLabel: 'Record income',
                onTap: () => context.push('/entry?kind=income'),
              ),
            HeroPill(
              icon: Icons.info_outline_rounded,
              label: 'Breakdown',
              onTap: () => showBreakdownSheet(context),
            ),
          ],
        ),
        const SizedBox(height: Space.l),
        if (large) ...[
          tiles[0],
          const SizedBox(height: Space.s),
          tiles[1],
        ] else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[0]),
                const SizedBox(width: Space.s),
                Expanded(child: tiles[1]),
              ],
            ),
          ),
      ],
    );
  }
}

class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.a, required this.today});
  final Allowance a;
  final String today;

  @override
  Widget build(BuildContext context) {
    final shown = a.bills.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          inset: true,
          'Coming up',
          trailing: a.bills.isEmpty
              ? 'Nothing due before payday'
              : '${formatMoney(a.reserved)} ${a.reserved > 0 ? 'set aside' : 'due'}',
        ),
        ListGroup(
          flat: true,
          empty: Text(
            'No bills before payday. Add rent, loans and other commitments in Plan so they’re set aside first.',
            style: Styles.body.copyWith(color: context.colors.muted),
          ),
          children: [for (final b in shown) BillRow(bill: b, today: today, dateBadge: true)],
        ),
        if (a.bills.length > shown.length)
          _More(
            child: TextButton(
              onPressed: () => context.go('/calendar'),
              child: Text('See all ${a.bills.length} in Calendar'),
            ),
          ),
      ],
    );
  }
}

/// A link under a flat list, its text in line with the rows.
class _More extends StatelessWidget {
  const _More({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: Space.xs),
    child: Align(alignment: AlignmentDirectional.centerStart, child: child),
  );
}

class _Today extends StatelessWidget {
  const _Today({required this.state, required this.today, required this.spent});
  final AppState state;
  final String today;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final entries = state.dailySpend.where((x) => x.date == today).toList().reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Spent today', inset: true, trailing: formatMoney(spent)),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            child: Text(
              'Nothing yet. Add purchases as you go and your amount stays right.',
              style: Styles.body.copyWith(color: context.colors.muted),
            ),
          )
        else
          ListGroup(
            flat: true,
            children: [for (final x in entries) SpendRow(entry: x, state: state, today: today)],
          ),
        _More(
          child: TextButton(onPressed: () => context.go('/activity'), child: const Text('View all activity')),
        ),
      ],
    );
  }
}

class SpendRow extends StatelessWidget {
  const SpendRow({
    super.key,
    required this.entry,
    required this.state,
    required this.today,
    this.showDate = false,
  });
  final DailySpend entry;
  final AppState state;
  final String today;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final category = state.categoryFor(entry.category);
    return RowTile(
      icon: iconForCategory(category),
      title: entry.note.isNotEmpty ? entry.note : category.name,
      detail: [if (showDate) formatRelativeDate(entry.date, today), category.name].join(' · '),
      amount: entry.amount,
      onTap: () => context.push('/entry?id=${Uri.encodeQueryComponent(entry.id)}'),
    );
  }
}

/// How "safe to spend today" is worked out.
Future<void> showBreakdownSheet(BuildContext context) => showObolSheet<void>(
  context,
  title: 'How today’s amount is worked out',
  eyebrow: 'Your allowance',
  builder: (sheetContext) {
    final store = sheetContext.store;
    final a = store.allowanceToday;
    final cycle = store.state.cycle!;
    final c = sheetContext.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueLine('Money until payday', a.balance),
        ValueLine(cycle.reserveBills ? '− Bills set aside' : '− Bills (already excluded)', a.reserved),
        Divider(color: c.separator),
        ValueLine('= Free until payday', a.free, strong: true),
        ValueLine('÷ ${plural(a.days, 'day')} to ${formatShortDate(cycle.nextPayday)}', a.daily),
        ValueLine('− Spent today', a.spentToday),
        Divider(color: c.separator),
        ValueLine('= Safe to spend today', a.safe, strong: true, color: a.safe < 0 ? c.danger : null),
        const SizedBox(height: Space.l),
        Text(
          'This is a pay-cycle balance, not your bank balance. Each morning the daily amount is worked out again '
          'from what’s left, so money you don’t spend rolls into the days ahead.',
          style: Styles.small.copyWith(color: c.muted),
        ),
        const SizedBox(height: Space.xl),
        OutlinedButton(
          onPressed: () {
            Navigator.pop(sheetContext);
            context.push('/settings/cycle');
          },
          child: const Text('Edit payday or balance'),
        ),
      ],
    );
  },
);
