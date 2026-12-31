import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/backup.dart';
import 'package:obol/data/desktop_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

final state = configureCycle(
  const AppState(),
  const CycleSetup(
    nextPayday: '2026-11-28',
    frequency: Frequency.monthly,
    expectedIncome: 60000,
    balance: 40000,
    reserveBills: true,
  ),
  '2026-11-10',
);
final text = exportBackup(state, at: DateTime(2026, 11, 12, 8, 5));
final undated = jsonEncode(state.toJson());

void main() {
  test('a backup is as of the day and time it was made', () {
    final b = readBackup(text, name: 'obol-backup-2026-11-30.json');
    expect((b.asOf, b.time), ('2026-11-12', '08:05'));
  });

  test('older backups use the file name, then the newest entry', () {
    String asOf(String name, [AppState? s]) => readBackup(jsonEncode((s ?? state).toJson()), name: name).asOf;
    expect(asOf('obol-backup-2026-11-15 (1).json'), '2026-11-15');
    expect(asOf('obol-backup-2026-13-40.json'), '2026-11-10');
    final spent = state.copyWith(
      dailySpend: const [DailySpend(id: 'a', amount: 1, category: 'cat-food', date: '2026-11-14')],
    );
    expect(asOf('renamed.json', spent), '2026-11-14');
    expect(readBackup(undated).time, isNull);
  });

  test('opening one keeps it apart from the app’s data, and it is back after a reload', () async {
    final kv = MemoryStore({storageKey: 'mine'});
    final desktop = DesktopStore.load(kv);
    expect(desktop.backup, isNull);
    expect(await desktop.open((name: 'x.json', text: text)), isTrue);
    expect(kv.values[storageKey], 'mine');
    expect(kv.values.keys, unorderedEquals([storageKey, desktopViewKey]));

    final reloaded = DesktopStore.load(kv);
    expect(reloaded.backup!.asOf, '2026-11-12');
    expect(reloaded.backup!.state.toJson(), state.toJson());
    expect(await reloaded.close(), isTrue);
    expect(kv.values, {storageKey: 'mine'});
    expect(reloaded.backup, isNull);
  });

  test('a bad file says why and leaves the open backup alone', () async {
    final kv = MemoryStore();
    final desktop = DesktopStore(kv);
    await desktop.open((name: 'x.json', text: text));
    final saved = kv.values[desktopViewKey];
    for (final (bad, reason) in [
      ('nope', 'not a valid backup'),
      ('[]', 'not a valid backup'),
      ('{"schemaVersion":9}', 'Unsupported'),
      ('{"income":5}', 'no pay cycle'),
    ]) {
      await expectLater(
        desktop.open((name: 'x.json', text: bad)),
        throwsA(isA<InvalidBackupException>().having((e) => e.message, 'message', contains(reason))),
      );
    }
    expect(desktop.backup!.asOf, '2026-11-12');
    expect(kv.values[desktopViewKey], saved);
  });

  test('without room it still opens, and an older backup does not come back', () async {
    final kv = MemoryStore();
    final desktop = DesktopStore(kv);
    await desktop.open((name: 'x.json', text: text));
    kv.failWrites = true;
    expect(await desktop.open((name: 'obol-backup-2026-11-20.json', text: undated)), isFalse);
    expect(desktop.backup!.asOf, '2026-11-20');
    expect(DesktopStore.load(kv).backup, isNull);
  });

  test('a damaged saved copy is ignored, and the choice of app is remembered', () async {
    for (final bad in ['nope', '[]', '{}', '{"name":"a","text":"nope"}']) {
      final desktop = DesktopStore.load(MemoryStore({desktopViewKey: bad, desktopAppKey: 'true'}));
      expect((desktop.backup, desktop.usesApp), (null, true));
    }
    final kv = MemoryStore();
    await DesktopStore(kv).showApp(true);
    expect(DesktopStore.load(kv).usesApp, isTrue);
    await DesktopStore.load(kv).showApp(false);
    expect(DesktopStore.load(kv).usesApp, isFalse);
  });
}
