/// Money and date text, matching the web app (`src/lib/format.ts`).
library;

import 'dates.dart';

const _weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// While true, [formatMoney] gives [hiddenAmount] in place of the figures, so
/// that every sentence and label with money in it is covered. Set by
/// `AppStore` from the user's choice.
bool amountsHidden = false;

const hiddenAmount = '••••';

/// [text] for a screen reader, which would read the dots one by one.
String spoken(String text) =>
    text.replaceAll('KSh $hiddenAmount', 'hidden amount').replaceAll(hiddenAmount, 'hidden amount');

/// `KSh 1,234.5`: thousands separators, up to 2 decimals (half away from zero,
/// on the shortest decimal form like `Intl.NumberFormat`), minus sign if negative.
/// Pass [show] for an amount being typed, which is never hidden.
String formatMoney(double amount, {bool symbol = true, bool show = false}) {
  final text = amountsHidden && !show ? hiddenAmount : formatNumber(amount);
  return symbol ? 'KSh $text' : text;
}

/// The bare figures, for calculations and text fields. For money on screen use
/// [formatMoney], which can be hidden.
String formatNumber(double amount) {
  if (amount.isNaN) return 'NaN';
  if (amount.isInfinite) return amount > 0 ? '∞' : '-∞';
  if (amount == 0) return '0';
  final negative = amount < 0;
  var digits = amount.abs().toString();
  if (digits.contains('e')) digits = amount.abs().toStringAsFixed(amount.abs() < 1 ? 20 : 2);
  final dot = digits.indexOf('.');
  var whole = dot < 0 ? digits : digits.substring(0, dot);
  var frac = dot < 0 ? '' : digits.substring(dot + 1);

  if (frac.length > 2) {
    final roundUp = frac.codeUnitAt(2) >= 0x35; // '5'
    var cents = int.parse(frac.substring(0, 2)) + (roundUp ? 1 : 0);
    if (cents == 100) {
      cents = 0;
      whole = (BigInt.parse(whole) + BigInt.one).toString();
    }
    frac = cents.toString().padLeft(2, '0');
  }
  frac = frac.replaceFirst(RegExp(r'0+$'), '');

  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final body = frac.isEmpty ? '$grouped' : '$grouped.$frac';
  return body == '0' ? '0' : (negative ? '-$body' : body);
}

/// A short figure for tight spaces: `2,400`, then `125k` and `1.2M`.
String formatCompact(double amount) {
  if (amountsHidden) return hiddenAmount;
  final size = amount.abs();
  if (size < 99999.5) return formatNumber(amount.roundToDouble());
  if (size < 999500) return '${formatNumber((amount / 1000).roundToDouble())}k';
  return '${formatNumber((amount / 100000).roundToDouble() / 10)}M';
}

/// `Tue 20 Oct`
String formatShortDate(String date) {
  final d = parseDateKey(date);
  return '${_weekdaysShort[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// `Tuesday 20 October`
String formatLongDate(String date) {
  final d = parseDateKey(date);
  return '${_weekdaysLong[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';
}

/// `20 Oct`
String formatDayMonth(String date) {
  final d = parseDateKey(date);
  return '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// `October 2026`
String formatMonthYear(String date) {
  final d = parseDateKey(date);
  return '${monthNames[d.month - 1]} ${d.year}';
}

/// `Today`, `Yesterday`, `Tomorrow` or the short date.
String formatRelativeDate(String date, String today) {
  final diff = daysBetween(today, date);
  return switch (diff) {
    0 => 'Today',
    -1 => 'Yesterday',
    1 => 'Tomorrow',
    _ => formatShortDate(date),
  };
}

String weekdayShort(int mondayIndex) => _weekdaysShort[mondayIndex];

String plural(int count, String one, [String? many]) => '$count ${count == 1 ? one : (many ?? '${one}s')}';
