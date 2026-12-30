import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/money.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';

/// Payday: confirm the income received and start the next cycle.
class PaydayScreen extends StatefulWidget {
  const PaydayScreen({super.key});

  @override
  State<PaydayScreen> createState() => _PaydayScreenState();
}

class _PaydayScreenState extends State<PaydayScreen> {
  late final _received = TextEditingController(
    text: formatNumber(context.storeRead.state.cycle?.expectedIncome ?? 0).replaceAll(',', ''),
  );
  String? _error;

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = parseMoney(_received.text);
    if (amount == null || amount < 0) {
      setState(() => _error = 'Enter the income you actually received (0 is fine).');
      return;
    }
    final store = context.storeRead;
    try {
      final before = store.startNextCycle(amount);
      final messenger = ScaffoldMessenger.of(context);
      context.go('/home');
      messenger.showSnackBar(
        SnackBar(
          content: Text('New cycle started · ${formatMoney(store.allowanceToday.safe)} safe today'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'Undo', onPressed: () => store.restore(before)),
        ),
      );
    } on CycleException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final cycle = store.state.cycle!;
    final a = store.allowanceToday;
    final c = context.colors;
    final received = parseMoney(_received.text) ?? 0;
    var next = nextPayday(cycle.nextPayday, cycle.frequency);
    while (next.compareTo(store.today) <= 0) {
      next = nextPayday(next, cycle.frequency);
    }
    final early = !a.expired;

    final money = roundMoney(a.balance + received);
    return PageFrame(
      eyebrow: 'New pay cycle',
      title: early ? 'Start your next cycle early?' : 'It’s payday',
      intro: early
          ? 'Payday is set for ${formatLongDate(cycle.nextPayday)}. Start now if you were paid early.'
          : null,
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Money until ${formatShortDate(next)}',
                    style: Styles.small.copyWith(fontSize: 14, color: c.heroMuted),
                  ),
                  const SizedBox(height: Space.xs),
                  MoneyText(
                    money,
                    style: Styles.display,
                    color: money < 0 ? c.heroDanger : c.onHero,
                    symbolColor: c.heroMuted,
                  ),
                  if (a.bills.isNotEmpty)
                    Text(
                      '${plural(a.bills.length, 'unpaid bill')} (${formatMoney(a.bills.fold(0.0, (n, b) => n + b.amount))}) '
                      'will carry over.',
                      style: Styles.small.copyWith(color: c.heroMuted),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          HeroTiles(
            children: [
              HeroTile(
                label: 'Left from this cycle',
                amount: a.balance,
                color: a.balance < 0 ? c.heroDanger : null,
              ),
              HeroTile(label: 'Income received', amount: received),
            ],
          ),
        ],
      ),
      actions: [
        FilledButton(onPressed: _confirm, child: const Text('Start next cycle')),
        TextButton(onPressed: () => context.pop(), child: const Text('Not yet')),
      ],
      children: [
        MoneyField(
          label: 'Income you received',
          controller: _received,
          autofocus: true,
          errorText: _error,
          helper: 'Your usual pay is ${formatMoney(cycle.expectedIncome)}. Enter what actually arrived.',
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: Space.l),
        Note(
          'Next payday: ${formatLongDate(next)} (${cycle.frequency.label.toLowerCase()}). '
          'You can change it afterwards in Settings → Pay cycle.',
        ),
      ],
    );
  }
}
