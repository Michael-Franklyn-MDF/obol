import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';
import 'package:obol/ui/motion.dart';
import 'package:obol/ui/widgets/common.dart';
import 'package:obol/ui/widgets/obol_mark.dart';

const today = '2026-11-10';

AppStore newStore({bool withCycle = true, int spends = 0}) {
  final store = AppStore(store: MemoryStore(), clock: () => today)
    ..savePlanItem(
      const RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
    );
  if (withCycle) {
    store.saveCycle(
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: 87300,
        reserveBills: true,
      ),
    );
    for (var i = 0; i < spends; i++) {
      store.saveSpend(amount: 10, category: 'cat-food', date: today, note: 'Snack $i');
    }
  }
  return store;
}

Future<void> pumpApp(
  WidgetTester tester,
  AppStore store, {
  String? location,
  bool splash = false,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ObolApp(store: store, initialLocation: location, splash: splash));
}

void reduceMotion(WidgetTester tester, {bool screenReader = false}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
    disableAnimations: !screenReader,
    accessibleNavigation: screenReader,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

final dock = find.byKey(const ValueKey('dock'));
final splashMark = find.byWidgetPredicate((w) => w is ObolMark && w.progress != null);

void main() {
  group('dock', () {
    testWidgets('shrinks scrolling down and returns scrolling up', (tester) async {
      await pumpApp(tester, newStore(spends: 20), location: '/activity');
      await tester.pumpAndSettle();
      final full = tester.getSize(dock);

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getSize(dock).width, lessThan(60));
      expect(tester.getSize(dock).width, greaterThanOrEqualTo(48));

      await tester.drag(find.byType(ListView), const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(tester.getSize(dock), full);
    });

    testWidgets('tapping it while small brings the tabs back without leaving', (tester) async {
      await pumpApp(tester, newStore(spends: 20), location: '/activity');
      await tester.pumpAndSettle();
      final full = tester.getSize(dock);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(dock);
      await tester.pumpAndSettle();
      expect(tester.getSize(dock), full);
      await tester.tap(find.bySemanticsLabel('Plan'));
      await tester.pumpAndSettle();
      expect(find.text('Next payday Sat 28 Nov'), findsOneWidget);
    });

    testWidgets('stays whole at the end of a page that bounces', (tester) async {
      await pumpApp(tester, newStore(spends: 20), location: '/activity');
      await tester.pumpAndSettle();
      await tester.fling(find.byType(ListView), const Offset(0, -600), 4000);
      await tester.pumpAndSettle();
      // Still small: hitting the end is not scrolling up.
      expect(tester.getSize(dock).width, lessThan(60));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('comes back when the page no longer scrolls', (tester) async {
      final store = newStore(spends: 20);
      await pumpApp(tester, store, location: '/activity');
      await tester.pumpAndSettle();
      final full = tester.getSize(dock);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      for (final x in store.state.dailySpend.toList()) {
        store.deleteSpend(x.id);
      }
      await tester.pumpAndSettle();
      expect(tester.getSize(dock), full);
    });

    testWidgets('keeps its size for screen readers', (tester) async {
      reduceMotion(tester, screenReader: true);
      await pumpApp(tester, newStore(spends: 20), location: '/activity');
      await tester.pumpAndSettle();
      final full = tester.getSize(dock);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getSize(dock), full);
    });
  });

  group('splash', () {
    testWidgets('turns into the first number', (tester) async {
      await pumpApp(tester, newStore(), splash: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(splashMark, findsOneWidget);
      final name = tester.widget<RichText>(
        find.descendant(of: find.text('Obol').last, matching: find.byType(RichText)),
      );
      expect(name.text.style?.decoration, isNot(TextDecoration.underline));
      await tester.pumpAndSettle();
      expect(splashMark, findsNothing);
      expect(find.text('2,350'), findsWidgets);
    });

    testWidgets('a tap skips it', (tester) async {
      await pumpApp(tester, newStore(), splash: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(200, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(splashMark, findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Safe to spend today'), findsOneWidget);
    });

    testWidgets('clears on the welcome screen too', (tester) async {
      await pumpApp(tester, newStore(withCycle: false), splash: true);
      await tester.pumpAndSettle();
      expect(splashMark, findsNothing);
      expect(find.text('Get started'), findsOneWidget);
    });

    testWidgets('is not shown with reduced motion', (tester) async {
      reduceMotion(tester);
      await pumpApp(tester, newStore(), splash: true);
      await tester.pump();
      expect(splashMark, findsNothing);
      expect(find.text('2,350'), findsWidgets);
    });
  });

  group('sheets', () {
    testWidgets('open from the card and close on a drag down', (tester) async {
      await pumpApp(tester, newStore());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Safe to spend today'));
      // Part way: nothing may throw while the surface is between shapes.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      final title = find.text('How today’s amount is worked out');
      expect(title, findsOneWidget);
      await tester.drag(title, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      await tester.fling(title, const Offset(0, 300), 1500);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });

    testWidgets('close on a tap outside', (tester) async {
      await pumpApp(tester, newStore());
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rent'));
      await tester.pumpAndSettle();
      expect(find.text('Mark as paid'), findsOneWidget);
      await tester.tapAt(const Offset(195, 30));
      await tester.pumpAndSettle();
      expect(find.text('Mark as paid'), findsNothing);
    });

    testWidgets('open without a tap, as a screen reader does', (tester) async {
      await pumpApp(tester, newStore());
      await tester.pumpAndSettle();
      tester.widget<InkWell>(find.byKey(const ValueKey('safe-to-spend'))).onTap!();
      await tester.pumpAndSettle();
      expect(find.text('How today’s amount is worked out'), findsOneWidget);
    });
  });

  testWidgets('a tile opens its sheet from itself, not from its panel', (tester) async {
    await pumpApp(tester, newStore());
    await tester.pumpAndSettle();
    final label = find.textContaining('Free until');
    final source = find.ancestor(of: label, matching: find.byType(TapSource)).first;
    expect(
      tester.getSize(source),
      tester.getSize(find.ancestor(of: label, matching: find.byType(InkWell)).first),
    );
  });

  for (final wait in [120, 1000]) {
    testWidgets('a page can be closed $wait ms after opening', (tester) async {
      await pumpApp(tester, newStore());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dock-add')));
      await tester.pump();
      await tester.pump(Duration(milliseconds: wait));
      await tester.binding.handlePopRoute();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text('Safe to spend today'), findsOneWidget);
    });
  }

  testWidgets('saving still shows a tick with reduced motion', (tester) async {
    reduceMotion(tester);
    final store = newStore();
    await pumpApp(tester, store, location: '/entry');
    await tester.tap(find.bySemanticsLabel('7'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('KSh 7'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Safe to spend today'), findsOneWidget);
  });

  testWidgets('taps count while a page is still growing', (tester) async {
    await pumpApp(tester, newStore());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dock-add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.bySemanticsLabel('7'));
    await tester.pumpAndSettle();
    expect(find.text('KSh 7'), findsOneWidget);
  });

  testWidgets('the safe amount counts to its new value', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.pumpAndSettle();
    store.saveSpend(amount: 1200, category: 'cat-food', date: today, note: '');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final shown = tester.widget<MoneyText>(
      find.descendant(of: find.byType(CountingMoney), matching: find.byType(MoneyText)),
    );
    expect(shown.amount, inExclusiveRange(1150, 2350));
    await tester.pumpAndSettle();
    expect(find.text('1,150'), findsWidgets);
  });

  testWidgets('on iOS a swipe from the left edge goes back', (tester) async {
    await pumpApp(tester, newStore());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Safe to spend today'), findsNothing);
    await tester.dragFrom(const Offset(5, 400), const Offset(200, 0), kind: PointerDeviceKind.touch);
    await tester.pumpAndSettle();
    expect(find.text('Safe to spend today'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
