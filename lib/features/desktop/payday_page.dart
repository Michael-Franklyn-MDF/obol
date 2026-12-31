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

/// The way to payday, with changes to try out. They last as long as the page
/// is open and are never saved.
class PaydayPage extends StatefulWidget {
  const PaydayPage({super.key, required this.state, required this.today});
  final AppState state;
  final String today;

  @override
  State<PaydayPage> createState() => _PaydayPageState();
}

class _PaydayPageState extends State<PaydayPage> {
  WhatIf _what = const WhatIf();

  @override
  void didUpdateWidget(PaydayPage old) {
    super.didUpdateWidget(old);
    // Another backup has other bills and another pace.
    if (old.state != widget.state || old.today != widget.today) _what = const WhatIf();
  }

  @override
  Widget build(BuildContext context) {
    final plain = forecast(widget.state, widget.today)!;
    final changed = !_what.isEmpty;
    final tried = changed ? forecast(widget.state, widget.today, what: _what)! : plain;
    // Leaves the chart and the sliders in view together on a laptop.
    final height = (MediaQuery.sizeOf(context).height - 400).clamp(250.0, 420.0);

    final chart = _ChartPanel(plain: plain, tried: changed ? tried : null, height: height);
    final controls = plain.ahead.isEmpty
        ? null
        : _WhatIfCard(
            plain: plain,
            tried: tried,
            what: _what,
            onChanged: (what) => setState(() => _what = what),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(paydayHeadline(widget.state, widget.today, what: changed ? _what : null), live: true),
        LayoutBuilder(
          builder: (context, box) {
            if (controls == null) return chart;
            if (box.maxWidth < 860 || context.isLargeText) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.m,
                children: [chart, controls],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.m,
              children: [
                Expanded(flex: 7, child: chart),
                Expanded(flex: 4, child: controls),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ChartPanel extends StatelessWidget {
  const _ChartPanel({required this.plain, required this.tried, required this.height});
  final Forecast plain;
  final Forecast? tried;
  final double height;

  @override
  Widget build(BuildContext context) => HeroPanel(
    glow: false,
    radius: 36,
    padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BalanceChart(
          forecast: tried ?? plain,
          before: tried == null ? null : plain,
          height: height,
          onHero: true,
        ),
        const SizedBox(height: Space.l),
        ExcludeSemantics(
          child: Wrap(
            spacing: 18,
            runSpacing: Space.xs,
            children: [
              for (final text in [
                'Solid: what happened',
                if (plain.ahead.isNotEmpty) 'Dashed: what should happen',
                if (tried != null) 'Thin: before your what if',
              ])
                Text(text, style: Styles.small.copyWith(color: context.colors.heroMuted)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The end of a slider: a round number with room above [value].
double sliderMax(double value) {
  final size = math.pow(10, (math.log(math.max(100, value)) / math.ln10).floor()).toDouble();
  return [1, 2, 2.5, 5, 10].map((m) => m * size).firstWhere((m) => m >= value, orElse: () => 10 * size);
}

class _WhatIfCard extends StatefulWidget {
  const _WhatIfCard({required this.plain, required this.tried, required this.what, required this.onChanged});
  final Forecast plain;
  final Forecast tried;
  final WhatIf what;
  final ValueChanged<WhatIf> onChanged;

  @override
  State<_WhatIfCard> createState() => _WhatIfCardState();
}

class _WhatIfCardState extends State<_WhatIfCard> {
  /// The bill whose amount the slider changes; the biggest until one is picked.
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final what = widget.what, plain = widget.plain;
    final bills = [for (final d in plain.ahead) ...d.bills];
    final biggest = bills.isEmpty ? null : bills.reduce((a, b) => b.amount > a.amount ? b : a);
    final picked = bills.where((b) => b.key == _picked).firstOrNull ?? biggest;
    // Room for every day before payday; on the last one there is none to spend on.
    final daysLeft = plain.ahead.length - 1;
    final affordable = widget.tried.affordable;

    return PageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.m,
            children: [
              Semantics(header: true, child: Text('What if…', style: Styles.headline)),
              Text('Nothing here changes your real plan', style: Styles.small.copyWith(color: c.muted)),
            ],
          ),
          const SizedBox(height: Space.l),
          if (daysLeft > 0)
            _Slider(
              label: 'You spend a day',
              value: what.perDay ?? plain.pace,
              max: sliderMax(math.max(1000, math.max(plain.pace * 2, (plain.affordable ?? 0) * 1.2))),
              onChanged: (v) => widget.onChanged(what.copyWith(perDay: () => v == plain.pace ? null : v)),
            ),
          _Slider(
            label: 'You buy something for',
            value: what.purchase,
            max: sliderMax(math.max(5000, plain.past.last.balance / 4)),
            onChanged: (v) => widget.onChanged(what.copyWith(purchase: v)),
          ),
          if (picked != null) ...[
            _Slider(
              label: '${_name(picked)} becomes',
              value: what.billAmounts[picked.key] ?? picked.amount,
              max: sliderMax(picked.amount * 1.3),
              onChanged: what.without.contains(picked.key)
                  ? null
                  : (v) => widget.onChanged(
                      what.copyWith(
                        billAmounts: {
                          for (final e in what.billAmounts.entries)
                            if (e.key != picked.key) e.key: e.value,
                          if (v != picked.amount) picked.key: v,
                        },
                      ),
                    ),
            ),
            Divider(height: Space.xl, color: c.separator),
            Text(
              bills.length == 1 ? 'Bill to come' : 'Bills to come. Pick one to change its amount.',
              style: Styles.small.copyWith(color: c.muted),
            ),
            const SizedBox(height: Space.xs),
            for (final b in bills)
              _BillRow(
                name: _name(b),
                amount: what.billAmounts[b.key] ?? b.amount,
                date: b.date,
                picked: bills.length > 1 && b.key == picked.key,
                included: !what.without.contains(b.key),
                onPick: bills.length == 1 ? null : () => setState(() => _picked = b.key),
                onIncluded: (on) => widget.onChanged(
                  what.copyWith(without: on ? what.without.difference({b.key}) : {...what.without, b.key}),
                ),
              ),
          ],
          if (daysLeft > 0) ...[
            const SizedBox(height: Space.m),
            Text.rich(
              affordable == null || affordable <= 0
                  ? const TextSpan(
                      text:
                          'With everything else as it is here, there is nothing left for everyday spending.',
                    )
                  : TextSpan(
                      children: [
                        const TextSpan(text: 'With everything else as it is here, you can spend up to '),
                        TextSpan(
                          text: keepTogether(formatMoney(affordable)),
                          style: Styles.bodyStrong.copyWith(fontSize: 14, color: c.text),
                        ),
                        const TextSpan(text: ' a day and still reach payday.'),
                      ],
                    ),
              style: Styles.body.copyWith(fontSize: 14, color: c.muted),
            ),
          ],
          const SizedBox(height: Space.m),
          Align(
            alignment: AlignmentDirectional.centerStart,
            // Always there, so the card keeps its height.
            child: OutlinedButton(
              onPressed: what.isEmpty ? null : () => widget.onChanged(const WhatIf()),
              child: const Text('Reset'),
            ),
          ),
        ],
      ),
    );
  }

  static String _name(Bill b) => b.name.isEmpty ? 'Unnamed' : b.name;
}

class _Slider extends StatelessWidget {
  const _Slider({required this.label, required this.value, required this.max, required this.onChanged});
  final String label;
  final double value;
  final double max;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String money(double v) => formatMoney(roundMoney(v));
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: Space.s,
            children: [
              Expanded(child: Text(label, style: Styles.body.copyWith(fontSize: 14))),
              // The slider says the amount.
              ExcludeSemantics(
                child: Text(
                  keepTogether(money(value)),
                  style: Styles.bodyStrong.copyWith(
                    fontSize: 14,
                    color: onChanged == null ? c.muted : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 6,
              activeTrackColor: c.chart,
              inactiveTrackColor: c.surface2,
              disabledActiveTrackColor: c.chartPast,
              disabledInactiveTrackColor: c.surface2,
              thumbColor: c.chart,
              disabledThumbColor: c.chartPast,
              overlayColor: c.chart.withValues(alpha: 0.16),
              trackShape: const RoundedRectSliderTrackShape(),
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 9,
                elevation: 0,
                pressedElevation: 0,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
              padding: const EdgeInsets.symmetric(horizontal: 9),
            ),
            child: SizedBox(
              height: 44,
              child: Slider(
                value: value.clamp(0, max),
                max: max,
                divisions: 100,
                // Says the amount itself, not the nearest step to it.
                semanticFormatterCallback: (v) => money((v - value).abs() <= max / 200 ? value : v),
                onChanged: onChanged == null ? null : (v) => onChanged!(roundMoney(v)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.name,
    required this.amount,
    required this.date,
    required this.picked,
    required this.included,
    required this.onPick,
    required this.onIncluded,
  });
  final String name;
  final double amount;
  final String date;
  final bool picked;
  final bool included;
  final VoidCallback? onPick;
  final ValueChanged<bool> onIncluded;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(14);
    return Row(
      spacing: Space.s,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: onPick != null,
            selected: onPick == null ? null : picked,
            child: Material(
              color: picked ? c.surface2 : Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: onPick,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: Styles.body.copyWith(
                            fontSize: 14,
                            height: 1.3,
                            color: included ? null : c.muted,
                          ),
                        ),
                        Text(
                          included
                              ? '${keepTogether(formatMoney(amount))}, ${formatDayMonth(date)}'
                              : 'Left out',
                          style: Styles.small.copyWith(height: 1.3, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: 'Include $name',
            child: Switch(
              value: included,
              activeTrackColor: c.chart,
              activeThumbColor: c.surface,
              trackOutlineColor: WidgetStatePropertyAll(included ? Colors.transparent : c.chartPast),
              onChanged: onIncluded,
            ),
          ),
        ),
      ],
    );
  }
}
