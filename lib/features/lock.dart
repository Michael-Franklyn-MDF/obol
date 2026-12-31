import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_lock.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/common.dart';
import '../ui/widgets/obol_mark.dart';

/// Makes the [AppLock] available below it; null where there is no phone lock
/// to use, as in browsers.
class LockScope extends InheritedWidget {
  const LockScope({super.key, required this.lock, required super.child});
  final AppLock? lock;

  static AppLock? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LockScope>()?.lock;

  @override
  bool updateShouldNotify(LockScope old) => lock != old.lock;
}

/// Covers the app while it is locked. The page underneath is kept as it was,
/// with anything half typed, but can't be seen, read out or used.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.lock, required this.child});
  final AppLock lock;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  /// Nothing is built until the first unlock, so the opening animation plays
  /// after it.
  late bool _opened = !widget.lock.locked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.lock.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.lock.unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.lock.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() => _opened |= !widget.lock.locked);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => widget.lock.onLifecycle(state);

  /// While locked, Back leaves the app rather than moving the page underneath.
  @override
  Future<bool> didPopRoute() async {
    if (!widget.lock.locked) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.lock.locked;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_opened)
          Offstage(
            offstage: locked,
            child: ExcludeFocus(
              excluding: locked,
              child: TickerMode(enabled: !locked, child: widget.child),
            ),
          ),
        if (locked) _LockScreen(lock: widget.lock),
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.lock});
  final AppLock lock;

  @override
  Widget build(BuildContext context) {
    final problem = switch (lock.lastTry) {
      AuthOutcome.tooManyTries => 'Too many tries. Wait a little, then try again.',
      AuthOutcome.failed => 'That didn’t work. Try again.',
      _ => null,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Brand.navy,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  children: [
                    const ExcludeSemantics(
                      child: ObolMark(size: 132, coin: Brand.paper, slice: Brand.citron),
                    ),
                    const SizedBox(height: Space.xl),
                    Semantics(
                      header: true,
                      child: Text(
                        'Obol is locked',
                        textAlign: TextAlign.center,
                        style: Styles.title.copyWith(color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: Space.s),
                    Semantics(
                      liveRegion: problem != null,
                      child: Text(
                        problem ?? 'Use your fingerprint, face or phone PIN.',
                        textAlign: TextAlign.center,
                        style: Styles.body.copyWith(color: Brand.mist),
                      ),
                    ),
                    const SizedBox(height: Space.xxl),
                    SizedBox(
                      width: double.infinity,
                      child: PopButton(onPressed: lock.unlock, child: const Text('Unlock')),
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
