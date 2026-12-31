import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/theme/tokens.dart';
import '../tab_page.dart';

/// Money from today to payday, stepping down as each bill is paid. Choosing
/// a day says what is due and what it leaves.
class BalancePanel extends StatefulWidget {
  const BalancePanel({super.key, required this.state, required this.today});
  final AppState state;
  final String today;

  @override
  State<BalancePanel> createState() => _BalancePanelState();
}

class _BalancePanelState extends State<BalancePanel> {
  /// Null until a day is chosen: then the next bill, or payday.
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cycle = widget.state.cycle;
    final a = allowance(widget.state, widget.today);
    if (cycle == null || a.expired) {
      return TabPanel(
        title: 'Plan',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.s),
          child: Text(
            cycle == null
                ? 'Set up your pay to see how your bills use it.'
                : 'It’s payday. Start your next cycle on Home to see how its bills use your pay.',
            style: Styles.body.copyWith(color: c.heroMuted),
          ),
        ),
      );
    }

    final steps = balanceSteps(a, widget.today, reserveBills: cycle.reserveBills);
    // Payday closes the line; no bill in this cycle falls on it.
    final stops = [...steps, BalanceStep(date: cycle.nextPayday, bills: const [], balance: a.free)];
    final chosen = stops.firstWhere((s) => s.date == _chosen, orElse: () => stops.first);
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final what = Text(
      _what(chosen),
      style: Styles.small.copyWith(fontSize: 14, color: c.onHero, fontWeight: FontWeight.w600),
    );
    final leaves = Text(
      _leaves(chosen, cycle.reserveBills),
      textAlign: large ? TextAlign.start : TextAlign.end,
      style: Styles.small.copyWith(fontSize: 14, color: chosen.balance < 0 ? c.heroDanger : c.heroMuted),
    );

    return TabPanel(
      title: 'Plan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: MergeSemantics(
                child: large
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [what, leaves])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: chosen.bills.isEmpty ? 2 : 3, child: what),
                          const SizedBox(width: Space.m),
                          Expanded(flex: chosen.bills.isEmpty ? 3 : 2, child: leaves),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: Space.m),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: _BalanceLine(
              start: a.balance,
              steps: steps,
              chosen: chosen,
              days: a.days,
              today: widget.today,
            ),
          ),
          const SizedBox(height: Space.l),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in stops)
                      SizedBox(
                        width: math.min(96, math.max(large ? 76 : 62, box.maxWidth / stops.length)),
                        child: _Stop(
                          weekday: s.bills.isEmpty
                              ? 'Payday'
                              : s.date == widget.today
                              ? 'Today'
                              : weekdayShort(mondayIndex(s.date)),
                          day: parseDateKey(s.date).day,
                          selected: s.date == chosen.date,
                          semanticLabel:
                              '${s.bills.isEmpty ? '' : '${formatLongDate(s.date)}, '}'
                              '${_what(s)}, ${_leaves(s, cycle.reserveBills)}',
                          onTap: () => setState(() => _chosen = s.date),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _what(BalanceStep s) {
    if (s.bills.isEmpty) return 'Payday, ${formatShortDate(s.date)}';
    final name = s.bills.first.name.isEmpty ? 'Unnamed' : s.bills.first.name;
    final more = s.bills.length > 1 ? ' and ${s.bills.length - 1} more' : '';
    return '$name$more, ${formatMoney(s.total)}';
  }

  static String _leaves(BalanceStep s, bool reserveBills) {
    if (s.balance < 0) return 'short by ${formatMoney(-s.balance)}';
    if (s.bills.isEmpty) return '${formatMoney(s.balance)} after bills';
    return reserveBills ? 'leaves ${formatMoney(s.balance)}' : 'already left out';
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.weekday,
    required this.day,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });
  final String weekday;
  final int day;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.heroTop : c.onHero;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: spoken(semanticLabel),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.onHero : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s, horizontal: Space.xs),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(weekday, style: Styles.small.copyWith(fontSize: 12, color: fg)),
                ),
                Text(
                  '$day',
                  style: Styles.bodyStrong.copyWith(color: fg, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The stepped line. A picture of what the days below it say, so screen
/// readers skip it.
class _BalanceLine extends StatelessWidget {
  const _BalanceLine({
    required this.start,
    required this.steps,
    required this.chosen,
    required this.days,
    required this.today,
  });
  final double start;
  final List<BalanceStep> steps;
  final BalanceStep chosen;
  final int days;
  final String today;

  double _x(String date) => (daysBetween(today, date) / days).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(end: Offset(_x(chosen.date), chosen.balance)),
        duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (context, dot, _) => CustomPaint(
          size: const Size(double.infinity, 100),
          painter: _LinePainter(
            start: start,
            steps: [for (final s in steps) Offset(_x(s.date), s.balance)],
            dot: dot,
            line: c.onHero,
            fill: c.onHero.withValues(alpha: 0.16),
            mark: c.pop,
            edge: c.hero,
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.start,
    required this.steps,
    required this.dot,
    required this.line,
    required this.fill,
    required this.mark,
    required this.edge,
  });
  final double start;

  /// Where the balance drops: how far along, from 0 to 1, and to what.
  final List<Offset> steps;
  final Offset dot;
  final Color line;
  final Color fill;
  final Color mark;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [0.0, start, for (final s in steps) s.dy];
    final top = values.reduce(math.max);
    final bottom = values.reduce(math.min);
    final span = top - bottom;
    const inset = 8.0;
    double y(double v) => span == 0 ? size.height - 1 : inset + (top - v) / span * (size.height - inset - 1);

    final path = Path()..moveTo(0, y(start));
    var level = start;
    for (final s in steps) {
      path
        ..lineTo(s.dx * size.width, y(level))
        ..lineTo(s.dx * size.width, y(s.dy));
      level = s.dy;
    }
    path.lineTo(size.width, y(level));

    // Shaded down to (or, once short, up to) nothing left.
    final area = Path.from(path)
      ..lineTo(size.width, y(0))
      ..lineTo(0, y(0))
      ..close();
    canvas
      ..drawPath(area, Paint()..color = fill)
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );

    final at = Offset(dot.dx * size.width, y(dot.dy));
    final dash = Paint()
      ..color = mark
      ..strokeWidth = 1.5;
    for (var d = 0.0; d < size.height; d += 7) {
      canvas.drawLine(Offset(at.dx, d), Offset(at.dx, math.min(d + 3, size.height)), dash);
    }
    canvas
      ..drawCircle(at, 8, Paint()..color = edge)
      ..drawCircle(at, 5.5, Paint()..color = mark);
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}
