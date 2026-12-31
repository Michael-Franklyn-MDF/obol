// Renders screenshots with real fonts for visual review.
// Run: FLUTTER_ROOT=<sdk> flutter test tool/screenshots_test.dart --dart-define=OUT=<dir>

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_lock.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/desktop_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

import '../test/domain/overview_sample.dart';
import '../test/fake_auth.dart';

const out = String.fromEnvironment('OUT');

Future<void> loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

AppStore demo({
  String today = '2026-11-10',
  ThemePreference theme = ThemePreference.light,
  bool cycle = true,
}) {
  final s = AppStore(
    store: MemoryStore(),
    clock: () => today,
    prefs: Prefs(theme: theme),
  );
  s.savePlanItem(
    const RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
  );
  s.savePlanItem(
    const RecurringExpense(id: 'net', name: 'Home internet', amount: 3500, dayOfMonth: DayOfMonth.day(15)),
  );
  s.savePlanItem(const Debt(id: 'loan', name: 'SACCO loan', amount: 8000, dayOfMonth: DayOfMonth.day(25)));
  s.savePlanItem(
    const OneOffCost(id: 'gift', name: 'Wedding contribution', amount: 5000, date: '2026-11-21'),
  );
  if (cycle) {
    s.saveCycle(
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 95000,
        balance: 87300,
        reserveBills: true,
      ),
    );
    s.setName('Michael');
    s.saveSpend(amount: 350, category: 'cat-food', date: today, note: 'Lunch');
    s.saveSpend(amount: 120, category: 'cat-transport', date: today, note: 'Matatu');
    s.saveSpend(amount: 2400, category: 'cat-shopping', date: '2026-11-09', note: 'Shoes');
  }
  return s;
}

Future<void> shot(
  WidgetTester tester,
  String name,
  AppStore store, {
  Size size = const Size(390, 844),
  String? location,
  DesktopStore? desktop,
  AppLock? lock,
  Future<void> Function()? act,
  bool window = false,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('window'),
      child: ObolApp(key: UniqueKey(), store: store, lock: lock, desktop: desktop, initialLocation: location),
    ),
  );
  await tester.pumpAndSettle();
  if (act != null) {
    await act();
    await tester.pumpAndSettle();
  }
  // The page alone, or with the sidebar and toolbar around it.
  final boundary = window
      ? find.byKey(const ValueKey('window')).evaluate().single.renderObject! as RenderRepaintBoundary
      : tester.renderObject<RenderRepaintBoundary>(
          find.descendant(of: find.byType(ObolApp), matching: find.byType(RepaintBoundary)).first,
        );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await loadFont('Geist', 'assets/fonts/Geist-Variable.ttf');
    await loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });
  testWidgets('shots', (tester) async {
    debugDisableShadows = false;
    await shot(tester, '01-welcome', AppStore(store: MemoryStore(), clock: () => '2026-11-10'));
    await shot(tester, '02-home', demo());
    await shot(tester, '03-home-dark', demo(theme: ThemePreference.dark));
    await shot(tester, '04-entry', demo(), location: '/entry');
    await shot(tester, '05-calendar', demo(), location: '/calendar');
    await shot(tester, '06-plan', demo(), location: '/plan');
    await shot(tester, '07-settings', demo(), location: '/settings');
    await shot(
      tester,
      '08-payday',
      AppStore(store: MemoryStore(), clock: () => '2026-11-28', initial: demo().state),
    );
    await shot(tester, '09-home-wide', demo(), size: const Size(1280, 800));
    await shot(tester, '10-entry-small', demo(), size: const Size(360, 640), location: '/entry');
    await shot(tester, '11-setup', demo(cycle: false), location: '/setup');
    Future<void> type(String keys) async {
      for (final k in keys.split('')) {
        await tester.tap(find.bySemanticsLabel(k));
      }
    }

    await shot(tester, '13-entry-typed', demo(), location: '/entry', act: () => type('250'));
    await shot(
      tester,
      '14-entry-dark-over',
      demo(theme: ThemePreference.dark),
      location: '/entry',
      act: () => type('1200'),
    );
    final over = demo()..saveSpend(amount: 1200, category: 'cat-food', date: '2026-11-10');
    await shot(tester, '15-home-over', over);
    await shot(tester, '16-income', demo(), location: '/entry?kind=income', act: () => type('5000'));
    await shot(tester, '17-home-small', demo(), size: const Size(360, 640));
    await shot(
      tester,
      '18-home-dark-scrolled',
      demo(theme: ThemePreference.dark),
      act: () async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -330));
      },
    );
    await shot(tester, '19-entry-wide', demo(), size: const Size(1280, 800), location: '/entry');
    await shot(tester, '12-calendar-dark', demo(theme: ThemePreference.dark), location: '/calendar');
    // A week with something in it, for the Activity chart.
    AppStore week(ThemePreference theme) {
      final s = demo(theme: theme);
      for (final (day, amount, category, note) in [
        ('04', 640.0, 'cat-other', 'Airtime'),
        ('05', 380.0, 'cat-transport', 'Matatu'),
        ('06', 1150.0, 'cat-food', 'Supper with friends'),
        ('07', 900.0, 'cat-other', 'Movie night'),
        ('08', 300.0, 'cat-food', 'Fruit and veg'),
      ]) {
        s.saveSpend(amount: amount, category: category, date: '2026-11-$day', note: note);
      }
      return s;
    }

    Future<void> tapLabel(String start) => tester.tap(find.bySemanticsLabel(RegExp('^$start')));
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      final n = theme.name;
      await shot(tester, '20-activity-$n', week(theme), location: '/activity');
      await shot(
        tester,
        '21-calendar-$n',
        week(theme),
        location: '/calendar',
        act: () => tapLabel('Friday 20 November'),
      );
      await shot(
        tester,
        '22-plan-$n',
        week(theme),
        location: '/plan',
        act: () => tapLabel('Friday 20 November'),
      );
      final debts = week(theme)
        ..savePlanItem(
          const Debt(
            id: 'loan',
            name: 'SACCO loan',
            amount: 8000,
            dayOfMonth: DayOfMonth.day(25),
            endDate: '2027-07-25',
            startingBalance: 96000,
          ),
        );
      await shot(
        tester,
        '23-debts-$n',
        debts,
        location: '/plan',
        act: () => tester.tap(find.textContaining('Debts')),
      );
    }
    for (final tab in ['home', 'activity', 'calendar', 'plan']) {
      await shot(
        tester,
        '24-$tab-wide',
        week(ThemePreference.light),
        size: const Size(1280, 800),
        location: '/$tab',
      );
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await shot(
        tester,
        '26-$tab-840-large',
        week(ThemePreference.light),
        size: const Size(840, 1100),
        location: '/$tab',
        window: true,
      );
      await shot(
        tester,
        '25-$tab-large',
        week(ThemePreference.light),
        size: const Size(360, 640),
        location: '/$tab',
      );
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      final n = theme.name;
      final payday = AppStore(
        store: MemoryStore(),
        clock: () => '2026-11-28',
        initial: demo().state,
        prefs: Prefs(theme: theme),
      );
      await shot(tester, '30-setup-$n', demo(cycle: false, theme: theme), location: '/setup');
      await shot(tester, '31-start-cycle-$n', payday, location: '/payday');
      for (final page in ['cycle', 'categories', 'data', 'help']) {
        await shot(tester, '32-$page-$n', demo(theme: theme), location: '/settings/$page');
      }
    }
    // The desktop overview.
    Future<void> overview(
      String name,
      AppState state, {
      String today = '2026-11-10',
      ThemePreference theme = ThemePreference.light,
      Size size = const Size(1440, 1900),
      String page = '',
      Future<void> Function()? act,
    }) => shot(
      tester,
      name,
      AppStore(
        store: MemoryStore(),
        clock: () => today,
        initial: state,
        prefs: Prefs(theme: theme),
      ),
      desktop: DesktopStore(MemoryStore()),
      location: '/overview$page',
      size: size,
      act: act,
    );
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      await overview('40-overview-${theme.name}', overviewSample(), theme: theme);
    }
    await overview('41-overview-first', overviewSample(history: false, days: 3), today: '2026-10-30');
    await overview('41-overview-short', overviewSample(spendMore: 4));
    await overview('41-overview-payday', overviewSample(), today: '2026-11-28');
    await overview('42-overview-840', overviewSample(), size: const Size(840, 2400));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await overview('42-overview-large', overviewSample(), size: const Size(1000, 3600));
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    Future<void> tryOut(double perDay) async {
      tester.widget<Slider>(find.byType(Slider).first).onChanged!(perDay);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Include Wedding'));
    }

    const desk = Size(1440, 900);
    await overview('44-what-if-light', overviewSample(), page: '/payday', size: desk, act: () => tryOut(500));
    await overview(
      '44-what-if-dark',
      overviewSample(),
      page: '/payday',
      size: desk,
      theme: ThemePreference.dark,
      act: () => tryOut(1700),
    );
    await overview('45-payday-840', overviewSample(), page: '/payday', size: const Size(840, 1300));
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      await overview(
        '46-spending-${theme.name}',
        overviewSample(),
        page: '/spending',
        size: desk,
        theme: theme,
      );
      await overview(
        '47-trends-${theme.name}',
        overviewSample(long: true),
        page: '/trends',
        size: const Size(1440, 1000),
        theme: theme,
      );
    }
    await overview(
      '46-spending-picked',
      overviewSample(),
      page: '/spending',
      size: desk,
      act: () => tester.tap(find.text('Shopping').first),
    );
    await overview(
      '47-trends-first',
      overviewSample(history: false, days: 3),
      page: '/trends',
      size: desk,
      today: '2026-10-30',
    );
    await overview('47-trends-840', overviewSample(long: true), page: '/trends', size: const Size(840, 1400));
    const tall = Size(1440, 1150);
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      await overview('48-cycles-${theme.name}', overviewSample(), page: '/cycles', size: tall, theme: theme);
    }
    await overview('48-cycles-first', overviewSample(history: false), page: '/cycles', size: desk);
    await overview(
      '48-cycles-weekly',
      withCycles(overviewSample(), 30, days: 7),
      page: '/cycles',
      size: tall,
    );
    await overview(
      '48-cycles-840',
      withCycles(overviewSample(), 11),
      page: '/cycles',
      size: const Size(840, 1300),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await overview('48-cycles-large', overviewSample(), page: '/cycles', size: const Size(1000, 2600));
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    for (final page in ['payday', 'spending', 'trends']) {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await overview(
        '49-$page-large',
        overviewSample(long: true),
        page: '/$page',
        size: const Size(1000, 2600),
      );
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await overview(
        '49-$page-1920',
        overviewSample(long: true),
        page: '/$page',
        size: const Size(1920, 1080),
      );
    }
    for (final page in ['payday', 'spending', 'trends', 'cycles']) {
      await overview('43-$page', overviewSample(), page: '/$page', size: const Size(1366, 650));
    }
    debugDisableShadows = true;
  });

  testWidgets('privacy', (tester) async {
    debugDisableShadows = false;
    for (final theme in [ThemePreference.light, ThemePreference.dark]) {
      final n = theme.name;
      AppStore store({bool lock = false}) {
        final s = demo(theme: theme);
        s.setPrefs(s.prefs.copyWith(hideAmounts: true, lock: lock));
        return s;
      }

      AppLock lock(AuthOutcome next, {bool on = false}) => AppLock(
        auth: FakeAuth()..next = next,
        prefs: () => Prefs(lock: on),
      );

      for (final page in ['home', 'activity', 'calendar', 'plan', 'entry']) {
        await shot(tester, '60-hidden-$page-$n', store(), location: '/$page');
      }
      await shot(tester, '61-locked-$n', store(), lock: lock(AuthOutcome.cancelled, on: true), window: true);
      await shot(
        tester,
        '62-settings-$n',
        store(lock: true),
        lock: lock(AuthOutcome.ok),
        location: '/settings',
        size: const Size(390, 1500),
      );
      await shot(
        tester,
        '63-hidden-wide-$n',
        store(),
        location: '/home',
        size: const Size(1200, 844),
        window: true,
      );
      final sample = AppStore(
        store: MemoryStore(),
        clock: () => '2026-11-10',
        initial: overviewSample(),
        prefs: Prefs(theme: theme, hideAmounts: true),
      );
      await shot(
        tester,
        '64-hidden-overview-$n',
        sample,
        location: '/overview',
        size: const Size(1280, 1500),
        desktop: DesktopStore.load(MemoryStore()),
      );
      await shot(
        tester,
        '65-setup-$n',
        demo(cycle: false, theme: theme),
        lock: lock(AuthOutcome.ok),
        location: '/setup',
        act: () async {
          await tester.tap(find.bySemanticsLabel(RegExp('^Next payday')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('28'));
          await tester.tap(find.text('OK'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).first, '95000');
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).first, '87300');
          for (var i = 0; i < 3; i++) {
            await tester.tap(find.text('Continue'));
            await tester.pumpAndSettle();
          }
        },
      );
    }
    debugDisableShadows = true;
  });
}
