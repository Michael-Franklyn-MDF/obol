import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/backup.dart';
import 'package:obol/data/backup_io.dart';
import 'package:obol/data/desktop_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/features/entry/entry_screen.dart';

import 'flows_test.dart' show newStore, today;

const laptop = Size(1280, 720);
const phone = Size(390, 844);

PickedFile backupFile({DateTime? at}) =>
    (name: 'obol-backup.json', text: exportBackup(newStore().state, at: at ?? DateTime(2026, 11, 10, 8, 40)));

void main() {
  late MemoryStore kv;
  late DesktopStore desktop;
  PickedFile? picked;

  setUp(() {
    kv = MemoryStore();
    picked = backupFile();
    desktop = DesktopStore(kv, pickFile: () async => picked);
  });

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
  }

  Future<AppStore> pump(
    WidgetTester tester, {
    AppStore? store,
    Size size = laptop,
    String? location,
    String clock = today,
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = store ?? AppStore(store: kv, clock: () => clock);
    await tester.pumpWidget(ObolApp(store: app, desktop: desktop, initialLocation: location));
    await tester.pumpAndSettle();
    return app;
  }

  final first = find.text('Open your phone’s backup');

  testWidgets('explains how to get a backup, then opens it without touching the app’s data', (tester) async {
    final app = await pump(tester);
    expect(first, findsOneWidget);
    picked = null; // Cancelling changes nothing.
    await tester.tap(find.text('Open backup'));
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);

    picked = backupFile();
    await tester.tap(find.text('Open backup'));
    await tester.pumpAndSettle();
    expect(find.text('A new pay cycle starts today.'), findsOneWidget);
    expect(find.text('Phone backup from today, 08:40'), findsOneWidget);
    expect(app.state.hasAnyData, isFalse);
    expect(kv.values.containsKey(storageKey), isFalse);
  });

  testWidgets('a bad file says why and keeps what is open', (tester) async {
    await desktop.open(backupFile());
    await pump(tester);
    picked = (name: 'photo.json', text: 'nope');
    await tester.tap(find.text('Open a newer backup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not a valid backup'), findsOneWidget);
    expect(find.textContaining('Phone backup from today'), findsOneWidget);
  });

  testWidgets('figures stay as of the backup, with a reminder once payday has passed', (tester) async {
    await desktop.open(backupFile());
    await pump(tester, clock: '2026-11-27');
    expect(find.text('Phone backup from Tue 10 Nov, 08:40'), findsOneWidget);
    expect(find.text('A new pay cycle starts today.'), findsOneWidget);
    expect(find.textContaining('You’ve been paid since then'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, clock: '2026-11-28');
    expect(find.textContaining('You’ve been paid since then'), findsOneWidget);
  });

  testWidgets('removing a backup asks first', (tester) async {
    await desktop.open(backupFile());
    await pump(tester);
    await tester.tap(find.text('Remove from this computer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(desktop.backup, isNotNull);

    await tester.tap(find.text('Remove from this computer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);
    expect(kv.values, isEmpty);
  });

  testWidgets('data already in the browser shows, and a backup takes its place until removed', (
    tester,
  ) async {
    await pump(tester, store: newStore());
    expect(find.text('Data in this browser'), findsOneWidget);
    await tester.tap(find.text('Open a phone backup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phone backup from'), findsOneWidget);
    await desktop.close();
    await tester.pumpAndSettle();
    expect(find.text('Data in this browser'), findsOneWidget);
  });

  testWidgets('the full app is one click away, and so is the way back', (tester) async {
    await pump(tester, store: newStore());
    await tester.tap(find.text('Open the full app'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    await tester.tap(find.text('Desktop overview'));
    await tester.pumpAndSettle();
    expect(find.text('Data in this browser'), findsOneWidget);
  });

  testWidgets('setting up on the computer, and changing your mind', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Use Obol on this computer instead'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Just look at my phone’s backup'));
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);
  });

  testWidgets('follows the window size, but never interrupts an entry', (tester) async {
    await pump(tester, store: newStore(), size: phone);
    expect(find.text('Data in this browser'), findsNothing);
    await resize(tester, laptop);
    expect(find.text('Data in this browser'), findsOneWidget);
    await resize(tester, const Size(900, 412)); // A phone on its side.
    expect(find.text('Data in this browser'), findsNothing);
    await resize(tester, phone);
    expect(find.text('Data in this browser'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Add expense'));
    await tester.pumpAndSettle();
    await resize(tester, laptop);
    expect(find.byType(EntryScreen), findsOneWidget);
    // It waits until the entry is closed.
    Navigator.of(tester.element(find.byType(EntryScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Data in this browser'), findsOneWidget);
  });

  testWidgets('waits for an open sheet or dialog', (tester) async {
    await pump(tester, store: newStore(), size: phone, location: '/plan');
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    await resize(tester, laptop);
    expect(find.text('Data in this browser'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Data in this browser'), findsOneWidget);
  });

  testWidgets('installed apps never show it', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = laptop;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ObolApp(store: newStore()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    expect(find.text('Desktop overview'), findsNothing);
  });

  for (final (size, scale) in [
    (const Size(840, 480), 1.0),
    (const Size(840, 480), 2.0),
    (const Size(1920, 1080), 1.0),
  ]) {
    testWidgets('no overflow at $size, text ×$scale', (tester) async {
      await pump(tester, size: size, textScale: scale);
      expect(first, findsOneWidget);
      await desktop.open(backupFile());
      await tester.pumpAndSettle();
      expect(find.text('A new pay cycle starts today.'), findsOneWidget);
    });
  }
}
