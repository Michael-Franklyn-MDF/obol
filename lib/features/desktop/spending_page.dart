import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../../domain/headlines.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../ui/theme/tokens.dart';
import 'charts.dart';
import 'page_parts.dart';

/// Where the money went. Picking a category narrows the headline and the
/// expenses to it.
class SpendingPage extends StatefulWidget {
  const SpendingPage({super.key, required this.state, required this.today});
  final AppState state;
  final String today;

  @override
  State<SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends State<SpendingPage> {
  Id? _picked;

  @override
  void didUpdateWidget(SpendingPage old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state || old.today != widget.today) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totals = categoryTotals(widget.state, widget.today);
    final picked = totals.where((t) => t.category.id == _picked).firstOrNull?.category;
    final items = biggestExpenses(widget.state, widget.today, category: picked?.id);

    final categories = PageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle('By category', note: totals.length > 1 ? 'Pick one to look closer' : null),
          const SizedBox(height: Space.l),
          CategoryBars(
            totals: totals,
            count: totals.length,
            picked: picked?.id,
            onPick: totals.length < 2 ? null : (id) => setState(() => _picked = id == _picked ? null : id),
          ),
        ],
      ),
    );
    final expenses = PageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            picked == null ? 'Biggest expenses' : 'Biggest in ${picked.name}',
            note: 'KSh, this cycle',
          ),
          const SizedBox(height: Space.m),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.m),
              child: Text('Nothing here in this cycle.', style: Styles.body.copyWith(color: c.muted)),
            ),
          for (final x in items) _Expense(item: x, category: widget.state.categoryFor(x.category).name),
          if (picked != null) ...[
            const SizedBox(height: Space.m),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: () => setState(() => _picked = null),
                child: const Text('Show every category'),
              ),
            ),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(spendingHeadline(widget.state, widget.today, category: picked?.id), live: true),
        CardPair(categories, expenses, flex: (7, 5)),
      ],
    );
  }
}

class _Expense extends StatelessWidget {
  const _Expense({required this.item, required this.category});
  final DailySpend item;
  final String category;

  @override
  Widget build(BuildContext context) {
    final date = formatDayMonth(item.date);
    final note = item.note.trim();
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          spacing: Space.m,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.isEmpty ? category : note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.body.copyWith(fontSize: 14, height: 1.3, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    note.isEmpty ? date : '$category · $date',
                    style: Styles.small.copyWith(height: 1.3, color: context.colors.muted),
                  ),
                ],
              ),
            ),
            Text(formatMoney(roundMoney(item.amount), symbol: false), style: money(14, letterSpacing: 0)),
          ],
        ),
      ),
    );
  }
}
