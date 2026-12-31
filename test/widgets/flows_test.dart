import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';
import 'package:obol/features/entry/keypad.dart';
import 'package:obol/ui/theme/app_theme.dart';
import 'package:obol/ui/theme/tokens.dart';
import 'package:obol/ui/widgets/common.dart';
import 'package:obol/ui/widgets/fields.dart';
import 'package:obol/ui/widgets/tick_arc.dart';

const today = '2026-11-10';
final prompt = find.text('Add a starting balance to see your progress');

AppStore newStore({bool withCycle = true}) {
  final store = AppStore(store: MemoryStore(), clock: () => today);
  store.savePlanItem(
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
  }
  return store;
}

Future<void> pumpApp(
  WidgetTester tester,
  AppStore store, {
  Size size = const Size(390, 844),
  double textScale = 1,
  String? location,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(ObolApp(store: store, initialLocation: location));
  await tester.pumpAndSettle();
}

Future<void> tapKeys(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tester.tap(find.bySemanticsLabel(k == '.' ? 'Decimal point' : k));
    await tester.pump();
  }
}

void main() {
  testWidgets('a new user sees the welcome screen', (tester) async {
    await pumpApp(tester, AppStore(store: MemoryStore(), clock: () => today));
    expect(find.text('Know what’s safe to spend today'), findsOneWidget);
    expect(find.text('Restore a backup'), findsOneWidget);
  });

  testWidgets('onboarding sets up a cycle and shows the first number', (tester) async {
    final store = AppStore(
      store: MemoryStore(),
      clock: () => today,
      initial: newStore(withCycle: false).state,
    );
    await pumpApp(tester, store);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // Step 1: payday via the date picker.
    await tester.tap(find.bySemanticsLabel(RegExp('^Next payday')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '60000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 2: balance.
    await tester.enterText(find.byType(TextField).first, '87300');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 3: bills (rent already in the plan).
    expect(find.text('Rent'), findsWidgets);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 4: preview.
    expect(find.text('KSh 2,350'), findsWidgets);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 5: privacy, both off unless chosen.
    expect(store.prefs.hideAmounts, isFalse);
    await tester.tap(find.text('Start using Obol'));
    await tester.pumpAndSettle();
    expect(store.state.cycle?.nextPayday, '2026-11-28');
    expect(find.text('Safe to spend today'), findsOneWidget);
  });

  testWidgets('home shows the allowance and adding an expense updates it', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    expect(find.text('2,350'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('dock-add')));
    await tester.pumpAndSettle();
    await tapKeys(tester, '1200');
    expect(find.text('Leaves KSh 1,150 safe today'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save KSh 1,200'));
    await tester.pumpAndSettle();

    expect(store.state.dailySpend.single.amount, 1200);
    expect(find.text('1,150'), findsWidgets);
    // The button says so itself, so there is no message at the bottom.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('saving shows a tick, saves once and then leaves', (tester) async {
    final semantics = tester.ensureSemantics();
    final store = newStore();
    await pumpApp(tester, store);
    await tester.tap(find.byKey(const ValueKey('dock-add')));
    await tester.pumpAndSettle();
    await tapKeys(tester, '1200');
    final button = find.widgetWithText(FilledButton, 'Save KSh 1,200');
    final place = tester.getCenter(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Saved at once; the preview does not count it twice.
    expect(store.state.dailySpend.single.amount, 1200);
    expect(find.text('KSh 1,150 safe today'), findsOneWidget);
    expect(find.bySemanticsLabel('Expense added'), findsOneWidget);
    await tester.tapAt(place);
    await tester.tap(find.bySemanticsLabel('7'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(store.state.dailySpend.single.amount, 1200);
    expect(store.draft, isNull);
    expect(find.text('Safe to spend today'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('leaving while the tick shows does not leave twice', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/settings');
    await tester.tap(find.text('Pay cycle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Pay cycle'), findsOneWidget);
    expect(find.text('Next payday'), findsNothing);
  });

  testWidgets('saving the pay cycle shows a tick, not a message', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, newStore(), location: '/settings');
    await tester.tap(find.text('Pay cycle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    expect(find.bySemanticsLabel('Pay cycle updated'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Next payday'), findsNothing);
    semantics.dispose();
  });

  for (final location in ['/activity', '/calendar', '/home']) {
    testWidgets('$location: an expense opens to read, not on the keypad', (tester) async {
      final store = newStore()..saveSpend(amount: 350, category: 'cat-food', date: today, note: 'Lunch');
      await pumpApp(tester, store, location: location);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lunch'));
      await tester.pumpAndSettle();
      expect(find.text('Category'), findsOneWidget);
      expect(find.byType(AmountKeypad), findsNothing);
      await tester.tap(find.text('Delete expense'));
      await tester.pumpAndSettle();
      expect(store.state.dailySpend, isEmpty);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(store.state.dailySpend.single.note, 'Lunch');
    });
  }

  testWidgets('an expense can still be edited from its details', (tester) async {
    final store = newStore()..saveSpend(amount: 350, category: 'cat-food', date: today, note: 'Lunch');
    await pumpApp(tester, store, location: '/activity');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit expense'));
    await tester.pumpAndSettle();
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('home says so in words when over today’s amount', (tester) async {
    final store = newStore()..saveSpend(amount: 3000, category: 'cat-food', date: today);
    await pumpApp(tester, store);
    expect(find.text('Over today’s amount'), findsOneWidget);
    expect(find.text('650'), findsOneWidget);
    expect(find.text('past KSh 2,350'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Safe to spend today, KSh -650')), findsOneWidget);
  });

  testWidgets('a very long amount does not shrink the words around it', (tester) async {
    double height(String text) => tester.getRect(find.text(text)).height;
    final store = newStore();
    await pumpApp(tester, store);
    final before = height('of KSh 2,350');
    store.saveSpend(amount: 1234567.5, category: 'cat-food', date: today);
    await tester.pumpAndSettle();
    expect(height('past KSh 2,350'), closeTo(before, 2));
  });

  testWidgets('home records income and opens the breakdown', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.tap(find.text('Breakdown'));
    await tester.pumpAndSettle();
    expect(find.text('How today’s amount is worked out'), findsOneWidget);
    await tester.tapAt(const Offset(195, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Record income'));
    await tester.pumpAndSettle();
    await tapKeys(tester, '5000');
    await tester.tap(find.widgetWithText(FilledButton, 'Record income'));
    await tester.pumpAndSettle();
    expect(store.state.cycle!.received.single.amount, 5000);
  });

  testWidgets('the gauge previews what an expense leaves', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/entry');
    await tapKeys(tester, '1175');
    await tester.pumpAndSettle();
    final arc = tester.widget<TickArc>(find.byType(TickArc));
    final a = store.allowanceToday;
    expect(arc.value, closeTo(a.safe / a.daily, 0.001));
    expect(arc.after, closeTo((a.safe - 1175) / a.daily, 0.001));
  });

  testWidgets('editing an expense from another day', (tester) async {
    final store = newStore()..saveSpend(amount: 100, category: 'cat-food', date: '2026-11-08', note: 'Old');
    final id = store.state.dailySpend.single.id;
    await pumpApp(tester, store, location: '/entry?id=$id');
    expect(find.text('Edit expense'), findsOneWidget);
    // Another day: no gauge about today.
    expect(find.byType(TickArc), findsNothing);
    await tester.ensureVisible(find.text('Transport'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport'));
    await tester.pump();
    await tapKeys(tester, '5');
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(store.state.dailySpend.single.amount, 1005);
    expect(store.state.dailySpend.single.category, 'cat-transport');
  });

  testWidgets('deleting an expense', (tester) async {
    final store = newStore()..saveSpend(amount: 100, category: 'cat-food', date: today);
    await pumpApp(tester, store, location: '/entry?id=${store.state.dailySpend.single.id}');
    await tester.tap(find.byTooltip('Delete expense'));
    await tester.pumpAndSettle();
    expect(store.state.dailySpend, isEmpty);
  });

  testWidgets('keypad sums: 500 + 2 × 350', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/entry');
    await tapKeys(tester, '500');
    await tester.tap(find.bySemanticsLabel('Plus'));
    await tapKeys(tester, '2');
    await tester.tap(find.bySemanticsLabel('Times'));
    await tapKeys(tester, '350');
    await tester.pump();
    expect(find.text('KSh 1,200'), findsOneWidget);
  });

  testWidgets('an unsaved expense draft survives leaving the screen', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.tap(find.byKey(const ValueKey('dock-add')));
    await tester.pumpAndSettle();
    await tapKeys(tester, '75');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dock-add')));
    await tester.pumpAndSettle();
    expect(find.text('KSh 75'), findsOneWidget);
    expect(find.text('Clear draft'), findsOneWidget);
  });

  testWidgets('the expense screen fits a 360×640 phone', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(360, 640), location: '/entry');
    final button = tester.getRect(find.widgetWithText(FilledButton, 'Add expense'));
    expect(button.bottom, lessThanOrEqualTo(640));
    expect(tester.getRect(find.bySemanticsLabel('0')).top, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('marking a bill paid releases its reservation', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(store.allowanceToday.reserved, 0);
    expect(store.allowanceToday.balance, 42300);
    expect(find.text('Mark as paid'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('calendar shows due bills on their day', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/calendar');
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Friday 20 November')));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsOneWidget);
  });

  testWidgets('calendar: mark a bill paid from its day, and take it back', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/calendar');
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Friday 20 November, bill due')));
    await tester.pumpAndSettle();
    expect(find.text('KSh 45,000 due'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Mark Rent as paid'));
    await tester.pumpAndSettle();
    expect(store.allowanceToday.reserved, 0);
    await tester.tap(find.bySemanticsLabel('Rent is paid. Mark as not paid'));
    await tester.pumpAndSettle();
    expect(store.allowanceToday.reserved, 45000);
  });

  testWidgets('calendar: a paid bill can be marked as not paid', (tester) async {
    final store = newStore();
    store.markPaid(store.allowanceToday.bills.single);
    await pumpApp(tester, store, location: '/calendar');
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Friday 20 November, bills paid')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Rent is paid. Mark as not paid'));
    await tester.pumpAndSettle();
    expect(store.allowanceToday.reserved, 45000);
  });

  testWidgets('calendar: change month and come back to today', (tester) async {
    await pumpApp(tester, newStore(), location: '/calendar');
    expect(find.bySemanticsLabel('Go to today'), findsNothing);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    // Next month's rent is not part of this pay cycle, so no quick button.
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Sunday 20 December')));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Mark paid'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Go to today'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('activity: the last seven days are read out one by one', (tester) async {
    final store = newStore()
      ..saveSpend(amount: 300, category: 'cat-food', date: today)
      ..saveSpend(amount: 200, category: 'cat-food', date: '2026-11-08');
    await pumpApp(tester, store, location: '/activity');
    expect(find.bySemanticsLabel('Today, KSh 300 spent'), findsOneWidget);
    expect(find.bySemanticsLabel('Sunday 8 November, KSh 200 spent'), findsOneWidget);
    expect(find.bySemanticsLabel('Monday 9 November, KSh 0 spent'), findsOneWidget);
    expect(find.text('KSh 500', findRichText: true), findsOneWidget);
  });

  testWidgets('plan: choose a day to see what its bill leaves', (tester) async {
    await pumpApp(tester, newStore(), location: '/plan');
    expect(find.text('Rent, KSh 45,000'), findsOneWidget);
    expect(find.text('leaves KSh 42,300'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Payday, Sat 28 Nov')));
    await tester.pumpAndSettle();
    expect(find.text('KSh 42,300 after bills'), findsOneWidget);
  });

  testWidgets('plan: says how short the money is', (tester) async {
    final store = newStore()
      ..savePlanItem(const OneOffCost(id: 'x', name: 'Laptop', amount: 50000, date: '2026-11-25'));
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.bySemanticsLabel(RegExp('^Wednesday 25 November, Laptop')));
    await tester.pumpAndSettle();
    expect(find.text('short by KSh 7,700'), findsOneWidget);
  });

  testWidgets('plan: add a debt', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.textContaining('Debts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add debt repayment'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Car loan');
    await tester.enterText(fields.at(1), '8000');
    await tester.ensureVisible(find.text('Add to plan'));
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    expect(store.state.debts.single.name, 'Car loan');
    expect(store.state.debts.single.amount, 8000);
  });

  testWidgets('plan: debts show when you will be debt-free', (tester) async {
    final store = newStore()
      ..savePlanItem(
        const Debt(
          id: 'a',
          name: 'Car loan',
          amount: 8000,
          dayOfMonth: DayOfMonth.day(5),
          endDate: '2027-02-05',
        ),
      )
      ..savePlanItem(
        const Debt(
          id: 'b',
          name: 'HELB',
          amount: 5000,
          dayOfMonth: DayOfMonth.day(20),
          endDate: '2028-06-20',
        ),
      );
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.textContaining('Debts'));
    await tester.pumpAndSettle();
    expect(find.text('Debt-free by'), findsOneWidget);
    expect(find.text('June 2028'), findsOneWidget);
    expect(find.text('Car loan cleared in Feb 2027'), findsOneWidget);
    // Car loan: 5 Dec, Jan, Feb (3 × 8,000).
    expect(find.text('KSh 24,000 left'), findsOneWidget);
  });

  testWidgets('plan: debts with a starting balance show real progress', (tester) async {
    final store = newStore()
      ..savePlanItem(
        const Debt(
          id: 'a',
          name: 'Car loan',
          amount: 8000,
          dayOfMonth: DayOfMonth.day(5),
          endDate: '2027-02-05',
          startingBalance: 96000,
        ),
      )
      ..savePlanItem(
        const Debt(
          id: 'b',
          name: 'HELB',
          amount: 5000,
          dayOfMonth: DayOfMonth.day(20),
          endDate: '2028-06-20',
        ),
      );
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.textContaining('Debts'));
    await tester.pumpAndSettle();
    // Car loan: 3 × 8,000 left of 96,000, so 72,000 (75%) paid.
    expect(find.text('KSh 24,000 left'), findsOneWidget);
    expect(find.text('75% paid off · KSh 72,000 of KSh 96,000'), findsOneWidget);
    expect(find.text('75% paid off · KSh 72,000 of KSh 96,000 on 1 of 2 debts'), findsOneWidget);
    // HELB has no starting balance yet, so its card asks for one.
    await tester.dragUntilVisible(prompt, find.byType(ListView), const Offset(0, -200));
    expect(prompt, findsOneWidget);
  });

  testWidgets('plan: add a starting balance to an existing debt', (tester) async {
    final store = newStore()
      ..savePlanItem(
        const Debt(
          id: 'a',
          name: 'Car loan',
          amount: 8000,
          dayOfMonth: DayOfMonth.day(5),
          endDate: '2027-02-05',
        ),
      );
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.textContaining('Debts'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(prompt, find.byType(ListView), const Offset(0, -200));
    expect(prompt, findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    // The whole card opens the debt; tap its name, clear of the dock.
    await tester.tap(find.text('Car loan'));
    await tester.pumpAndSettle();
    final start = find.descendant(
      of: find.ancestor(of: find.text('Starting balance (optional)'), matching: find.byType(FieldLabel)),
      matching: find.byType(TextField),
    );
    final save = find.text('Save changes');

    await tester.enterText(start, '0');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero, or leave it blank.'), findsOneWidget);
    expect(store.state.debts.single.startingBalance, isNull);

    await tester.enterText(start, '96000');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(store.state.debts.single.startingBalance, 96000);
    expect(store.state.debts.single.endDate, '2027-02-05');
    // Shown on the debt-free card and on the debt's own card.
    expect(find.text('75% paid off · KSh 72,000 of KSh 96,000'), findsNWidgets(2));
    expect(prompt, findsNothing);
  });

  testWidgets('activity is a tab in the dock', (tester) async {
    await pumpApp(tester, newStore());
    await tester.tap(find.bySemanticsLabel('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('No activity yet'), findsOneWidget);
    expect(find.bySemanticsLabel('Main navigation'), findsOneWidget);
  });

  testWidgets('plan item validation explains what is missing', (tester) async {
    await pumpApp(tester, newStore(), location: '/plan');
    await tester.tap(find.text('Add recurring expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    expect(find.text('Add a name.'), findsOneWidget);
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);
  });

  testWidgets('settings: choose dark theme', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/settings');
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(store.prefs.theme, ThemePreference.dark);
  });

  testWidgets('payday: confirm income to start the next cycle', (tester) async {
    final store = AppStore(store: MemoryStore(), clock: () => '2026-11-28', initial: newStore().state);
    await pumpApp(tester, store);
    expect(find.text('It’s payday'), findsOneWidget);
    await tester.tap(find.text('Start next cycle'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Start next cycle'));
    await tester.pumpAndSettle();
    expect(store.state.cycle!.nextPayday, '2026-12-28');
    expect(store.allowanceToday.balance, 147300);
    expect(store.state.finishedCycles, hasLength(1));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.state.cycle!.nextPayday, '2026-11-28');
    expect(store.state.finishedCycles, isEmpty);
  });

  testWidgets('payday: the new total follows what is typed', (tester) async {
    final store = AppStore(store: MemoryStore(), clock: () => '2026-11-28', initial: newStore().state);
    await pumpApp(tester, store, location: '/payday');
    expect(find.text('KSh 147,300', findRichText: true), findsOneWidget);
    await tester.enterText(find.byType(TextField), '50000');
    await tester.pumpAndSettle();
    expect(find.text('KSh 137,300', findRichText: true), findsOneWidget);
    expect(find.textContaining('1 unpaid bill (KSh 45,000)'), findsOneWidget);
  });

  testWidgets('setup: Back returns to the step before, with its answers', (tester) async {
    await pumpApp(tester, newStore(withCycle: false), location: '/setup');
    await tester.tap(find.bySemanticsLabel(RegExp('^Next payday')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '60000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 5'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('When do you get paid next?'), findsOneWidget);
    expect(find.textContaining('Saturday 28 November'), findsOneWidget);
  });

  testWidgets('settings pages go back with the round button', (tester) async {
    await pumpApp(tester, newStore(), location: '/settings');
    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    expect(find.text('Deleting a category moves its expenses to Other.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets('the plan switch says which list is showing', (tester) async {
    await pumpApp(tester, newStore(), location: '/plan');
    expect(
      tester.getSemantics(find.bySemanticsLabel('Recurring 1')),
      isSemantics(isButton: true, isSelected: true, isInMutuallyExclusiveGroup: true),
    );
    expect(tester.getSemantics(find.bySemanticsLabel('Debts 0')), isSemantics(isSelected: false));
  });

  for (final (name, location) in [
    ('home', '/home'),
    ('entry', '/entry'),
    ('calendar', '/calendar'),
    ('plan', '/plan'),
    ('settings', '/settings'),
    ('cycle', '/settings/cycle'),
    ('categories', '/settings/categories'),
    ('data', '/settings/data'),
    ('help', '/settings/help'),
    ('privacy', '/settings/legal/privacy'),
    ('payday', '/payday'),
    ('activity', '/activity'),
  ]) {
    testWidgets('$name has no overflow at 200% text on a small phone', (tester) async {
      await pumpApp(tester, newStore(), size: const Size(360, 640), textScale: 2, location: location);
      expect(tester.takeException(), isNull);
    });
  }

  for (final location in ['/welcome', '/setup']) {
    testWidgets('$location has no overflow at 200% text on a small phone', (tester) async {
      await pumpApp(
        tester,
        newStore(withCycle: false),
        size: const Size(360, 640),
        textScale: 2,
        location: location,
      );
      expect(tester.takeException(), isNull);
    });

    for (final size in [const Size(840, 600), const Size(1440, 900)]) {
      testWidgets('$location fits a ${size.width.toInt()} px wide screen', (tester) async {
        await pumpApp(tester, newStore(withCycle: false), size: size, location: location);
        expect(tester.takeException(), isNull);
        // The navy brand panel is there.
        expect(find.text('Obol'), findsOneWidget);
      });
    }
  }

  testWidgets('wide screens use a sidebar and toolbar', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    expect(find.byKey(const ValueKey('toolbar')), findsOneWidget);
    expect(find.text('Record income'), findsWidgets);
    expect(find.text('Add expense'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sidebar navigates between sections', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('sidebar')), matching: find.text('Calendar')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Calendar')),
      findsOneWidget,
    );
  });

  testWidgets('phones keep the dock and have no sidebar', (tester) async {
    await pumpApp(tester, newStore());
    expect(find.byKey(const ValueKey('sidebar')), findsNothing);
    expect(find.bySemanticsLabel('Main navigation'), findsOneWidget);
  });

  testWidgets('on wide screens settings opens inside the window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    final sidebar = find.byKey(const ValueKey('sidebar'));
    await tester.tap(find.descendant(of: sidebar, matching: find.text('Settings')));
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Settings')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: sidebar, matching: find.text('Plan')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Plan')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens the toolbar opens Add expense inside the window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Add expense')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Home')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens sheets open as dialogs', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/plan');
    await tester.tap(find.textContaining('Add recurring'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The sidebar is blocked under the dialog: a click dismisses the dialog
    // and does not navigate away underneath it.
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('sidebar')), matching: find.text('Home')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Plan')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens a page does not repeat the toolbar title', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/settings');
    // Once in the sidebar and once in the toolbar; no page heading.
    expect(find.text('Settings'), findsNWidgets(2));
    expect(find.text('Make it yours'.toUpperCase()), findsNothing);
  });

  testWidgets('on wide screens Add expense stays compact on a tall window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1440, 1200), location: '/entry');
    final cancel = tester.getRect(find.text('Cancel'));
    final save = tester.getRect(find.widgetWithText(FilledButton, 'Add expense'));
    expect(save.bottom - cancel.top, lessThanOrEqualTo(700));
    // Centred in the pane below the toolbar, not pinned to the top.
    expect(cancel.top, greaterThan(150));
  });

  testWidgets('on wide screens the plan switch is compact', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/plan');
    final rect = tester.getRect(find.byType(Segments<DueKind>));
    expect(rect.height, lessThanOrEqualTo(36));
    expect(rect.width, lessThan(Space.content));
  });

  for (final location in [
    '/home',
    '/calendar',
    '/plan',
    '/entry',
    '/settings',
    '/settings/cycle',
    '/settings/categories',
    '/settings/data',
    '/settings/help',
    '/activity',
  ]) {
    testWidgets('$location has no overflow at the widest desktop size', (tester) async {
      await pumpApp(tester, newStore(), size: const Size(1440, 900), location: location);
      expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final location in [
    '/home',
    '/calendar',
    '/plan',
    '/entry',
    '/entry?kind=income',
    '/activity',
    '/payday',
    '/settings',
    '/settings/cycle',
    '/settings/categories',
    '/settings/data',
    '/settings/help',
    '/welcome',
    '/setup',
  ]) {
    final newUser = location == '/welcome' || location == '/setup';
    for (final (size, scale) in [
      (const Size(840, 640), 1.0),
      (const Size(840, 640), 1.3),
      (const Size(840, 640), 2.0),
      (const Size(840, 400), 2.0),
      (const Size(1440, 900), 2.0),
    ]) {
      testWidgets('$location fits a $size window, text ×$scale', (tester) async {
        await pumpApp(
          tester,
          newStore(withCycle: !newUser),
          size: size,
          textScale: scale,
          location: location,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('screen readers can name and press every button', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final size in [const Size(390, 844), const Size(1280, 800)]) {
      for (final location in [
        '/home',
        '/calendar',
        '/plan',
        '/entry',
        '/activity',
        '/payday',
        '/settings',
        '/settings/cycle',
        '/settings/categories',
        '/settings/data',
        '/settings/help',
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, newStore(), size: size, location: location);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: '$location $size');
        final dead = find.semantics.byPredicate((node) {
          final data = node.getSemanticsData();
          return data.flagsCollection.isButton &&
              data.flagsCollection.isEnabled != Tristate.isFalse &&
              !data.hasAction(SemanticsAction.tap);
        });
        expect(dead, findsNothing, reason: '$location $size');
      }
    }
    semantics.dispose();
  });

  testWidgets('screen readers reach the sidebar and toolbar, but not under a dialog', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/plan');
    for (final name in ['Home', 'Calendar', 'Settings', 'Record income', 'Add expense']) {
      expect(find.semantics.byLabel(name), findsOne, reason: name);
    }
    await tester.tap(find.textContaining('Add recurring'));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Calendar'), findsNothing);
    expect(find.semantics.byLabel('Record income'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a date can be cleared with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    String? value = '2026-11-28';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Material(
          child: DateField(
            label: 'Last payment',
            value: value,
            today: today,
            firstDate: today,
            lastDate: '2027-11-10',
            allowClear: true,
            errorText: 'Choose a later date.',
            onChanged: (v) => value = v,
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Last payment, Saturday 28 November'))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(find.bySemanticsLabel(RegExp('Choose a later date.')), findsWidgets);
    tester.semantics.tap(find.semantics.byPredicate((node) => node.tooltip == 'Clear Last payment'));
    expect(value, isNull);
    semantics.dispose();
  });

  testWidgets('wide pages use one column when large text needs the room', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<(Offset, Offset)> halves(double scale) async {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, newStore(), size: const Size(1024, 768), textScale: scale);
      return (
        tester.getTopLeft(find.text('Safe to spend today')),
        tester.getTopLeft(find.textContaining('Spent today').last),
      );
    }

    final (panel, today) = await halves(1);
    expect(today.dx, greaterThan(panel.dx + 200));
    final (largePanel, largeToday) = await halves(2);
    expect(largeToday.dy, greaterThan(largePanel.dy + 200));
    expect(find.text('Expense'), findsOneWidget);
    expect(find.semantics.byLabel('Add expense'), findsOne);
    semantics.dispose();
  });

  for (final size in [const Size(360, 640), const Size(840, 640)]) {
    for (final (name, location, taps) in [
      ('breakdown', '/home', ['Breakdown']),
      ('bill', '/home', ['Rent']),
      ('expense', '/activity', ['Lunch with the whole team']),
      ('new plan item', '/plan', [RegExp('^Add recurring')]),
      ('plan item', '/plan', ['Rent']),
      ('debt', '/plan', [RegExp('^Debts'), RegExp('^Add debt')]),
      ('category', '/settings/categories', ['Food & Groceries']),
      ('rename', '/settings/categories', ['Food & Groceries', 'Rename']),
      ('name', '/settings', [RegExp('^(Your name|Name)')]),
      ('clear data', '/settings/data', [RegExp('^Clear all')]),
      ('date', '/settings/cycle', [RegExp('^Sat')]),
    ]) {
      testWidgets('the $name sheet fits $size at 200% text', (tester) async {
        final store = newStore()
          ..saveSpend(amount: 1250000, category: 'cat-food', date: today, note: 'Lunch with the whole team');
        await pumpApp(tester, store, size: size, textScale: 2, location: location);
        for (final tap in taps) {
          final found = tap is RegExp ? find.textContaining(tap) : find.text('$tap');
          for (var i = 0; i < 20 && found.evaluate().isEmpty; i++) {
            await tester.drag(find.byType(ListView).last, const Offset(0, -200));
            await tester.pumpAndSettle();
          }
          final target = found.last;
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(find.byType(ModalBarrier).evaluate().length, greaterThan(1), reason: 'the sheet is open');
      });
    }
  }

  testWidgets('a failed save shows a banner with retry', (tester) async {
    final memory = MemoryStore();
    final store = AppStore(store: memory, clock: () => today, initial: newStore().state);
    await pumpApp(tester, store);
    memory.failWrites = true;
    store.saveSpend(amount: 1, category: 'cat-food', date: today);
    await tester.runAsync(() => store.settled);
    await tester.pumpAndSettle();
    expect(find.textContaining('not saved on this device'), findsOneWidget);
    memory.failWrites = false;
    await tester.tap(find.text('Retry'));
    await tester.runAsync(() => store.settled);
    await tester.pumpAndSettle();
    expect(find.textContaining('not saved on this device'), findsNothing);
  });
}
