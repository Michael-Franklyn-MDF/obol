import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/dates.dart';
import '../domain/models.dart';
import 'backup.dart';
import 'backup_io.dart';
import 'storage.dart';

/// The backup being looked at, kept apart from the app's own data.
const desktopViewKey = 'obol-desktop-view';

/// Set when this browser should open the full app instead of the overview.
const desktopAppKey = 'obol-desktop-app';

/// A phone backup opened to look at.
final class OpenedBackup {
  const OpenedBackup({required this.state, required this.asOf, this.time});
  final AppState state;

  /// The day the backup was made: "today" for every figure drawn from it.
  final String asOf;

  /// `08:40`, when the backup says.
  final String? time;
}

/// Reads [text], or throws [InvalidBackupException] with a message to show.
OpenedBackup readBackup(String text, {String name = ''}) {
  final state = importBackup(text);
  final cycle = state.cycle;
  if (cycle == null) {
    throw const InvalidBackupException(
      'This file has no pay cycle in it. Set up Obol on your phone, then export a backup and open that.',
    );
  }

  final exported = DateTime.tryParse('${(jsonDecode(text) as Map)['exportedAt']}');
  if (exported != null) {
    String two(int n) => '$n'.padLeft(2, '0');
    return OpenedBackup(
      state: state,
      asOf: dateKeyOf(exported),
      time: '${two(exported.hour)}:${two(exported.minute)}',
    );
  }
  // Backups from before that was saved: the file name, then the newest entry.
  final named = RegExp(r'^obol-backup-(\d{4}-\d{2}-\d{2})').firstMatch(name)?.group(1);
  if (isValidDateString(named)) return OpenedBackup(state: state, asOf: named!);
  final dates = [
    cycle.start,
    for (final x in state.dailySpend) x.date,
    for (final x in cycle.received) x.date,
    for (final x in cycle.payments) x.date,
  ]..sort();
  return OpenedBackup(state: state, asOf: dates.last);
}

/// What the desktop overview is showing. It only ever writes its own two
/// keys, never the app's data.
class DesktopStore extends ChangeNotifier {
  DesktopStore(this._store, {this.pickFile = pickTextFile});

  /// Picks up where this browser left off. A saved backup that can no longer
  /// be read is ignored, and replaced by the next one opened.
  factory DesktopStore.load(KeyValueStore store, {Future<PickedFile?> Function() pickFile = pickTextFile}) {
    final desktop = DesktopStore(store, pickFile: pickFile);
    try {
      desktop._usesApp = store.read(desktopAppKey) != null;
      final raw = store.read(desktopViewKey);
      if (raw != null) {
        final saved = jsonDecode(raw) as Map;
        desktop._backup = readBackup(saved['text'] as String, name: saved['name'] as String);
      }
    } catch (_) {}
    return desktop;
  }

  final KeyValueStore _store;
  final Future<PickedFile?> Function() pickFile;
  OpenedBackup? _backup;
  bool _usesApp = false;

  OpenedBackup? get backup => _backup;

  /// Whether this browser shows the full app rather than the overview.
  bool get usesApp => _usesApp;

  /// Shows [file] in place of any earlier backup. Returns false when it could
  /// not be kept, so it will be gone after a reload. An unreadable file throws
  /// [InvalidBackupException] and changes nothing.
  Future<bool> open(PickedFile file) async {
    _backup = readBackup(file.text, name: file.name);
    notifyListeners();
    if (await _write(desktopViewKey, jsonEncode({'name': file.name, 'text': file.text}))) return true;
    // Never leave the older backup to come back in this one's place.
    await _remove(desktopViewKey);
    return false;
  }

  /// Returns false when the saved copy could not be deleted.
  Future<bool> close() async {
    if (!await _remove(desktopViewKey)) return false;
    _backup = null;
    notifyListeners();
    return true;
  }

  Future<void> showApp(bool value) async {
    _usesApp = value;
    notifyListeners();
    await (value ? _write(desktopAppKey, 'true') : _remove(desktopAppKey));
  }

  Future<bool> _write(String key, String value) async {
    try {
      await _store.write(key, value);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _remove(String key) async {
    try {
      await _store.remove(key);
      return true;
    } catch (_) {
      return false;
    }
  }
}
