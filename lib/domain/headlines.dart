/// The sentences that open each page of the desktop overview. Each is picked
/// by a rule from the figures in `insights.dart`, for good news, bad news and
/// too little to say.
library;

import 'dates.dart';
import 'format.dart';
import 'insights.dart';
import 'models.dart';
import 'money.dart';

final class Headline {
  const Headline(this.title, this.text);
  final String title;
  final String text;
}

/// Fewer days than this is too early to judge a pace.
const _earlyDays = 5;

/// Differences under 5% read as "about the same".
const _same = 0.05;

String _money(double amount) => formatMoney(jsRound(amount.abs()));

/// For "Fridays are your expensive days".
String weekdayPlural(int mondayIndex) =>
    const ['Mondays', 'Tuesdays', 'Wednesdays', 'Thursdays', 'Fridays', 'Saturdays', 'Sundays'][mondayIndex];

const _numbers = [
  'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', //
  'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
];

/// `Fourteen days`, `Twenty-one days`, then digits.
String _daysInWords(int count) {
  final words = count < 20
      ? _numbers[count - 1]
      : count < 40
      ? '${count < 30 ? 'Twenty' : 'Thirty'}${count % 10 == 0 ? '' : '-${_numbers[count % 10 - 1].toLowerCase()}'}'
      : '$count';
  return '$words ${count == 1 ? 'day' : 'days'}';
}

/// How this cycle's spending compares with the last by the same day.
({double now, double before})? _compared(AppState state, String today) {
  final now = currentSpending(state, today), before = previousSpending(state);
  if (now == null || before == null) return null;
  final day = daysBetween(now.start, today) + 1;
  return (now: now.total, before: before.running(day.clamp(1, before.length)).last);
}

bool _isSame(double now, double before) => (now - before).abs() <= before * _same;

Headline overviewHeadline(AppState state, String today) {
  final f = forecast(state, today)!;
  final cycle = state.cycle!;
  final span = 'Your pay cycle so far, ${formatDayMonth(cycle.start)} to ${formatDayMonth(today)}';
  if (today.compareTo(cycle.nextPayday) >= 0) {
    return Headline('It’s payday. Time for the next cycle.', span);
  }
  if (f.runsOut == today) return Headline('You’ve spent more than you had.', span);
  final into = '${_daysInWords(f.day)} in';
  if (f.day >= _earlyDays && f.left < 0) return Headline('$into, you’re heading for a shortfall.', span);
  final c = _compared(state, today);
  if (f.day < _earlyDays || c == null || (c.now == 0 && c.before == 0)) {
    return Headline(
      f.day == 1
          ? 'A new pay cycle starts today.'
          : '$into, you’ve spent ${_money(currentSpending(state, today)!.total)}.',
      span,
    );
  }
  if (_isSame(c.now, c.before)) return Headline('$into, you’re level with last time.', span);
  return Headline(
    c.now < c.before ? '$into, you’re ahead of last time.' : '$into, you’re spending faster than last time.',
    span,
  );
}

/// [what] is null on the forecast itself, and set while trying something out.
Headline paydayHeadline(AppState state, String today, {WhatIf? what}) {
  final plain = forecast(state, today)!;
  final cycle = state.cycle!;
  if (plain.ahead.isEmpty) {
    return Headline(
      'Payday has come.',
      plain.left < 0
          ? 'You ended ${_money(plain.left)} short. Start the next cycle in the app.'
          : 'You ended with ${_money(plain.left)} left over. Start the next cycle in the app.',
    );
  }
  if (plain.runsOut == today) {
    return Headline(
      'You’re already ${_money(plain.past.last.balance)} short.',
      'Payday is ${formatShortDate(cycle.nextPayday)}. Until then, every bill and purchase adds to that.',
    );
  }
  final f = what == null ? plain : forecast(state, today, what: what)!;
  if (f.left < 0) {
    final when = f.runsOut == null || f.runsOut == cycle.nextPayday
        ? 'You’d be ${_money(f.left)} short by payday.'
        : 'You’d run out on ${formatShortDate(f.runsOut!)}.';
    final afford = plain.affordable ?? 0;
    return Headline(
      when,
      what != null
          ? 'That plan leaves you ${_money(f.left)} short. Ease something back until the line stays above zero.'
          : afford > 0
          ? 'You spend about ${_money(f.pace)} a day. Keep it to ${_money(afford)} and you reach payday.'
          : 'Your bills come to more than the money you have, before any everyday spending.',
    );
  }
  if (what != null) {
    final change = roundMoney(f.left - plain.left);
    return Headline(
      'You’d reach payday with ${_money(f.left)}.',
      change.abs() < 1
          ? 'That is the same as your current pace would leave.'
          : 'That is ${_money(change)} ${change > 0 ? 'more' : 'less'} than your current pace would leave. '
                'The thin line shows where you were heading.',
    );
  }
  if (f.day < _earlyDays) {
    return Headline(
      'It’s early, but you’re heading for ${_money(f.left)} at payday.',
      'Only ${plural(f.day, 'day')} in, so this will move as you spend.',
    );
  }
  final bills = [for (final d in f.ahead) ...d.bills];
  final biggest = bills.isEmpty ? null : bills.reduce((a, b) => b.amount > a.amount ? b : a);
  return Headline(
    'Keep this up and you reach payday with about ${_money(f.left)}.',
    'You spend ${_money(f.pace)} a day at the moment. '
        '${biggest == null ? 'No bills are left before payday.' : '${biggest.name} is the biggest bill to come, and every bill is already counted.'}',
  );
}

Headline spendingHeadline(AppState state, String today, {Id? category}) {
  final totals = categoryTotals(state, today);
  final spent = currentSpending(state, today)!.total;
  if (spent == 0) {
    return const Headline('Nothing spent yet.', 'Expenses you add on your phone show up here by category.');
  }
  final picked = totals.where((c) => c.category.id == category).firstOrNull;
  if (picked != null) {
    final before = picked.before;
    if (picked.now == 0) {
      return Headline(
        'Nothing spent on ${picked.category.name}.',
        'By this day last time it had taken ${_money(before!)}.',
      );
    }
    final share = (picked.now / spent * 100).round();
    return Headline(
      '${picked.category.name} took ${_money(picked.now)}.',
      'That is $share% of this cycle’s spending'
          '${before == null
              ? '.'
              : _isSame(picked.now, before)
              ? ', about the same as by this day last time.'
              : ', and ${_money(picked.now - before)} ${picked.now < before ? 'less' : 'more'} than by this day last time.'}',
    );
  }
  final top = totals.first;
  final share = (top.now / spent * 100).round();
  final days = forecast(state, today)!.day;
  // The biggest move worth a mention: at least 5% of all spending.
  final moved = [
    for (final c in totals)
      if (c.before case final before? when (c.now - before).abs() >= spent * 0.05 && !_isSame(c.now, before))
        c,
  ]..sort((a, b) => (b.now - b.before!).abs().compareTo((a.now - a.before!).abs()));
  final base =
      'You have spent ${_money(spent)} in ${plural(days, 'day')}, $share% of it on ${top.category.name}.';
  if (moved.isEmpty) return Headline('${top.category.name} takes the most.', base);
  final m = moved.first;
  final fell = m.now < m.before!;
  return Headline(
    m.category.id == top.category.id
        ? '${top.category.name} takes the most, ${fell ? 'but less than last time' : 'and more than last time'}.'
        : '${top.category.name} takes the most. ${m.category.name} ${fell ? 'fell' : 'rose'} the furthest.',
    '$base ${m.category.name} is ${_money(m.now - m.before!)} ${fell ? 'lower' : 'higher'} than by this day last time.',
  );
}

/// Names the weekdays the biggest days mostly fall on, or null without any.
String? biggestDaysTitle(List<DayTotal> days) {
  final top = [...biggestWeekdays(days)]..sort();
  return top.isEmpty ? null : 'Your biggest days are mostly ${top.map(weekdayPlural).join(' and ')}';
}

Headline trendsHeadline(AppState state, String today) {
  final c = _compared(state, today);
  final day = forecast(state, today)!.day;
  if (c == null) {
    final top = expensiveWeekday(weekdayAverages(dailyTotals(state, today)));
    return Headline(
      top == null ? 'Your trends are still building.' : '${weekdayPlural(top)} are your expensive days.',
      'Once a whole pay cycle is on record, this page compares it with the next.',
    );
  }
  final difference = _money(c.now - c.before);
  return Headline(
    _isSame(c.now, c.before)
        ? 'You’re spending about the same as last time.'
        : 'You’ve spent $difference ${c.now < c.before ? 'less' : 'more'} than last time.',
    'By day $day of your last cycle you were at ${_money(c.before)}. This time it’s ${_money(c.now)}.',
  );
}

Headline cyclesHeadline(AppState state, String today) {
  final rows = cycleRows(state, today);
  final now = rows.last;
  final done = rows.sublist(0, rows.length - 1);
  final heading = now.left < 0
      ? 'This one is heading for ${_money(now.left)} short.'
      : 'This one is heading for about ${_money(now.left)} left over.';
  if (done.isEmpty) {
    return Headline(
      'Your first pay cycle on record.',
      '$heading Each payday adds a row here, so you can see how they compare.',
    );
  }
  final last = done.last;
  final text =
      'Last cycle ended ${last.left < 0 ? '${_money(last.left)} short' : 'with ${_money(last.left)} left over'}. '
      '$heading';
  if (now.left < 0) return Headline('This cycle needs some care.', text);
  final early = forecast(state, today)!.day < _earlyDays;
  if (!early && done.length > 1 && done.every((r) => now.left > r.left)) {
    return Headline('This could be your best finish since ${formatMonthYear(done.first.end)}.', text);
  }
  final change = now.left - last.left;
  if (early || change.abs() <= last.left.abs() * _same) {
    return Headline(early ? 'A new cycle to compare.' : 'You’re on course to match last time.', text);
  }
  return Headline(
    change > 0 ? 'You should finish better than last time.' : 'You may finish with less than last time.',
    text,
  );
}
