import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_lock.dart';
import 'data/app_store.dart';
import 'data/desktop_store.dart';
import 'data/prefs.dart';
import 'features/activity/activity_screen.dart';
import 'features/calendar/calendar_screen.dart';
import 'features/desktop/desktop_gate.dart';
import 'features/desktop/overview_screen.dart';
import 'features/entry/entry_screen.dart';
import 'features/home/home_screen.dart';
import 'features/lock.dart';
import 'features/onboarding/setup_flow.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/payday/payday_screen.dart';
import 'features/plan/plan_screen.dart';
import 'features/settings/categories_screen.dart';
import 'features/settings/cycle_screen.dart';
import 'features/settings/data_screen.dart';
import 'features/settings/help_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell.dart';
import 'features/splash.dart';
import 'ui/motion.dart';
import 'ui/store_scope.dart';
import 'ui/theme/app_theme.dart';

const _tabs = {'/home', '/calendar', '/plan', '/activity'};

/// One page whose content changes, so the menu stays put.
Page<void> _overview(OverviewPage page) => NoTransitionPage(
  key: const ValueKey('overview'),
  child: OverviewScreen(page: page),
);

GoRouter buildRouter(AppStore store, {String? initialLocation, List<NavigatorObserver>? observers}) =>
    GoRouter(
      observers: observers,
      initialLocation: initialLocation ?? (store.hasCycle ? '/home' : '/welcome'),
      refreshListenable: store.cycleStatus,
      redirect: (context, state) {
        final path = state.uri.path;
        if (!store.hasCycle && (_tabs.contains(path) || path == '/payday')) return '/welcome';
        if (store.hasCycle && path == '/welcome') return '/home';
        return null;
      },
      routes: [
        GoRoute(path: '/', redirect: (_, _) => store.hasCycle ? '/home' : '/welcome'),
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
        for (final page in OverviewPage.values)
          GoRoute(path: page.path, pageBuilder: (_, _) => _overview(page)),
        GoRoute(path: '/setup', pageBuilder: (_, state) => growPage(state, const SetupFlow())),
        ShellRoute(
          builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (_, _) => const NoTransitionPage(child: RiseScope(child: HomeScreen())),
            ),
            GoRoute(
              path: '/calendar',
              pageBuilder: (_, _) => const NoTransitionPage(child: RiseScope(child: CalendarScreen())),
            ),
            GoRoute(
              path: '/plan',
              pageBuilder: (_, _) => const NoTransitionPage(child: RiseScope(child: PlanScreen())),
            ),
            GoRoute(
              path: '/activity',
              pageBuilder: (_, _) => const NoTransitionPage(child: RiseScope(child: ActivityScreen())),
            ),
          ],
        ),
        GoRoute(
          path: '/entry',
          pageBuilder: (context, state) => growPage(
            state,
            fullscreenDialog: true,
            EntryScreen(
              income: state.uri.queryParameters['kind'] == 'income',
              editId: state.uri.queryParameters['id'],
            ),
          ),
        ),
        GoRoute(path: '/payday', pageBuilder: (_, state) => growPage(state, const PaydayScreen())),
        GoRoute(
          path: '/settings',
          pageBuilder: (_, state) => growPage(state, const SettingsScreen()),
          routes: [
            GoRoute(path: 'cycle', pageBuilder: (_, state) => growPage(state, const CycleScreen())),
            GoRoute(path: 'categories', pageBuilder: (_, state) => growPage(state, const CategoriesScreen())),
            GoRoute(path: 'data', pageBuilder: (_, state) => growPage(state, const DataScreen())),
            GoRoute(path: 'help', pageBuilder: (_, state) => growPage(state, const HelpScreen())),
            GoRoute(
              path: 'legal/:doc',
              pageBuilder: (_, state) =>
                  growPage(state, LegalScreen(privacy: state.pathParameters['doc'] == 'privacy')),
            ),
          ],
        ),
      ],
      errorBuilder: (context, state) => const NotFoundScreen(),
    );

class ObolApp extends StatefulWidget {
  const ObolApp({
    super.key,
    required this.store,
    this.lock,
    this.desktop,
    this.initialLocation,
    this.splash = false,
  });
  final AppStore store;

  /// Null where the phone's lock can't be used, as in browsers.
  final AppLock? lock;

  /// Set in browsers, where a large window shows the desktop overview.
  final DesktopStore? desktop;

  /// Plays the opening animation over the first page.
  final bool splash;
  final String? initialLocation;

  @override
  State<ObolApp> createState() => _ObolAppState();
}

class _ObolAppState extends State<ObolApp> {
  final _modals = ModalRouteTracker();
  late final GoRouter _router = buildRouter(
    widget.store,
    initialLocation: widget.initialLocation,
    observers: [_modals],
  );

  @override
  void dispose() {
    _router.dispose();
    _modals.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: widget.store,
    child: DesktopScope(
      desktop: widget.desktop,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) => MaterialApp.router(
          title: 'Obol',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: switch (widget.store.prefs.theme) {
            ThemePreference.system => ThemeMode.system,
            ThemePreference.light => ThemeMode.light,
            ThemePreference.dark => ThemeMode.dark,
          },
          routerConfig: _router,
          builder: (context, child) {
            final app = SaveErrorBanner(
              child: DesktopFrame(
                router: _router,
                modals: _modals,
                child: TapTracker(
                  child: DesktopGate(router: _router, modals: _modals, child: child!),
                ),
              ),
            );
            final opening = widget.splash ? SplashGate(child: app) : app;
            final lock = widget.lock;
            return LockScope(
              lock: lock,
              child: lock == null ? opening : LockGate(lock: lock, child: opening),
            );
          },
        ),
      ),
    ),
  );
}
