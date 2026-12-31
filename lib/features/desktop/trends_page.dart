import 'package:material_ui/material_ui.dart';

import '../../domain/headlines.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../ui/theme/tokens.dart';
import 'charts.dart';
import 'page_parts.dart';

/// How spending is changing: against the last cycle, by weekday, day by day.
class TrendsPage extends StatelessWidget {
  const TrendsPage({super.key, required this.state, required this.today});
  final AppState state;
  final String today;

  @override
  Widget build(BuildContext context) {
    final previous = previousSpending(state);
    final days = dailyTotals(state, today);
    final averages = weekdayAverages(days);
    final top = expensiveWeekday(averages);

    Widget card(String title, String? note, Widget child) => PageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(title, note: note),
          const SizedBox(height: Space.l),
          child,
        ],
      ),
    );
    Widget waiting(String text) => Text(text, style: Styles.body.copyWith(color: context.colors.muted));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(trendsHeadline(state, today)),
        card(
          previous == null ? 'This cycle so far' : 'This cycle against the last',
          'Added up day by day',
          PaceChart(
            current: currentSpending(state, today)!,
            previous: previous,
            day: forecast(state, today)!.day,
            height: 230,
          ),
        ),
        const SizedBox(height: Space.m),
        CardPair(
          card(
            // Without a cycle to compare with, the page's headline names the day.
            top == null || previous == null
                ? 'Your average week'
                : '${weekdayPlural(top)} are your expensive days',
            averages == null ? null : 'KSh, average',
            averages == null
                ? waiting('After two weeks of spending, this shows which days cost you the most.')
                : WeekdayBars(averages: averages, top: top),
          ),
          card(
            biggestDaysTitle(days) ?? 'Every day, darker where you spent more',
            null,
            days.isEmpty ? waiting('Expenses you add on your phone fill this in.') : DayGrid(days: days),
          ),
          flex: (5, 7),
        ),
      ],
    );
  }
}
