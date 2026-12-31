import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop/desktop_gate.dart';
import 'settings/privacy_settings.dart';
import '../ui/motion.dart';
import '../ui/store_scope.dart';
import '../ui/theme/app_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/common.dart';

class _Tab {
  const _Tab(this.path, this.label, this.icon, this.selectedIcon);
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _tabs = [
  _Tab('/home', 'Home', Icons.home_outlined, Icons.home_rounded),
  _Tab('/activity', 'Activity', Icons.history_rounded, Icons.history_rounded),
  _Tab('/calendar', 'Calendar', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
  _Tab('/plan', 'Plan', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
];

/// Height reserved under tab content for the floating dock on phones.
const dockClearance = 112.0;

/// Main navigation on phones: a floating dock with an Add button. It shrinks
/// while you scroll down, to leave room for the page, and comes back when
/// you scroll up. On wide screens [DesktopFrame] supplies the navigation
/// instead, around every page.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// Scrolling this far in one direction shrinks or restores the dock, so a
  /// small wobble of the finger does not.
  static const _travel = 16.0;

  bool _compact = false;
  double _scrolled = 0;

  int get _index => _tabs.indexWhere((t) => widget.location.startsWith(t.path)).clamp(0, _tabs.length - 1);

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.location != widget.location) {
      _compact = false;
      _scrolled = 0;
    }
  }

  void _setCompact(bool value) {
    _scrolled = 0;
    if (value != _compact) setState(() => _compact = value);
  }

  bool _onScroll(ScrollUpdateNotification n) {
    final m = n.metrics;
    if (n.depth != 0 || m.axis != Axis.vertical) return false;
    if (m.pixels <= m.minScrollExtent + 8) {
      _setCompact(false);
    } else if (!m.outOfRange) {
      // Past the end is the page bouncing back, not the user turning round.
      final delta = n.scrollDelta ?? 0;
      _scrolled = delta.sign == _scrolled.sign ? _scrolled + delta : delta;
      if (_scrolled.abs() >= _travel) _setCompact(_scrolled > 0);
    }
    return false;
  }

  /// The page became too short to scroll, so there is no scrolling back up.
  bool _onMetrics(ScrollMetricsNotification n) {
    if (_compact && n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.maxScrollExtent <= 0) {
      _setCompact(false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (context.isWide) return widget.child;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _onMetrics,
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: _onScroll,
                child: widget.child,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: _Dock(
                index: _index,
                // Screen readers and switches always get the whole dock.
                compact: _compact && !MediaQuery.accessibleNavigationOf(context),
                onExpand: () => _setCompact(false),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tracks dialogs and sheets on the app navigator (routes with a barrier
/// colour), so the desktop chrome outside the navigator can block clicks
/// and dim while one is open, as a Mac window does under a sheet.
class ModalRouteTracker extends NavigatorObserver with ChangeNotifier {
  final List<ModalRoute<dynamic>> _open = [];

  /// The topmost open dialog or sheet, if any.
  ModalRoute<dynamic>? get top => _open.isEmpty ? null : _open.last;

  static bool _isModal(Route<dynamic>? r) =>
      r is PopupRoute && r.barrierColor != null && r.barrierColor!.a > 0;

  void _add(Route<dynamic>? r) {
    if (_isModal(r)) {
      _open.add(r! as ModalRoute<dynamic>);
      notifyListeners();
    }
  }

  void _remove(Route<dynamic>? r) {
    if (r != null && _open.remove(r)) notifyListeners();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _remove(oldRoute);
    _add(newRoute);
  }
}

/// Wide layout in the manner of a Mac app: a tinted source-list sidebar and
/// a slim toolbar around the whole navigator, so every page (Settings, Add
/// expense, Activity) opens inside the window. Phones get [child] unchanged.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.router, required this.modals, required this.child});
  final GoRouter router;
  final ModalRouteTracker modals;
  final Widget child;

  static const toolbarHeight = 52.0;

  /// Routes shown without the window chrome: first-run screens.
  static bool _bare(String path) =>
      path.isEmpty || path == '/' || path == '/welcome' || path == '/setup' || path.startsWith(overviewPath);

  static String _title(Uri uri) {
    final path = uri.path;
    for (final t in _tabs) {
      if (path.startsWith(t.path)) return t.label;
    }
    if (path.startsWith('/settings')) return 'Settings';
    if (path.startsWith('/activity')) return 'Activity';
    if (path.startsWith('/payday')) return 'Payday';
    if (path.startsWith('/entry')) {
      if (uri.queryParameters['kind'] == 'income') return 'Record income';
      return uri.queryParameters['id'] != null ? 'Edit expense' : 'Add expense';
    }
    return 'Obol';
  }

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return child;
    final base = Theme.of(context);
    final themed = Theme(data: buildTheme(base.brightness, desktop: true), child: child);
    return ListenableBuilder(
      // The route information provider reports after each frame, including
      // pops, so rebuilding from it never runs during the router's build.
      listenable: router.routeInformationProvider,
      builder: (context, _) {
        final uri = router.routeInformationProvider.value.uri;
        if (_bare(uri.path)) return themed;
        final c = context.colors;
        return Material(
          color: c.bg,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockedUnderModal(
                modals: modals,
                child: _Sidebar(router: router, path: uri.path, width: context.isLargeText ? 280 : 220),
              ),
              VerticalDivider(width: 1, color: c.separator),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _BlockedUnderModal(
                      modals: modals,
                      child: _Toolbar(
                        router: router,
                        title: _title(uri),
                        showAdd: !uri.path.startsWith('/entry'),
                        height: toolbarHeight,
                      ),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        removeLeft: true,
                        // A page hides whatever is drawn before it from screen
                        // readers. The container keeps that to the page, so the
                        // sidebar and toolbar can still be reached.
                        child: Semantics(
                          container: true,
                          explicitChildNodes: true,
                          child: ToolbarTitle(title: _title(uri), child: themed),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// While a dialog or sheet is open, covers [child] with the dialog's own
/// barrier colour; a click there dismisses it like a click on the barrier.
class _BlockedUnderModal extends StatelessWidget {
  const _BlockedUnderModal({required this.modals, required this.child});
  final ModalRouteTracker modals;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: modals,
    builder: (context, child) {
      final top = modals.top;
      return Stack(
        children: [
          ExcludeSemantics(excluding: top != null, child: child!),
          if (top != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: top.barrierDismissible ? () => top.navigator?.maybePop() : null,
                child: AnimatedBuilder(
                  animation: top.animation ?? kAlwaysCompleteAnimation,
                  builder: (context, _) => ColoredBox(
                    color: top.barrierColor!.withValues(
                      alpha: top.barrierColor!.a * (top.animation?.value ?? 1),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
    child: child,
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.router, required this.path, required this.width});
  final GoRouter router;
  final String path;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('sidebar'),
      width: width,
      color: Color.alphaBlend(c.surface2.withValues(alpha: 0.55), c.bg),
      child: SafeArea(
        right: false,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Main navigation',
          // Fills the window, and scrolls when that is not tall enough.
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Space.m, Space.l, Space.m, Space.m),
                sliver: SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.s),
                        child: Row(
                          children: [
                            Text('Obol', style: Styles.headline.copyWith(fontSize: 19, letterSpacing: -0.3)),
                            const SizedBox(width: Space.s),
                            Flexible(
                              child: Text(
                                'Daily clarity',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Styles.small.copyWith(color: c.muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.xs),
                        child: Text('Overview', style: Styles.label.copyWith(fontSize: 11, color: c.muted)),
                      ),
                      for (final t in _tabs)
                        _SidebarItem(
                          label: t.label,
                          icon: path.startsWith(t.path) ? t.selectedIcon : t.icon,
                          selected: path.startsWith(t.path),
                          onTap: () => router.go(t.path),
                        ),
                      const Spacer(),
                      if (DesktopGate.fits(context))
                        _SidebarItem(
                          label: 'Desktop overview',
                          icon: Icons.insights_rounded,
                          selected: false,
                          onTap: () => DesktopScope.read(context)!.showApp(false),
                        ),
                      _SidebarItem(
                        label: 'Settings',
                        icon: path.startsWith('/settings') ? Icons.settings_rounded : Icons.settings_outlined,
                        selected: path.startsWith('/settings'),
                        onTap: () => router.go('/settings'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One source-list row: 32px tall, small rounded highlight, hover tint.
class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.text;
    final radius = BorderRadius.circular(8);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            hoverColor: c.text.withValues(alpha: 0.06),
            splashFactory: NoSplash.splashFactory,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 6),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: selected ? fg : c.muted),
                    const SizedBox(width: Space.s + 2),
                    Expanded(
                      child: Text(label, style: Styles.body.copyWith(fontSize: 14, color: fg, height: 1.3)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.router, required this.title, required this.showAdd, required this.height});
  final GoRouter router;
  final String title;
  final bool showAdd;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const compact = Size(0, 32);
    const pad = EdgeInsets.symmetric(horizontal: Space.m);
    final text = Styles.label;
    final hidden = context.store.prefs.hideAmounts;
    final hasCycle = context.store.hasCycle;
    // Very large text leaves no room for the whole names beside the title.
    final short = !context.fitsColumns;
    return Container(
      key: const ValueKey('toolbar'),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        bottom: false,
        left: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.xl),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Styles.headline),
                  ),
                ),
                if (hasCycle) ...[
                  // Above the navigator, so there is nowhere for a tooltip.
                  IconButton(
                    style: IconButton.styleFrom(minimumSize: const Size(40, 40)),
                    onPressed: context.storeRead.toggleAmounts,
                    icon: Icon(hideAmountsIcon(hidden), size: 19, semanticLabel: hideAmountsLabel(hidden)),
                  ),
                  const SizedBox(width: Space.s),
                ],
                if (showAdd) ...[
                  TapSource(
                    color: c.surface,
                    radius: 8,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: compact,
                        padding: pad,
                        textStyle: text,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => router.push('/entry?kind=income'),
                      icon: const Icon(Icons.south_west_rounded, size: 16),
                      label: Text(short ? 'Income' : 'Record income', semanticsLabel: 'Record income'),
                    ),
                  ),
                  const SizedBox(width: Space.s),
                  TapSource(
                    color: c.pop,
                    radius: 8,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.pop,
                        foregroundColor: c.onPop,
                        minimumSize: compact,
                        padding: pad,
                        textStyle: text,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => router.push('/entry'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(short ? 'Expense' : 'Add expense', semanticsLabel: 'Add expense'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.index, required this.compact, required this.onExpand});
  final int index;

  /// Shrunk to the current tab's icon and a smaller Add button.
  final bool compact;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = context.reduceMotion ? Duration.zero : motionBase;
    final addSize = compact ? 52.0 : 68.0;
    final shadow = [
      BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
    ];
    return Stack(
      children: [
        // Fades the page out behind the full dock only.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: compact ? 0 : 1,
              duration: duration,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.bg.withValues(alpha: 0), c.bg],
                    stops: const [0, 0.5],
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: Space.l),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Space.content),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        label: 'Main navigation',
                        child: LayoutBuilder(
                          builder: (context, box) => Align(
                            alignment: AlignmentDirectional.bottomStart,
                            heightFactor: 1,
                            child: AnimatedContainer(
                              key: const ValueKey('dock'),
                              duration: duration,
                              curve: Curves.easeOutCubic,
                              padding: EdgeInsets.all(compact ? 2 : Space.xs),
                              decoration: BoxDecoration(
                                color: c.dock,
                                borderRadius: BorderRadius.circular(34),
                                boxShadow: shadow,
                              ),
                              // While it changes size the parts may briefly
                              // add up to more than the bar.
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final (i, t) in _tabs.indexed)
                                      _Shrinking(
                                        hidden: compact && i != index,
                                        duration: duration,
                                        child: _DockButton(
                                          tab: t,
                                          selected: i == index,
                                          compact: compact,
                                          width: (box.maxWidth - 2 * Space.xs) / _tabs.length,
                                          onExpand: onExpand,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s),
                    Semantics(
                      key: const ValueKey('dock-add'),
                      button: true,
                      label: 'Add expense',
                      hint: 'Long press to record income',
                      onTap: () => context.push('/entry'),
                      onLongPress: () => context.push('/entry?kind=income'),
                      excludeSemantics: true,
                      child: TapSource(
                        color: c.pop,
                        radius: addSize / 2,
                        child: AnimatedContainer(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          width: addSize,
                          height: addSize,
                          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: shadow),
                          child: Material(
                            color: c.pop,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => context.push('/entry'),
                              onLongPress: () => context.push('/entry?kind=income'),
                              child: Icon(Icons.add_rounded, size: compact ? 28 : 32, color: c.onPop),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Closes [child] up sideways, and takes it out of reach, while [hidden].
class _Shrinking extends StatelessWidget {
  const _Shrinking({required this.hidden, required this.duration, required this.child});
  final bool hidden;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: hidden,
    child: ExcludeSemantics(
      excluding: hidden,
      child: IgnorePointer(
        ignoring: hidden,
        child: ClipRect(
          child: AnimatedAlign(
            alignment: Alignment.center,
            widthFactor: hidden ? 0 : 1,
            duration: duration,
            curve: Curves.easeOutCubic,
            // Gone before the icons crowd together.
            child: AnimatedOpacity(opacity: hidden ? 0 : 1, duration: duration * 0.4, child: child),
          ),
        ),
      ),
    ),
  );
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.tab,
    required this.selected,
    required this.compact,
    required this.width,
    required this.onExpand,
  });
  final _Tab tab;
  final bool selected;
  final bool compact;

  /// Its share of the whole bar.
  final double width;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filled = selected && !compact;
    final fg = filled ? c.onActive : c.onDock;
    final tap = compact ? onExpand : () => context.go(tab.path);
    return Semantics(
      selected: selected,
      button: true,
      label: compact ? '${tab.label}, show all tabs' : tab.label,
      onTap: tap,
      excludeSemantics: true,
      child: Material(
        color: filled ? c.active : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: tap,
          child: AnimatedContainer(
            duration: context.reduceMotion ? Duration.zero : motionBase,
            curve: Curves.easeOutCubic,
            width: compact ? 48 : width,
            height: compact ? 48 : 60,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(selected ? tab.selectedIcon : tab.icon, color: fg, size: 22),
                  if (!compact) ...[
                    const SizedBox(height: 3),
                    Text(
                      tab.label,
                      maxLines: 1,
                      style: geist(12, FontWeight.w500, height: 1.2).copyWith(color: fg),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown above everything when the last save failed: the data is still in
/// memory, and the user can retry or export it.
class SaveErrorBanner extends StatelessWidget {
  const SaveErrorBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final error = store.saveError;
    return Column(
      children: [
        if (error != null)
          Material(
            color: context.colors.danger,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          'Your latest change is not saved on this device. Free some storage, then retry. '
                          'You can also export a backup from Settings.',
                          style: Styles.small.copyWith(color: context.colors.bg),
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: context.colors.bg),
                      onPressed: store.retrySave,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: error != null, child: child),
        ),
      ],
    );
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Page not found',
    eyebrow: '404',
    showBack: false,
    actions: [FilledButton(onPressed: () => context.go('/'), child: const Text('Back to overview'))],
    intro: 'This page may have moved. Your saved plan is still here.',
    children: const [],
  );
}
