import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/backup.dart';
import 'package:obol/data/backup_io.dart';
import 'package:obol/data/desktop_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/models.dart';
import 'package:obol/features/desktop/charts.dart';
import 'package:obol/features/desktop/cycles_page.dart';
import 'package:obol/features/desktop/payday_page.dart';
import 'package:obol/features/entry/entry_screen.dart';

import '../domain/overview_sample.dart';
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
    // The menu scrolls in a short window.
    await tester.ensureVisible(find.text('Remove backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(desktop.backup, isNotNull);

    await tester.tap(find.text('Remove backup'));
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

  Finder menu() => find.bySemanticsLabel('Main navigation');
  Finder item(String label) => find.descendant(of: menu(), matching: find.text(label));

  /// Shows the sample money on a page of the overview.
  Future<AppStore> overview(
    WidgetTester tester, {
    AppState? state,
    Size size = const Size(1440, 900),
    String clock = today,
    double textScale = 1,
    String page = '',
  }) => pump(
    tester,
    store: AppStore(store: kv, clock: () => clock, initial: state ?? overviewSample()),
    size: size,
    location: '/overview$page',
    clock: clock,
    textScale: textScale,
  );

  testWidgets('the overview answers each question and leads to its page', (tester) async {
    await overview(tester);
    expect(find.text('Fourteen days in, you’re ahead of last time.'), findsOneWidget);
    for (final figure in ['Safe today', 'Spent so far', 'Set aside for bills', 'Free until payday']) {
      expect(find.text(figure), findsOneWidget);
    }
    for (final (link, title) in [
      ('Try a what if', 'Keep this up and you reach payday with about KSh\u00a07,120.'),
      ('See spending', 'Food & Groceries takes the most. Entertainment fell the furthest.'),
      ('See trends', 'You’ve spent KSh\u00a03,230 less than last time.'),
      ('See pay cycles', 'This could be your best finish since June 2026.'),
    ]) {
      expect(find.text(title), findsOneWidget);
      await tester.ensureVisible(find.text(link));
      await tester.tap(find.text(link));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('Safe today'), findsNothing);
      await tester.tap(item('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Safe today'), findsOneWidget);
    }
  });

  testWidgets('the menu opens every page and marks the open one', (tester) async {
    final semantics = tester.ensureSemantics();
    await overview(tester);
    for (final label in ['To payday', 'Spending', 'Trends', 'Pay cycles', 'Overview']) {
      await tester.tap(item(label));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(item(label)), isSemantics(label: label, isButton: true, isSelected: true));
    }
    semantics.dispose();
  });

  testWidgets('leaves a page under the overview when the window gets small', (tester) async {
    await overview(tester);
    await tester.tap(item('Trends'));
    await tester.pumpAndSettle();
    await resize(tester, phone);
    expect(menu(), findsOneWidget); // The phone's own tabs.
    expect(find.text('Trends'), findsNothing);
  });

  testWidgets('charts say what they show, and show a day’s figures when pointed at', (tester) async {
    await overview(tester);
    final balance = find.bySemanticsLabel(RegExp('^Your balance from 28 Oct'));
    expect(balance, findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('heading for KSh 7,120 by payday, 28 Nov')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Spending added up.*KSh 13,010 on day 14.*KSh 16,240')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Food & Groceries, KSh 6,270, KSh 1,000 less than by this day last time'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^This cycle, forecast: bills KSh 61,500.*left over KSh 7,120')),
      findsOneWidget,
    );

    await tester.ensureVisible(balance);
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getBottomRight(balance) - const Offset(2, 40));
    await tester.pump();
    expect(find.text('KSh 7,120'), findsOneWidget);
    expect(find.text('Sat 28 Nov, forecast'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.text('KSh 7,120'), findsNothing);
  });

  group('what if', () {
    Finder slider(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(MergeSemantics)).first,
      matching: find.byType(Slider),
    );

    /// Moves a slider to [to] and lets the page follow.
    Future<void> slide(WidgetTester tester, String label, double to) async {
      tester.widget<Slider>(slider(label)).onChanged!(to);
      await tester.pumpAndSettle();
    }

    const plain = 'Keep this up and you reach payday with about KSh\u00a07,120.';

    testWidgets('sliders change the headline and chart, and Reset puts them back', (tester) async {
      final app = await overview(tester, page: '/payday');
      final before = app.state.toJson().toString();
      expect(find.text(plain), findsOneWidget);
      expect(find.text('Thin: before your what if'), findsNothing);
      expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Reset')).onPressed, isNull);

      await slide(tester, 'You spend a day', 500);
      expect(find.text('You’d reach payday with KSh\u00a014,430.'), findsOneWidget);
      expect(find.text('Thin: before your what if'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('heading for KSh 14,430 .*instead of KSh 7,120')), findsOneWidget);

      await slide(tester, 'You spend a day', 1500);
      await slide(tester, 'You buy something for', 6000);
      expect(find.text('You’d run out on Wed 25 Nov.'), findsOneWidget);

      await tester.ensureVisible(find.text('Reset'));
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text(plain), findsOneWidget);
      expect(find.text('KSh\u00a0930'), findsOneWidget);
      expect(app.state.toJson().toString(), before);
      expect(kv.values, isEmpty, reason: 'nothing is saved');
    });

    testWidgets('one bill can cost more, and another be left out', (tester) async {
      await overview(tester, page: '/payday');
      await slide(tester, 'Rent becomes', 50000);
      expect(find.text('You’d reach payday with KSh\u00a02,120.'), findsOneWidget);
      await slide(tester, 'Rent becomes', 45000);
      expect(find.text(plain), findsOneWidget);

      final wedding = find.bySemanticsLabel('Include Wedding');
      await tester.ensureVisible(wedding);
      await tester.tap(wedding);
      await tester.pumpAndSettle();
      expect(find.text('You’d reach payday with KSh\u00a012,120.'), findsOneWidget);
      expect(find.text('Left out'), findsOneWidget);

      await tester.tap(find.text('Wedding'));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider('Wedding becomes')).onChanged, isNull, reason: 'it is left out');
      await tester.tap(wedding);
      await tester.pumpAndSettle();
      await slide(tester, 'Wedding becomes', 6000);
      expect(find.text('You’d reach payday with KSh\u00a06,120.'), findsOneWidget);
    });

    testWidgets('sliders have a name, an amount, and work from the keyboard', (tester) async {
      final semantics = tester.ensureSemantics();
      await overview(tester, page: '/payday');
      expect(
        tester.getSemantics(
          find.ancestor(of: find.text('You spend a day'), matching: find.byType(MergeSemantics)).first,
        ),
        isSemantics(label: 'You spend a day', value: 'KSh 930', isSlider: true),
      );
      Focus.of(
        tester.element(
          find
              .descendant(
                of: slider('You buy something for'),
                matching: find.byType(CompositedTransformTarget),
              )
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text(plain), findsNothing);
      semantics.dispose();
    });

    testWidgets('a what if ends with the page, or with another backup', (tester) async {
      await overview(tester, page: '/payday');
      await slide(tester, 'You spend a day', 500);
      await tester.tap(item('Trends'));
      await tester.pumpAndSettle();
      await tester.tap(item('To payday'));
      await tester.pumpAndSettle();
      expect(find.text(plain), findsOneWidget);

      await slide(tester, 'You spend a day', 500);
      await desktop.open(backupFile());
      await tester.pumpAndSettle();
      expect(find.text('Thin: before your what if'), findsNothing);
    });

    testWidgets('only offers what still matters', (tester) async {
      await overview(tester, page: '/payday', clock: '2026-11-27');
      expect(find.text('You spend a day'), findsNothing);
      expect(find.text('You buy something for'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await overview(tester, page: '/payday', clock: '2026-11-28');
      expect(find.text('What if…'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      final open = overviewSample().copyWith(
        cycle: () => overviewSample().cycle!.copyWith(reserveBills: false),
      );
      await overview(tester, page: '/payday', state: open);
      expect(find.textContaining('to come'), findsNothing, reason: 'bills were left out from the start');
    });

    test('sliders end on a round number with room to spare', () {
      expect([0, 930, 1000, 1348, 2001, 58500].map((v) => sliderMax(v.toDouble())), [
        100, 1000, 1000, 2000, 2500, 100000, //
      ]);
    });
  });

  group('spending', () {
    testWidgets('picking a category narrows the headline and the expenses to it', (tester) async {
      final semantics = tester.ensureSemantics();
      await overview(tester, page: '/spending');
      Finder row(String name) => find.bySemanticsLabel(RegExp('^$name, KSh'));
      expect(find.text('Biggest expenses'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);
      expect(find.text('Haircut'), findsOneWidget);
      final title = find.textContaining('takes the most');
      expect(title, findsOneWidget);
      final food = row('Food & Groceries');
      expect(tester.getSemantics(food), isSemantics(isButton: true, isSelected: false, hasTapAction: true));

      await tester.tap(food);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(food), isSemantics(isSelected: true));
      expect(find.text('Food & Groceries took KSh\u00a06,270.'), findsOneWidget);
      expect(find.text('Biggest in Food & Groceries'), findsOneWidget);
      final inFood = overviewSample().dailySpend.where(
        (x) => x.category == 'cat-food' && x.date.compareTo('2026-10-28') >= 0,
      );
      expect(
        find.textContaining('Food & Groceries · '),
        findsNWidgets(inFood.where((x) => x.note != '').length),
      );

      // The same row, or the button, brings everything back.
      await tester.tap(food);
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      await tester.tap(food);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Show every category'));
      await tester.tap(find.text('Show every category'));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a category from last time with nothing now, and a cycle with nothing at all', (
      tester,
    ) async {
      final sample = overviewSample();
      final less = sample.copyWith(
        dailySpend: [
          for (final x in sample.dailySpend)
            if (x.category != 'cat-other' || x.date.compareTo('2026-10-28') < 0) x,
        ],
      );
      await overview(tester, page: '/spending', state: less);
      await tester.tap(find.text('Other').first);
      await tester.pumpAndSettle();
      expect(find.text('Nothing spent on Other.'), findsOneWidget);
      expect(find.text('Nothing here in this cycle.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await overview(tester, page: '/spending', state: overviewSample(history: false, days: 0));
      expect(find.text('Nothing spent yet.'), findsOneWidget);
    });
  });

  group('trends', () {
    testWidgets('shows weekdays and every day, with the figures of the day pointed at', (tester) async {
      await overview(tester, page: '/trends', state: overviewSample(long: true));
      expect(find.text('This cycle against the last'), findsOneWidget);
      expect(find.text('Your biggest days are mostly Fridays and Saturdays'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^Average spent on each weekday: Mon KSh .* Sun KSh')),
        findsOneWidget,
      );
      expect(find.text('Tue 10 Nov: KSh 470'), findsOneWidget);

      final grid = find.bySemanticsLabel(RegExp('^What you spent each day from 1 Jun to 10 Nov'));
      await tester.ensureVisible(grid);
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      // The first square is Monday 1 June; the last row and column are still to come.
      final box = tester.getRect(grid);
      final top = box.bottom - 7 * 20 - 6 * 3;
      await mouse.moveTo(Offset(box.left + 52, top + 10));
      await tester.pump();
      expect(find.text('Mon 1 Jun: KSh 400'), findsOneWidget);
      await mouse.moveTo(Offset(box.left + 52, top + 33));
      await tester.pump();
      expect(find.text('Tue 2 Jun: KSh 437'), findsOneWidget);
      await mouse.moveTo(box.bottomRight - const Offset(4, 4));
      await tester.pump();
      expect(find.text('Tue 10 Nov: KSh 470'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says what is missing on a first cycle', (tester) async {
      final open = overviewSample(history: false, days: 3);
      await overview(tester, page: '/trends', state: open, clock: '2026-10-30');
      expect(find.text('This cycle so far'), findsOneWidget);
      expect(find.textContaining('After two weeks of spending'), findsOneWidget);
      expect(find.text('Every day, darker where you spent more'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await overview(tester, page: '/trends', state: overviewSample(history: false, days: 0));
      expect(find.textContaining('Expenses you add on your phone'), findsOneWidget);
    });
  });

  group('pay cycles', () {
    final bars = find.byType(CycleBars);
    Finder line(String text) =>
        find.descendant(of: find.byType(CycleTable), matching: find.textContaining(text));

    testWidgets('a table has the figures behind the bars', (tester) async {
      await overview(tester, page: '/cycles');
      expect(find.text('This could be your best finish since June 2026.'), findsOneWidget);
      expect(line(' to '), findsNWidgets(5));
      expect(
        find.bySemanticsLabel(
          '28 Sep to 28 Oct: money in 97,000, bills 62,000, spending 32,560, left over 2,440',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('^This cycle, forecast: money in .*left over 7,120')),
        findsOneWidget,
      );
      expect(find.textContaining('Show all'), findsNothing);
      expect(find.textContaining('A dash means'), findsNothing);
    });

    testWidgets('a first cycle stands alone', (tester) async {
      await overview(tester, page: '/cycles', state: overviewSample(history: false));
      expect(find.text('Your first pay cycle on record.'), findsOneWidget);
      expect(line(' to '), findsNothing);
      expect(line('This cycle, forecast'), findsOneWidget);
      expect(find.descendant(of: bars, matching: find.text('Now')), findsOneWidget);
    });

    testWidgets('many cycles start with the latest, and the rest on request', (tester) async {
      await overview(tester, page: '/cycles', state: withCycles(overviewSample(), 30, days: 7));
      expect(line(' to '), findsNWidgets(11));
      expect(
        find.descendant(of: bars, matching: find.text('21 Oct')),
        findsOneWidget,
        reason: 'weekly pay',
      );
      expect(find.textContaining('A dash means'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('bills not included')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('money in 97,000, .*short by 1,200')), findsOneWidget);

      final all = find.text('Show all 31 cycles');
      await tester.ensureVisible(all);
      await tester.tap(all);
      await tester.pumpAndSettle();
      expect(line(' to '), findsNWidgets(30));
      expect(find.text('Show the latest 12'), findsOneWidget);
    });

    testWidgets('cycles from another year say so', (tester) async {
      await overview(tester, page: '/cycles', state: withCycles(overviewSample(), 10, days: 40));
      expect(line('2 Nov 2025'), findsOneWidget);
      expect(line('12 Dec 2025'), findsOneWidget);
      expect(line('2025'), findsNWidgets(2));
    });
  });

  testWidgets('a chart can be read day by day from the keyboard or a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await overview(tester, page: '/payday');
    final chart = find.bySemanticsLabel(RegExp('^Your balance from 28 Oct'));
    expect(
      tester.getSemantics(chart),
      isSemantics(
        value: 'KSh 84,430, Tue 10 Nov',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        isFocusable: true,
      ),
    );
    expect(find.text('KSh 84,430'), findsNothing);

    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    // Tab gets there on its own, and shows today first.
    for (var i = 0; i < 30 && find.text('KSh 84,430').evaluate().isEmpty; i++) {
      await press(LogicalKeyboardKey.tab);
    }
    expect(find.text('KSh 84,430'), findsOneWidget);
    await press(LogicalKeyboardKey.arrowRight);
    expect(find.text('Wed 11 Nov, forecast'), findsOneWidget);
    await press(LogicalKeyboardKey.end);
    expect(find.text('Sat 28 Nov, forecast'), findsOneWidget);
    await press(LogicalKeyboardKey.arrowRight);
    expect(find.text('Sat 28 Nov, forecast'), findsOneWidget);
    await press(LogicalKeyboardKey.home);
    expect(tester.getSemantics(chart), isSemantics(hasIncreaseAction: true, hasDecreaseAction: false));
    await press(LogicalKeyboardKey.tab);
    expect(find.textContaining('end of day'), findsNothing, reason: 'closes when focus moves on');

    tester.semantics.increase(find.semantics.byLabel(RegExp('^Your balance from 28 Oct')));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(chart), isSemantics(value: 'KSh 83,500, Wed 11 Nov, forecast'));
    semantics.dispose();
  });

  testWidgets('the daily grid moves by day and by week', (tester) async {
    await overview(tester, page: '/trends', state: overviewSample(long: true));
    for (var i = 0; i < 40; i++) {
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus?.findAncestorWidgetOfExactType<DayGrid>() != null) break;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    for (final (key, date) in [
      (LogicalKeyboardKey.arrowUp, 'Mon 9 Nov'),
      (LogicalKeyboardKey.arrowLeft, 'Mon 2 Nov'),
      (LogicalKeyboardKey.arrowDown, 'Tue 3 Nov'),
      (LogicalKeyboardKey.arrowRight, 'Tue 10 Nov'),
      (LogicalKeyboardKey.home, 'Mon 1 Jun'),
      (LogicalKeyboardKey.arrowLeft, 'Mon 1 Jun'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(find.textContaining('$date: KSh'), findsOneWidget);
    }
  });

  testWidgets('each page leads to the next', (tester) async {
    await overview(tester, page: '/payday');
    for (final label in ['Where it goes', 'What’s changing', 'Past pay cycles', 'Back to the start']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(find.text('Safe today'), findsOneWidget);
  });

  testWidgets('light and dark switch from the menu', (tester) async {
    await overview(tester);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(menu())).brightness, Brightness.dark);
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(menu())).brightness, Brightness.light);
  });

  testWidgets('a payday that has come leaves out the daily figure', (tester) async {
    await overview(tester, clock: '2026-11-28');
    expect(find.text('Safe today'), findsNothing);
    expect(find.text('Payday is today'), findsOneWidget);
  });

  for (final (name, state, clock) in [
    ('the first day, nothing spent', overviewSample(history: false, days: 0), '2026-10-28'),
    ('running short', overviewSample(spendMore: 4), today),
    ('long past payday', overviewSample(), '2027-02-01'),
    (
      'bills not set aside',
      overviewSample().copyWith(cycle: () => overviewSample().cycle!.copyWith(reserveBills: false)),
      today,
    ),
  ]) {
    for (final (size, scale) in [
      (const Size(840, 480), 1.0),
      (const Size(840, 480), 2.0),
      (const Size(1280, 720), 2.0),
      (const Size(1920, 1080), 1.0),
    ]) {
      testWidgets('every page fits: $name, $size, text ×$scale', (tester) async {
        await overview(tester, state: state, clock: clock, size: size, textScale: scale);
        for (final page in ['To payday', 'Spending', 'Trends', 'Pay cycles']) {
          await tester.ensureVisible(item(page));
          await tester.tap(item(page));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: page);
        }
      });
    }
  }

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
