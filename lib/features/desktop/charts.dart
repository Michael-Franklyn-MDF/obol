/// The charts on the desktop overview, painted from the figures in
/// `insights.dart`. Pointing at one (or tapping it) shows that day's figures.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../ui/theme/tokens.dart';

String _whole(double amount) => formatMoney(jsRound(amount), symbol: false);
String _money(double amount) => formatMoney(jsRound(amount));

/// `0`, `500`, `25k`, `1.5M`: short enough for an axis. Blank while amounts
/// are hidden.
String axisLabel(double value) {
  if (amountsHidden) return '';
  final size = value.abs();
  if (size >= 1000000) return '${formatNumber(value / 1000000)}M';
  if (size >= 1000) return '${formatNumber(value / 1000)}k';
  return formatNumber(value);
}

/// Round numbers from at or below [low] to at or above [high], zero included.
List<double> axisTicks(double low, double high) {
  final bottom = math.min(0.0, low);
  final top = math.max(bottom + 100, high);
  final raw = (top - bottom) / 4;
  final size = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10].map((m) => m * size).firstWhere((s) => s >= raw * 0.999);
  return [for (var i = (bottom / step).floor(); i <= (top / step - 1e-9).ceil(); i++) i * step];
}

/// Where a chart's lines go inside its box.
final class _Plot {
  _Plot(this.size, this.area, this.ticks, this.count);
  final Size size;
  final Rect area;
  final List<double> ticks;

  /// How many days run along the bottom.
  final int count;

  double x(int i) => area.left + (count < 2 ? 0 : i / (count - 1)) * area.width;
  double y(double v) => area.bottom - (v - ticks.first) / (ticks.last - ticks.first) * area.height;

  int nearest(double dx) => count < 2 ? 0 : ((dx - area.left) / area.width * (count - 1)).round();
}

TextPainter _text(String text, Color color, TextScaler scaler, {FontWeight weight = FontWeight.w400}) =>
    TextPainter(
      text: TextSpan(
        text: text,
        style: geist(12, weight).copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();

typedef _Draw = void Function(Canvas canvas, _Plot plot, int? pointed);

/// Lets the days of a chart be stepped through without a mouse: with the arrow
/// keys, Home and End once it has focus, or with a screen reader, which hears
/// the figures of each day.
class _Steps extends StatefulWidget {
  const _Steps({
    required this.label,
    required this.count,
    required this.pointed,
    required this.start,
    required this.figures,
    required this.onPoint,
    required this.child,
    this.onHero = false,
    this.weekly = false,
  });
  final String label;
  final int count;
  final int? pointed;

  /// The day it starts from.
  final int start;
  final String Function(int index) figures;
  final ValueChanged<int?> onPoint;
  final bool onHero;

  /// Set when days run down and weeks run across.
  final bool weekly;
  final Widget child;

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> {
  bool _focused = false;

  int get _at => math.min(widget.pointed ?? widget.start, widget.count - 1);

  int _clamp(int index) => index.clamp(0, widget.count - 1);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final across = widget.weekly ? 7 : 1;
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => _at + across,
      LogicalKeyboardKey.arrowLeft => _at - across,
      LogicalKeyboardKey.arrowDown when widget.weekly => _at + 1,
      LogicalKeyboardKey.arrowUp when widget.weekly => _at - 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => widget.count - 1,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    // A week further than there is stays put, rather than changing weekday.
    if (to >= 0 && to < widget.count) widget.onPoint(to);
    return KeyEventResult.handled;
  }

  void _onFocus(bool focused) {
    setState(() => _focused = focused);
    widget.onPoint(focused ? _at : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: widget.label,
      value: widget.figures(_at),
      increasedValue: widget.figures(_clamp(_at + 1)),
      decreasedValue: widget.figures(_clamp(_at - 1)),
      onIncrease: _at < widget.count - 1 ? () => widget.onPoint(_at + 1) : null,
      onDecrease: _at > 0 ? () => widget.onPoint(_at - 1) : null,
      child: Focus(
        onFocusChange: _onFocus,
        onKeyEvent: _onKey,
        child: ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.passthrough,
            children: [
              widget.child,
              if (_focused)
                Positioned.fill(
                  left: -10,
                  top: -8,
                  right: -10,
                  bottom: -8,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: widget.onHero ? c.onHero : c.chart, width: 2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The frame both day charts share: axis on the left, a marker that follows
/// the pointer, and the details beside it.
class _DayChart extends StatefulWidget {
  const _DayChart({
    required this.height,
    required this.ticks,
    required this.count,
    required this.label,
    required this.draw,
    required this.details,
    required this.pointAt,
    required this.start,
    this.right,
    this.onHero = false,
  });
  final double height;
  final List<double> ticks;
  final int count;

  /// What the chart shows, for screen readers.
  final String label;

  /// Room kept on the right for this label.
  final String? right;

  /// Set on a blue panel, where the ink is pale.
  final bool onHero;
  final _Draw draw;
  final (String, List<String>) Function(int index) details;
  final double Function(int index) pointAt;

  /// Today, where stepping through the days starts.
  final int start;

  @override
  State<_DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<_DayChart> {
  int? _pointed;

  void _point(_Plot plot, Offset at) {
    final index = plot.nearest(at.dx).clamp(0, plot.count - 1);
    if (index != _pointed) setState(() => _pointed = index);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scaler = _chartScaler(context);
    final line = scaler.scale(12) * 1.4;
    final muted = widget.onHero ? c.heroMuted : c.muted;
    final axis = [for (final t in widget.ticks) _text(axisLabel(t), muted, scaler)];
    final left = axis.map((t) => t.width).reduce(math.max) + 14;
    final right = widget.right == null ? 0.0 : _text(widget.right!, c.muted, scaler).width + 10;
    final height = widget.height + line * 2;

    return _Steps(
      label: widget.label,
      count: widget.count,
      pointed: _pointed,
      start: widget.start,
      onHero: widget.onHero,
      figures: (i) {
        final (title, lines) = widget.details(i);
        return [title, ...lines].join(', ');
      },
      onPoint: (i) => setState(() => _pointed = i),
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, height);
          final plot = _Plot(
            size,
            Rect.fromLTRB(left, line / 2, size.width - right, height - line - 10),
            widget.ticks,
            widget.count,
          );
          final pointed = _pointed != null && _pointed! < widget.count ? _pointed : null;
          return MouseRegion(
            onHover: (e) => _point(plot, e.localPosition),
            onExit: (_) => setState(() => _pointed = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _point(plot, e.localPosition),
              child: SizedBox.fromSize(
                size: size,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _DayPainter(
                          plot,
                          pointed,
                          axis,
                          widget.onHero ? c.heroTrack : c.separator,
                          muted,
                          widget.draw,
                        ),
                      ),
                    ),
                    if (pointed != null) _details(context, plot, pointed),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Slides from one side of the marker to the other, so it never leaves the
  /// chart, and sits above or below the line rather than over it.
  Widget _details(BuildContext context, _Plot plot, int index) {
    final c = context.colors;
    final (title, lines) = widget.details(index);
    final (paper, ink) = widget.onHero ? (c.onHero, c.heroTop) : (c.text, c.bg);
    final x = plot.x(index), y = plot.y(widget.pointAt(index));
    final below = y < plot.area.center.dy;
    return Positioned(
      left: x,
      top: below ? y + 14 : y - 14,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: Offset(-(x - plot.area.left) / math.max(1, plot.area.width), below ? 0 : -1),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 9),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Styles.label.copyWith(color: ink)),
                for (final line in lines) Text(line, style: Styles.small.copyWith(color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextScaler _chartScaler(BuildContext context) => MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5);

class _DayPainter extends CustomPainter {
  _DayPainter(this.plot, this.pointed, this.axis, this.grid, this.marker, this.draw);
  final _Plot plot;
  final int? pointed;
  final List<TextPainter> axis;
  final Color grid;
  final Color marker;
  final _Draw draw;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, label) in axis.indexed) {
      final y = plot.y(plot.ticks[i]);
      canvas.drawLine(
        Offset(plot.area.left, y),
        Offset(plot.area.right, y),
        Paint()..color = plot.ticks[i] == 0 && plot.ticks.first < 0 ? marker : grid,
      );
      label.paint(canvas, Offset(0, y - label.height / 2));
    }
    if (pointed != null) {
      final x = plot.x(pointed!);
      canvas.drawLine(Offset(x, plot.area.top), Offset(x, plot.area.bottom), Paint()..color = marker);
    }
    draw(canvas, plot, pointed);
  }

  @override
  bool shouldRepaint(_DayPainter old) => true;
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

void _dot(Canvas canvas, Offset at, double radius, Color fill, Color edge, [double ring = 2]) => canvas
  ..drawCircle(at, radius + ring, Paint()..color = edge)
  ..drawCircle(at, radius, Paint()..color = fill);

/// Labels under the chart, most important first; one that would touch an
/// earlier one is left out.
void _bottomLabels(Canvas canvas, _Plot plot, Iterable<(int, TextPainter)> labels) {
  final taken = <(double, double)>[];
  for (final (i, label) in labels) {
    final double left = (plot.x(i) - label.width / 2).clamp(
      plot.area.left,
      math.max(plot.area.left, plot.area.right - label.width),
    );
    final right = left + label.width;
    if (taken.any((t) => left < t.$2 + 12 && right > t.$1 - 12)) continue;
    taken.add((left, right));
    label.paint(canvas, Offset(left, plot.size.height - label.height));
  }
}

/// The balance so far, then where it is heading, bill by bill, to payday.
class BalanceChart extends StatelessWidget {
  const BalanceChart({
    super.key,
    required this.forecast,
    this.before,
    this.height = 200,
    this.onHero = false,
  });
  final Forecast forecast;

  /// Where things were heading before a what if, drawn as a thin line.
  final Forecast? before;
  final double height;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scaler = _chartScaler(context);
    final f = forecast;
    final days = [...f.past, ...f.ahead];
    final now = f.past.length - 1;
    final before = this.before == null ? null : [this.before!.past.last, ...this.before!.ahead];
    final values = [...days, ...?before].map((d) => d.balance);
    final last = days.last;
    final (ink, soft, bad, edge) = onHero
        ? (c.onHero, c.heroMuted, c.heroDanger, c.hero)
        : (c.chart, c.muted, c.danger, c.surface);
    final strong = onHero ? c.onHero : c.text;

    return _DayChart(
      height: height,
      ticks: axisTicks(values.reduce(math.min), values.reduce(math.max)),
      count: days.length,
      onHero: onHero,
      label: spoken(
        'Your balance from ${formatDayMonth(days.first.date)}. '
        'It is ${_money(f.past.last.balance)} on ${formatDayMonth(f.past.last.date)}'
        '${f.ahead.isEmpty ? '.' : ' and heading for ${_money(last.balance)} by payday, ${formatDayMonth(last.date)}'
                  '${before == null ? '' : ', instead of ${_money(before.last.balance)}'}.'}',
      ),
      pointAt: (i) => days[i].balance,
      start: now,
      details: (i) => (
        formatMoney(days[i].balance),
        [
          if (i == now)
            formatShortDate(days[i].date)
          else if (i > now)
            '${formatShortDate(days[i].date)}, forecast'
          else
            '${formatShortDate(days[i].date)}, end of day',
          if (before != null && i > now) 'Before your what if: ${_money(before[i - now].balance)}',
          for (final b in days[i].bills) '${b.name.isEmpty ? 'Unnamed' : b.name}, ${formatMoney(b.amount)}',
        ],
      ),
      draw: (canvas, plot, pointed) {
        Offset at(int i) => Offset(plot.x(i), plot.y(days[i].balance));
        Path through(int from, int to) {
          final path = Path()..moveTo(at(from).dx, at(from).dy);
          for (var i = from + 1; i <= to; i++) {
            path.lineTo(at(i).dx, at(i).dy);
          }
          return path;
        }

        if (before != null) {
          final path = Path()..moveTo(at(now).dx, at(now).dy);
          for (final (i, d) in before.indexed.skip(1)) {
            path.lineTo(plot.x(now + i), plot.y(d.balance));
          }
          canvas.drawPath(path, _stroke(soft.withValues(alpha: 0.7), 1.5));
        }
        final past = through(0, now);
        final ahead = _dashed(through(now, days.length - 1));
        final zero = plot.y(0);
        canvas.drawPath(
          Path.from(past)
            ..lineTo(at(now).dx, zero)
            ..lineTo(plot.x(0), zero)
            ..close(),
          Paint()..color = ink.withValues(alpha: 0.12),
        );
        // Whatever is below nothing left turns red.
        for (final (color, top, bottom) in [(ink, 0.0, zero), (bad, zero, plot.size.height)]) {
          canvas
            ..save()
            ..clipRect(Rect.fromLTRB(0, top, plot.size.width, bottom))
            ..drawPath(past, _stroke(color, 2.5))
            ..drawPath(ahead, _stroke(color, 2.5)..strokeCap = StrokeCap.butt)
            ..restore();
        }
        for (var i = now + 1; i < days.length; i++) {
          if (days[i].bills.isNotEmpty) {
            _dot(canvas, at(i), 5, days[i].balance < 0 ? bad : ink, edge);
          }
        }
        if (pointed != null && pointed != now) _dot(canvas, at(pointed), 5, strong, edge);
        _dot(canvas, at(now), 7, c.pop, c.onPop, 2.5);

        final bills = [
          for (var i = now + 1; i < days.length; i++)
            if (days[i].bills.isNotEmpty) (i, days[i].bills.fold(0.0, (n, b) => n + b.amount)),
        ]..sort((a, b) => b.$2.compareTo(a.$2));
        _bottomLabels(canvas, plot, [
          (now, _text('Today', strong, scaler, weight: FontWeight.w600)),
          if (f.ahead.isNotEmpty) (days.length - 1, _text('Payday', strong, scaler, weight: FontWeight.w600)),
          (0, _text(formatDayMonth(days.first.date), soft, scaler)),
          for (final (i, _) in bills) (i, _text(formatDayMonth(days[i].date), soft, scaler)),
        ]);
      },
    );
  }

  static Path _dashed(Path path) {
    final dashes = Path();
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 12) {
        dashes.addPath(metric.extractPath(d, math.min(d + 7, metric.length)), Offset.zero);
      }
    }
    return dashes;
  }
}

/// Spending added up day by day, over the last cycle's when there is one.
class PaceChart extends StatelessWidget {
  const PaceChart({
    super.key,
    required this.current,
    required this.previous,
    required this.day,
    this.height = 200,
  });
  final CycleSpending current;
  final CycleSpending? previous;

  /// Today's day number.
  final int day;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scaler = _chartScaler(context);
    final now = current.running(day);
    final before = previous?.running(previous!.length);
    final count = math.max(current.length, before?.length ?? 0);
    const lastLabel = 'Last cycle', nowLabel = 'This cycle';

    double? beforeAt(int i) => before?[math.min(i, before.length - 1)];

    return _DayChart(
      height: height,
      ticks: axisTicks(0, math.max(now.last, before?.last ?? 0)),
      count: count,
      right: before == null ? null : lastLabel,
      label: spoken(
        'Spending added up day by day. This cycle has reached ${_money(now.last)} on day $day'
        '${before == null ? '.' : '. The last one was at ${_money(beforeAt(day - 1)!)} by then and ended at ${_money(before.last)}.'}',
      ),
      start: day - 1,
      pointAt: (i) => i < now.length ? now[i] : beforeAt(i) ?? now.last,
      details: (i) => (
        'Day ${i + 1}',
        [
          if (i < now.length) 'This cycle: ${_money(now[i])}' else 'This cycle: still to come',
          if (before != null) 'Last cycle: ${_money(beforeAt(i)!)}',
        ],
      ),
      draw: (canvas, plot, pointed) {
        Path line(List<double> values) {
          final path = Path()..moveTo(plot.x(0), plot.y(values.first));
          for (var i = 1; i < values.length; i++) {
            path.lineTo(plot.x(i), plot.y(values[i]));
          }
          return path;
        }

        var lastTop = double.infinity;
        if (before != null) {
          canvas.drawPath(line(before), _stroke(c.chartPast, 2));
          final label = _text(lastLabel, c.muted, scaler);
          lastTop = plot.y(before.last) - label.height / 2;
          label.paint(canvas, Offset(plot.x(before.length - 1) + 10, lastTop));
        }
        canvas.drawPath(line(now), _stroke(c.chart, 3));
        final end = Offset(plot.x(day - 1), plot.y(now.last));
        _dot(canvas, end, 6, c.chart, c.surface);
        if (pointed != null) {
          if (pointed < now.length) {
            _dot(canvas, Offset(plot.x(pointed), plot.y(now[pointed])), 5, c.text, c.surface);
          }
          if (before != null) {
            _dot(canvas, Offset(plot.x(pointed), plot.y(beforeAt(pointed)!)), 4, c.chartPast, c.surface);
          }
        }

        // On the side of the dot away from the other line.
        final label = _text(nowLabel, c.text, scaler, weight: FontWeight.w600);
        final ahead = before != null && now.last <= beforeAt(day - 1)!;
        final fits = end.dx + 8 + label.width <= plot.size.width;
        var left = end.dx + 8, top = end.dy + 6;
        if (!ahead || !fits) {
          top = end.dy - label.height - 8;
          if (end.dx - label.width - 4 > plot.area.left) left = end.dx - label.width - 4;
        }
        if (left + label.width > plot.x((before?.length ?? count) - 1) &&
            (top - lastTop).abs() < label.height) {
          top = lastTop + label.height;
        }
        label.paint(canvas, Offset(left, math.min(top, plot.area.bottom - label.height)));

        _bottomLabels(canvas, plot, [
          (0, _text('Day 1', c.muted, scaler)),
          (count - 1, _text('Day $count', c.muted, scaler)),
          ((count - 1) ~/ 2, _text('Day ${(count - 1) ~/ 2 + 1}', c.muted, scaler)),
        ]);
      },
    );
  }
}

/// A colour and what it stands for.
class ChartKey extends StatelessWidget {
  const ChartKey(this.items, {super.key, this.onHero = false});

  /// Colour, name, and whether the mark is the thin one.
  final List<(Color, String, bool)> items;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 14,
        runSpacing: Space.xs,
        children: [
          for (final (color, name, thin) in items)
            Text.rich(
              TextSpan(
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Container(
                      width: 12,
                      height: thin ? 5 : 12,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(thin ? 3 : 4),
                      ),
                    ),
                  ),
                  TextSpan(text: name),
                ],
              ),
              style: Styles.small.copyWith(color: onHero ? c.heroMuted : c.muted),
            ),
        ],
      ),
    );
  }
}

/// Spending by category, each over the same category last time.
class CategoryBars extends StatelessWidget {
  const CategoryBars({super.key, required this.totals, this.count = 5, this.picked, this.onPick});
  final List<CategoryTotal> totals;

  /// Categories beyond this many are added up in one last row.
  final int count;

  /// The category that stands out from the rest.
  final Id? picked;

  /// Makes each category a button.
  final ValueChanged<Id>? onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compared = totals.isNotEmpty && totals.first.before != null;
    final whole = totals.length <= count + 1;
    final rest = whole ? const <CategoryTotal>[] : totals.sublist(count);
    double sum(double Function(CategoryTotal) of) => roundMoney(rest.fold(0.0, (n, t) => n + of(t)));
    final rows = [
      for (final t in whole ? totals : totals.take(count))
        (id: t.category.id, name: t.category.name, now: t.now, before: t.before),
      if (rest.isNotEmpty)
        (
          id: null,
          name: '${rest.length} more',
          now: sum((t) => t.now),
          before: compared ? sum((t) => t.before!) : null,
        ),
    ];
    if (rows.every((r) => r.now == 0 && (r.before ?? 0) == 0)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xl),
        child: Text('Nothing spent in this cycle yet.', style: Styles.body.copyWith(color: c.muted)),
      );
    }
    final most = rows.map((r) => math.max(r.now, r.before ?? 0)).reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compared)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: ChartKey([(c.chart, 'This cycle', false), (c.chartPast, 'Last cycle, by this day', true)]),
          ),
        for (final r in rows) _row(context, r.id, r.name, r.now, r.before, most),
      ],
    );
  }

  Widget _row(BuildContext context, Id? id, String name, double now, double? before, double most) {
    final c = context.colors;
    final onTap = id == null || onPick == null ? null : () => onPick!(id);
    final selected = id != null && id == picked;
    final change = before == null ? 0.0 : jsRound(now) - jsRound(before);
    final large = context.isLargeText;
    final scale = MediaQuery.textScalerOf(context).scale(1);

    Widget bar(double value, double height, Color color) => FractionallySizedBox(
      widthFactor: (value / most).clamp(value > 0 ? 0.008 : 0.0, 1.0),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.horizontal(right: Radius.circular(height > 6 ? 4 : 3)),
        ),
      ),
    );

    final bars = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [bar(now, 12, c.chart), if (before != null) bar(before, 5, c.chartPast)],
    );
    final shownBars = picked == null || selected ? bars : Opacity(opacity: 0.4, child: bars);
    final title = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Styles.small.copyWith(fontSize: 14, fontWeight: FontWeight.w500),
    );
    final amount = Text(_whole(now), textAlign: TextAlign.end, style: money(14, letterSpacing: 0));
    final difference = before == null
        ? null
        : Text(
            change == 0 ? 'same' : '${change < 0 ? '↓' : '↑'} ${_whole(change.abs().toDouble())}',
            textAlign: TextAlign.end,
            style: money(13, weight: FontWeight.w400, letterSpacing: 0).copyWith(color: c.muted),
          );

    Widget tappable(Widget child) => onTap == null
        ? Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: child)
        : Material(
            color: selected ? c.surface2 : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14), child: child),
            ),
          );

    return Semantics(
      container: true,
      button: onTap != null,
      selected: onTap == null ? null : selected,
      onTap: onTap,
      label: spoken(
        '$name, ${_money(now)}'
        '${before == null
            ? ''
            : change == 0
            ? ', the same as by this day last time'
            : ', ${_money(change.abs().toDouble())} ${change < 0 ? 'less' : 'more'} than by this day last time'}',
      ),
      child: ExcludeSemantics(
        child: tappable(
          large
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.xs,
                  children: [
                    title,
                    Wrap(spacing: Space.m, children: [amount, ?difference]),
                    shownBars,
                  ],
                )
              : Row(
                  spacing: 10,
                  children: [
                    SizedBox(width: 118 * scale, child: title),
                    Expanded(child: shownBars),
                    ConstrainedBox(
                      constraints: BoxConstraints(minWidth: 54 * scale),
                      child: amount,
                    ),
                    if (difference != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(minWidth: 62 * scale),
                        child: difference,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Where each cycle's money went, on a blue panel; the running one as it
/// should end.
class CycleBars extends StatelessWidget {
  const CycleBars({super.key, required this.rows, this.count = 6, this.roomy = false});
  final List<CycleRow> rows;

  /// Only the latest ones are drawn.
  final int count;

  /// Taller bars, further apart.
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = rows.skip(math.max(0, rows.length - count)).toList();
    double total(CycleRow r) => r.bills + r.spent + math.max(0.0, r.left);
    final most = math.max(1.0, shown.map(total).reduce(math.max));
    // Month names only when each one stands for a single cycle.
    final months = shown.map((r) => formatDayMonth(r.end).split(' ').last).toList();
    final monthly = months.toSet().length == months.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in shown.indexed)
          _row(
            context,
            r,
            r.isForecast
                ? 'Now'
                : monthly
                ? months[i]
                : formatDayMonth(r.end),
            most,
            wide: !monthly,
          ),
        const SizedBox(height: Space.m),
        ChartKey(onHero: true, [
          if (shown.any((r) => r.bills > 0)) (c.heroChartPast, 'Bills', false),
          (c.heroChart, 'Spending', false),
          if (shown.any((r) => r.left > 0)) (c.pop, 'Left over', false),
        ]),
      ],
    );
  }

  Widget _row(BuildContext context, CycleRow r, String name, double most, {required bool wide}) {
    final c = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final weight = r.isForecast ? FontWeight.w600 : FontWeight.w400;
    final parts = [(r.bills, c.heroChartPast), (r.spent, c.heroChart), (math.max(0.0, r.left), c.pop)];
    return Semantics(
      container: true,
      label: spoken(
        '${r.isForecast ? 'This cycle, forecast' : 'Cycle ending ${formatDayMonth(r.end)}'}: '
        '${r.billsKnown ? 'bills ${_money(r.bills)}, ' : ''}spending ${_money(r.spent)}, '
        '${r.left < 0 ? 'short by ${_money(-r.left)}' : 'left over ${_money(r.left)}'}',
      ),
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: roomy ? 8 : 5),
          child: Row(
            spacing: 10,
            children: [
              SizedBox(
                width: (wide ? 50 : 34) * scale,
                child: Text(
                  name,
                  maxLines: 1,
                  style: Styles.small.copyWith(fontSize: 14, fontWeight: weight, color: c.onHero),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: roomy ? 24 : 20,
                  child: LayoutBuilder(
                    builder: (context, box) => Row(
                      spacing: 2,
                      children: [
                        for (final (amount, color) in parts)
                          if (amount > 0)
                            Container(
                              width: math.max(3, (box.maxWidth - 8) * amount / most),
                              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 46 * scale),
                child: Text(
                  _whole(r.left),
                  textAlign: TextAlign.end,
                  style: money(
                    14,
                    weight: weight,
                    letterSpacing: 0,
                  ).copyWith(color: r.left < 0 ? c.heroDanger : c.onHero),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Average spending from Monday to Sunday, with [top] standing out.
class WeekdayBars extends StatelessWidget {
  const WeekdayBars({super.key, required this.averages, required this.top, this.height = 150});
  final List<double> averages;
  final int? top;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final most = math.max(1.0, averages.reduce(math.max));
    return Semantics(
      container: true,
      image: true,
      label: spoken(
        'Average spent on each weekday: '
        '${[for (final (i, x) in averages.indexed) '${weekdayShort(i)} ${_money(x)}'].join(', ')}.',
      ),
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: Space.xs,
            children: [
              for (final (i, x) in averages.indexed)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _whole(x),
                          style: money(
                            12,
                            weight: i == top ? FontWeight.w600 : FontWeight.w400,
                            letterSpacing: 0,
                          ).copyWith(color: i == top ? c.text : c.muted),
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Container(
                        width: 24,
                        height: math.max(2, height * x / most),
                        decoration: BoxDecoration(
                          color: i == top ? c.chart : c.chartPast,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                      const SizedBox(height: Space.s),
                      Text(
                        weekdayShort(i),
                        style: Styles.small.copyWith(
                          color: i == top ? c.text : c.muted,
                          fontWeight: i == top ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A square for every day, a column for every week, darker where more was
/// spent. The line below gives the day pointed at, or else the latest.
class DayGrid extends StatefulWidget {
  const DayGrid({super.key, required this.days});
  final List<DayTotal> days;

  @override
  State<DayGrid> createState() => _DayGridState();
}

class _DayGridState extends State<DayGrid> {
  int? _pointed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scaler = _chartScaler(context);
    final days = widget.days;
    final shade = dayShades(days);
    final shown = days[math.min(_pointed ?? days.length - 1, days.length - 1)];
    final biggest = days.reduce((a, b) => b.total > a.total ? b : a);
    final grid = _GridPainter(
      days: days,
      shades: [for (final d in days) c.heat[shade(d.total)]],
      pointed: _pointed,
      weekdays: [for (var i = 0; i < 7; i++) _text(weekdayShort(i), c.muted, scaler)],
      month: (date) => _text(formatDayMonth(date).split(' ').last, c.muted, scaler),
      ring: c.text,
    );
    void point(Offset at, double width) {
      final index = grid.dayAt(at, width);
      if (index != _pointed) setState(() => _pointed = index);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Steps(
          count: days.length,
          pointed: _pointed,
          start: days.length - 1,
          weekly: true,
          figures: (i) => '${formatShortDate(days[i].date)}, ${_money(days[i].total)}',
          onPoint: (i) => setState(() => _pointed = i),
          label: spoken(
            'What you spent each day from ${formatDayMonth(days.first.date)} to '
            '${formatDayMonth(days.last.date)}. The most was ${_money(biggest.total)} on '
            '${formatShortDate(biggest.date)}.',
          ),
          child: Builder(
            builder: (context) => MouseRegion(
              onHover: (e) => point(e.localPosition, context.size!.width),
              onExit: (_) => setState(() => _pointed = null),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (e) => point(e.localPosition, context.size!.width),
                child: SizedBox(
                  height: grid.height,
                  child: CustomPaint(painter: grid),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.m),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.l,
          runSpacing: Space.s,
          children: [
            // The grid says the same to a screen reader.
            ExcludeSemantics(
              child: Text(
                '${formatShortDate(shown.date)}: ${_money(shown.total)}',
                style: Styles.small.copyWith(color: c.text),
              ),
            ),
            ExcludeSemantics(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 3,
                children: [
                  Text('Less ', style: Styles.small.copyWith(color: c.muted)),
                  for (final color in c.heat)
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                    ),
                  Text(' More', style: Styles.small.copyWith(color: c.muted)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.days,
    required this.shades,
    required this.pointed,
    required this.weekdays,
    required this.month,
    required this.ring,
  });
  final List<DayTotal> days;
  final List<Color> shades;
  final int? pointed;
  final List<TextPainter> weekdays;
  final TextPainter Function(String date) month;
  final Color ring;

  static const _gap = 3.0;

  /// Squares left empty before the first day, so each row is one weekday.
  late final int _offset = mondayIndex(days.first.date);
  late final int _weeks = (_offset + days.length + 6) ~/ 7;
  late final double _row = math.max(20, weekdays.first.height);
  late final double _top = weekdays.first.height + 4;
  late final double _left = weekdays.map((t) => t.width).reduce(math.max) + 10;

  double get height => _top + 7 * _row + 6 * _gap;

  /// One column with its gap; a few weeks do not stretch over the whole card.
  double _column(double width) => math.min(44, (width - _left + _gap) / _weeks);

  int? dayAt(Offset at, double width) {
    if (at.dx < _left || at.dy < _top) return null;
    final week = (at.dx - _left) ~/ _column(width);
    final index = week * 7 + (at.dy - _top) ~/ (_row + _gap) - _offset;
    return week < _weeks && at.dy < height && index >= 0 && index < days.length ? index : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final column = _column(size.width);
    for (final i in const [0, 2, 4, 6]) {
      final label = weekdays[i];
      label.paint(canvas, Offset(0, _top + i * (_row + _gap) + (_row - label.height) / 2));
    }
    for (var i = 0; i < days.length; i++) {
      final at = i + _offset;
      final cell = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          _left + at ~/ 7 * column,
          _top + at % 7 * (_row + _gap),
          math.max(1, column - _gap),
          _row,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(cell, Paint()..color = shades[i]);
      if (i == pointed) canvas.drawRRect(cell.inflate(0.5), _stroke(ring, 2));
    }
    // Each month is named over the week it starts in, where there is room.
    var free = double.negativeInfinity;
    for (var i = 0; i < days.length; i++) {
      if (i > 0 && !days[i].date.endsWith('-01')) continue;
      final label = month(days[i].date);
      final x = _left + (i + _offset) ~/ 7 * column;
      final next = days.indexWhere((d) => d.date.endsWith('-01'), i + 1);
      final crowded = i == 0 && next > 0 && _left + (next + _offset) ~/ 7 * column < x + label.width + 8;
      if (crowded || x < free || x + label.width > size.width) continue;
      label.paint(canvas, Offset(x, 0));
      free = x + label.width + 8;
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => true;
}
