import 'dart:convert';

import 'storage.dart';

/// Kept apart from app data so these choices never touch the budget, and are
/// not part of a backup.
const prefsKey = 'salary-planner-prefs';

enum ThemePreference { system, light, dark }

/// How long Obol can be left before it asks to be unlocked again.
enum LockAfter {
  now('Straight away', Duration.zero),
  oneMinute('After 1 minute', Duration(minutes: 1)),
  fiveMinutes('After 5 minutes', Duration(minutes: 5));

  const LockAfter(this.label, this.time);
  final String label;
  final Duration time;
}

/// Choices about this device rather than the budget.
final class Prefs {
  const Prefs({
    this.theme = ThemePreference.system,
    this.hideAmounts = false,
    this.lock = false,
    this.lockAfter = LockAfter.oneMinute,
  });

  final ThemePreference theme;
  final bool hideAmounts;
  final bool lock;
  final LockAfter lockAfter;

  Prefs copyWith({ThemePreference? theme, bool? hideAmounts, bool? lock, LockAfter? lockAfter}) => Prefs(
    theme: theme ?? this.theme,
    hideAmounts: hideAmounts ?? this.hideAmounts,
    lock: lock ?? this.lock,
    lockAfter: lockAfter ?? this.lockAfter,
  );
}

Prefs loadPrefs(KeyValueStore store) {
  try {
    final parsed = jsonDecode(store.read(prefsKey) ?? '{}');
    if (parsed is! Map) return const Prefs();
    return Prefs(
      theme: ThemePreference.values.asNameMap()[parsed['theme']] ?? ThemePreference.system,
      hideAmounts: parsed['hideAmounts'] == true,
      lock: parsed['lock'] == true,
      lockAfter: LockAfter.values.asNameMap()[parsed['lockAfter']] ?? LockAfter.oneMinute,
    );
  } catch (_) {
    return const Prefs();
  }
}

Future<void> savePrefs(KeyValueStore store, Prefs prefs) => store.write(
  prefsKey,
  jsonEncode({
    'theme': prefs.theme.name,
    'hideAmounts': prefs.hideAmounts,
    'lock': prefs.lock,
    'lockAfter': prefs.lockAfter.name,
  }),
);
