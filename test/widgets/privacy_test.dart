import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_lock.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/desktop_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/format.dart';

import '../domain/overview_sample.dart';
import '../fake_auth.dart';

const sampleToday = '2026-11-10';

/// Four figures or a `KSh` amount; dates and day counts are neither.
final money = RegExp(r'KSh\s−?-?[\d]|\d,\d{3}|\d\.?\d*k\b');

AppStore sample({Prefs prefs = const Prefs()}) =>
    AppStore(store: MemoryStore(), clock: () => sampleToday, initial: overviewSample(), prefs: prefs);

Future<AppLock?> pump(
  WidgetTester tester,
  AppStore store, {
  FakeAuth? auth,
  Size size = const Size(390, 844),
  double textScale = 1,
  String? location,
  DesktopStore? desktop,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final lock = auth == null ? null : AppLock(auth: auth, prefs: () => store.prefs);
  await tester.pumpWidget(
    ObolApp(key: UniqueKey(), store: store, lock: lock, initialLocation: location, desktop: desktop),
  );
  await tester.pumpAndSettle();
  return lock;
}

/// Every word on screen or read out.
List<String> words(WidgetTester tester) => [
  for (final t in tester.widgetList<RichText>(find.byType(RichText))) t.text.toPlainText(),
  for (final s in tester.widgetList<Semantics>(find.byType(Semantics))) ?s.properties.label,
];

void expectNoMoney(WidgetTester tester, String where) {
  final shown = words(tester);
  expect(shown.where(money.hasMatch), isEmpty, reason: where);
}

void main() {
  tearDown(() => amountsHidden = false);

  testWidgets('the eye on Home hides every amount, and the choice is kept', (tester) async {
    final memory = MemoryStore();
    final store = AppStore(store: memory, clock: () => sampleToday, initial: overviewSample());
    await pump(tester, store);
    expect(words(tester).where(money.hasMatch), isNotEmpty);

    await tester.tap(find.byTooltip('Hide amounts'));
    await tester.pumpAndSettle();
    expectNoMoney(tester, 'home');
    expect(words(tester).where((w) => w.contains('hidden amount')), isNotEmpty);
    expect(loadPrefs(memory).hideAmounts, isTrue);

    await tester.tap(find.byTooltip('Show amounts'));
    await tester.pumpAndSettle();
    expect(words(tester).where(money.hasMatch), isNotEmpty);
  });

  for (final size in const [Size(390, 844), Size(1200, 900)]) {
    testWidgets('no screen shows money while hidden, ${size.width.round()} wide', (tester) async {
      for (final page in ['/home', '/activity', '/calendar', '/plan', '/settings', '/payday']) {
        final store = sample();
        await pump(tester, store, location: page, size: size);
        // Changed while the page is up, so it must redraw.
        await store.toggleAmounts();
        await tester.pumpAndSettle();
        expectNoMoney(tester, page);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('the breakdown is hidden too', (tester) async {
    await pump(tester, sample(prefs: const Prefs(hideAmounts: true)));
    await tester.tap(find.text('Breakdown'));
    await tester.pumpAndSettle();
    expect(find.text('Money until payday'), findsOneWidget);
    expectNoMoney(tester, 'breakdown');
  });

  testWidgets('the desktop overview hides its amounts from the menu', (tester) async {
    for (final page in ['', '/payday', '/spending', '/trends', '/cycles']) {
      final store = sample();
      await pump(
        tester,
        store,
        size: const Size(1400, 900),
        location: '/overview$page',
        desktop: DesktopStore.load(MemoryStore()),
      );
      expect(words(tester).where(money.hasMatch), isNotEmpty, reason: page);
      await tester.tap(find.text('Hide amounts'));
      await tester.pumpAndSettle();
      expectNoMoney(tester, 'overview$page');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('an amount being typed still shows, but not what it leaves', (tester) async {
    await pump(tester, sample(prefs: const Prefs(hideAmounts: true)), location: '/entry');
    for (final k in ['2', '5', '0']) {
      await tester.tap(find.bySemanticsLabel(k));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Save KSh 250'), findsOneWidget);
    expect(words(tester).where((w) => w.contains(hiddenAmount)), isNotEmpty);
  });

  testWidgets('locked: nothing is built, cancelling stays locked, unlocking opens it', (tester) async {
    final auth = FakeAuth()..next = AuthOutcome.cancelled;
    await pump(tester, sample(prefs: const Prefs(lock: true)), auth: auth);
    expect(auth.asked, 1);
    expect(find.text('Obol is locked'), findsOneWidget);
    expect(find.text('Safe to spend today', skipOffstage: false), findsNothing);

    auth.next = AuthOutcome.ok;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Obol is locked'), findsNothing);
    expect(find.text('Safe to spend today'), findsOneWidget);
  });

  testWidgets('coming back locks over the page, and keeps what was typed', (tester) async {
    final auth = FakeAuth();
    await pump(
      tester,
      sample(prefs: const Prefs(lock: true, lockAfter: LockAfter.now)),
      auth: auth,
      location: '/entry',
    );
    await tester.tap(find.bySemanticsLabel('7'));
    await tester.pumpAndSettle();
    expect(find.text('Save KSh 7'), findsOneWidget);

    auth.next = AuthOutcome.cancelled;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.text('Obol is locked'), findsOneWidget);
    expect(find.text('Save KSh 7'), findsNothing);
    expect(find.bySemanticsLabel('7'), findsNothing);

    auth.next = AuthOutcome.ok;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Save KSh 7'), findsOneWidget);
  });

  testWidgets('Settings turns the lock on, with its timing, and off', (tester) async {
    final auth = FakeAuth()..next = AuthOutcome.noScreenLock;
    final store = sample();
    await pump(tester, store, auth: auth, location: '/settings', size: const Size(390, 1600));
    await tester.tap(find.text('Lock Obol'));
    await tester.pumpAndSettle();
    expect(store.prefs.lock, isFalse);
    expect(find.textContaining('Set a screen lock'), findsOneWidget);

    auth.next = AuthOutcome.ok;
    await tester.tap(find.text('Lock Obol'));
    await tester.pumpAndSettle();
    expect(store.prefs.lock, isTrue);
    await tester.tap(find.text('After 5 minutes'));
    await tester.pumpAndSettle();
    expect(store.prefs.lockAfter, LockAfter.fiveMinutes);

    await tester.tap(find.text('Lock Obol'));
    await tester.pumpAndSettle();
    expect(store.prefs.lock, isFalse);
    expect(find.text('After 5 minutes'), findsNothing);
  });

  testWidgets('without a phone lock, as in browsers, only hiding is offered', (tester) async {
    await pump(tester, sample(), location: '/settings', size: const Size(390, 1600));
    expect(find.text('Lock Obol'), findsNothing);
    expect(find.text('Hide amounts'), findsOneWidget);
  });

  testWidgets('the lock screen and settings fit 200% text on a small phone', (tester) async {
    final auth = FakeAuth()..next = AuthOutcome.tooManyTries;
    const small = Size(360, 640);
    await pump(
      tester,
      sample(prefs: const Prefs(lock: true)),
      auth: auth,
      size: small,
      textScale: 2,
    );
    expect(find.textContaining('Too many tries'), findsOneWidget);
    expect(tester.takeException(), isNull);
    auth.next = AuthOutcome.ok;
    await pump(
      tester,
      sample(prefs: const Prefs(lock: true, hideAmounts: true)),
      auth: auth,
      size: small,
      textScale: 2,
      location: '/settings',
    );
    await tester.scrollUntilVisible(
      find.text('Hide amounts'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
