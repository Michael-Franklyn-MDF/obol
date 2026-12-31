/// Backup files: the same JSON the web app exports, so backups move both ways.
library;

import 'dart:convert';

import '../domain/models.dart';
import '../domain/migrate.dart';
import 'storage.dart';

class InvalidBackupException implements Exception {
  const InvalidBackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// [at] is when the backup was made, saved as the phone's own clock time so
/// its date is the same wherever the file is opened. Importing ignores it.
String exportBackup(AppState state, {DateTime? at}) =>
    const JsonEncoder.withIndent('  ')
        .convert({...state.toJson(), 'exportedAt': (at ?? DateTime.now()).toLocal().toIso8601String()});

String backupFileName(String today) => 'obol-backup-$today.json';

/// Accepts v1–v4 backups. Throws [InvalidBackupException] with a message fit
/// to show the user.
AppState importBackup(String text) {
  final Object? parsed;
  try {
    parsed = jsonDecode(text);
  } on FormatException {
    throw const InvalidBackupException('This file is not a valid backup (it is not JSON).');
  }
  if (parsed is! Map) {
    throw const InvalidBackupException('This file is not a valid backup (it must contain a JSON object).');
  }
  try {
    return migrateState(parsed);
  } catch (e) {
    throw InvalidBackupException(describeError(e));
  }
}
