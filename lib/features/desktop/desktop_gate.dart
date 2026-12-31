import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/desktop_store.dart';
import '../../ui/theme/tokens.dart';
import '../shell.dart' show ModalRouteTracker;

const overviewPath = '/overview';

/// Makes the [DesktopStore] available below it; null outside browsers.
class DesktopScope extends InheritedNotifier<DesktopStore> {
  const DesktopScope({super.key, required DesktopStore? desktop, required super.child})
    : super(notifier: desktop);

  static DesktopStore? watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopScope>()?.notifier;

  static DesktopStore? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DesktopScope>()?.notifier;
}

/// Moves between the overview and the app as the window changes size or the
/// user switches. Only main screens give way to the overview: setting up,
/// adding an expense or an open sheet is left to finish first.
class DesktopGate extends StatefulWidget {
  const DesktopGate({super.key, required this.router, required this.modals, required this.child});
  final GoRouter router;

  /// Tells when a sheet or dialog is open.
  final ModalRouteTracker modals;
  final Widget child;

  /// Shorter windows are phones on their side.
  static const minHeight = 480.0;

  /// True in a browser window with room for the overview.
  static bool fits(BuildContext context) =>
      DesktopScope.watch(context) != null && context.isWide && MediaQuery.sizeOf(context).height >= minHeight;

  @override
  State<DesktopGate> createState() => _DesktopGateState();
}

class _DesktopGateState extends State<DesktopGate> {
  static const _main = {'/', '/welcome', '/home', '/activity', '/calendar', '/plan'};
  late final _changes = Listenable.merge([widget.router.routerDelegate, widget.modals]);

  @override
  void initState() {
    super.initState();
    _changes.addListener(_checkAfterFrame);
  }

  @override
  void dispose() {
    _changes.removeListener(_checkAfterFrame);
    super.dispose();
  }

  /// Where to move to, or null to stay. Reads the page on top, which the
  /// address leaves out when it was opened over another.
  String? _target() {
    final pages = widget.router.routerDelegate.currentConfiguration;
    if (DesktopScope.read(context) == null || pages.isEmpty || widget.modals.top != null) return null;
    final wanted = DesktopGate.fits(context) && !DesktopScope.read(context)!.usesApp;
    final path = pages.last.matchedLocation;
    if (wanted && _main.contains(path)) return overviewPath;
    if (!wanted && path.startsWith(overviewPath)) return '/home';
    return null;
  }

  // The router can report while it is building, so look once it is done.
  void _checkAfterFrame() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final target = _target();
        if (target != null) widget.router.go(target);
        setState(() {});
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final moving = _target() != null;
    if (moving) _checkAfterFrame();
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        // Hides the screen being left for the frame it takes to move.
        if (moving) Positioned.fill(child: ColoredBox(color: context.colors.bg)),
      ],
    );
  }
}
