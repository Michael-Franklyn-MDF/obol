import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../../domain/headlines.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import 'charts.dart';
import 'page_parts.dart';

/// How each pay cycle ended, as bars and as a table.
class CyclesPage extends StatefulWidget {
  const CyclesPage({super.key, required this.state, required this.today});
  final AppState state;
  final String today;

  /// Cycles shown at first: a year of monthly pay.
  static const latest = 12;

  @override
  State<CyclesPage> createState() => _CyclesPageState();
}

class _CyclesPageState extends State<CyclesPage> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = cycleRows(widget.state, widget.today);
    final hidden = math.max(0, rows.length - CyclesPage.latest);
    final shown = _all ? rows : rows.sublist(hidden);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(cyclesHeadline(widget.state, widget.today)),
        HeroPanel(
          glow: false,
          radius: 36,
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: CycleBars(rows: rows, count: CyclesPage.latest, roomy: rows.length <= 7),
        ),
        const SizedBox(height: Space.m),
        PageCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CardTitle('The numbers behind it', note: 'KSh'),
              const SizedBox(height: Space.s),
              CycleTable(rows: shown),
              if (shown.any((r) => !r.billsKnown))
                Padding(
                  padding: const EdgeInsets.only(top: Space.m),
                  child: Text(
                    'A dash means bills were kept out of your balance in that cycle.',
                    style: Styles.small.copyWith(color: c.muted),
                  ),
                ),
              if (hidden > 0)
                Padding(
                  padding: const EdgeInsets.only(top: Space.l),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton(
                      onPressed: () => setState(() => _all = !_all),
                      child: Text(
                        _all ? 'Show the latest ${CyclesPage.latest}' : 'Show all ${rows.length} cycles',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One line per cycle, oldest first like the bars.
class CycleTable extends StatelessWidget {
  const CycleTable({super.key, required this.rows});
  final List<CycleRow> rows;

  static const _columns = ['Money in', 'Bills', 'Spending', 'Left over'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final large = context.isLargeText;
    final year = rows.last.end.substring(0, 4);
    final line = BoxDecoration(
      border: Border(top: BorderSide(color: c.separator)),
    );

    Widget cells(Widget first, List<Widget> rest) => Row(
      children: [
        Expanded(flex: 3, child: first),
        for (final cell in rest)
          Expanded(
            flex: 2,
            child: Align(alignment: AlignmentDirectional.centerEnd, child: cell),
          ),
      ],
    );

    Widget row(CycleRow r) {
      final weight = r.isForecast ? FontWeight.w600 : FontWeight.w400;
      final ended = r.end.startsWith(year) ? '' : ' ${r.end.substring(0, 4)}';
      final name = r.isForecast
          ? 'This cycle, forecast'
          : '${formatDayMonth(r.start)} to ${formatDayMonth(r.end)}$ended';
      String whole(double x) => formatMoney(jsRound(x), symbol: false);
      final amounts = [whole(r.moneyIn), r.billsKnown ? whole(r.bills) : '–', whole(r.spent), whole(r.left)];
      final title = Text(name, style: Styles.body.copyWith(fontSize: 14, fontWeight: weight));
      Text amount(int i) => Text(
        amounts[i],
        style: money(
          14,
          weight: weight,
          letterSpacing: 0,
        ).copyWith(color: i == 3 && r.left < 0 ? c.danger : null),
      );
      return Semantics(
        container: true,
        label: spoken(
          '$name: money in ${amounts[0]}, '
          'bills ${r.billsKnown ? amounts[1] : 'not included'}, spending ${amounts[2]}, '
          '${r.left < 0 ? 'short by ${whole(-r.left)}' : 'left over ${amounts[3]}'}',
        ),
        child: ExcludeSemantics(
          child: Container(
            decoration: line,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: large
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      for (final (i, column) in _columns.indexed)
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: Space.m,
                          children: [
                            Text(column, style: Styles.small.copyWith(color: c.muted)),
                            amount(i),
                          ],
                        ),
                    ],
                  )
                : cells(title, [for (var i = 0; i < 4; i++) amount(i)]),
          ),
        ),
      );
    }

    final heading = Styles.small.copyWith(color: c.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!large)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: cells(Text('Cycle', style: heading), [
                for (final x in _columns) Text(x, style: heading),
              ]),
            ),
          ),
        for (final r in rows) row(r),
      ],
    );
  }
}
