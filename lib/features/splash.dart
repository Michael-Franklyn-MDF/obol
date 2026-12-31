import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/splash_scope.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/obol_mark.dart';

/// The opening animation, once per launch: the coin is dealt piece by
/// piece on navy, then the navy shrinks into Home's "Safe to spend" card.
/// A tap skips to the end. With reduced motion it is not shown.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with TickerProviderStateMixin {
  final _splash = SplashController();
  final _stage = GlobalKey();
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));
  late final _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 680));
  bool _started = false;
  bool _done = false;

  /// Where the navy ends up; null fades it out instead (no card, as on the
  /// welcome screen).
  Rect? _card;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _done = true;
      _splash.leave();
      return;
    }
    _play();
  }

  /// The first frames of a launch are slow, and an animation started with
  /// them would skip its opening. Waits for them to be drawn.
  Future<void> _play() async {
    for (var i = 0; i < 3; i++) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted || _splash.leaving) return;
    await _enter.forward();
    _leave();
  }

  void _leave() {
    if (!mounted || _splash.leaving) return;
    final card = _splash.target?.findRenderObject();
    final stage = _stage.currentContext?.findRenderObject();
    if (card is RenderBox && card.attached && card.hasSize && stage is RenderBox) {
      _card = card.localToGlobal(Offset.zero, ancestor: null) - stage.localToGlobal(Offset.zero) & card.size;
    }
    _splash.leave();
    setState(() {});
    _exit.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    _exit.dispose();
    _splash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SplashScope(
    controller: _splash,
    child: Stack(
      key: _stage,
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_done)
          ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _leave,
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light,
                child: LayoutBuilder(builder: (context, box) => _stageFor(context, box.biggest)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _stageFor(BuildContext context, Size size) {
    final c = context.colors;
    final card = _card;
    final corner = context.isWide ? Radii.desktopHero : Radii.hero;
    return AnimatedBuilder(
      animation: _exit,
      builder: (context, stage) {
        final t = const Interval(0.1, 0.8, curve: Cubic(0.6, 0, 0.1, 1)).transform(_exit.value);
        final full = Offset.zero & size;
        // The card's own contents show through as the navy lands on it.
        final opacity = card == null
            ? 1 - Curves.easeOut.transform(_exit.value)
            : 1 - const Interval(0.76, 1).transform(_exit.value);
        return Opacity(
          opacity: opacity,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.lerp(full, card ?? full, t)!,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.lerp(Brand.navy, card == null ? Brand.navy : c.hero, t),
                    borderRadius: BorderRadius.circular(card == null ? 0 : corner * t),
                  ),
                ),
              ),
              Positioned.fill(
                child: Opacity(
                  opacity: 1 - const Interval(0, 0.35, curve: Curves.easeIn).transform(_exit.value),
                  child: Transform.translate(offset: Offset(0, -40 * _exit.value), child: stage),
                ),
              ),
            ],
          ),
        );
      },
      // Above the pages there is no Material to supply a text style.
      child: Material(
        type: MaterialType.transparency,
        child: _Lockup(animation: _enter),
      ),
    );
  }
}

/// The mark, name and line, arriving in turn.
class _Lockup extends StatelessWidget {
  const _Lockup({required this.animation});
  final Animation<double> animation;

  Widget _arrive(double start, Widget child) {
    final t = animation.drive(CurveTween(curve: Interval(start, start + 0.28, curve: Curves.easeOutCubic)));
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(
        animation: t,
        builder: (context, child) => Transform.translate(offset: Offset(0, 14 * (1 - t.value)), child: child),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ObolMark(
            size: 230,
            coin: Brand.paper,
            slice: Brand.citron,
            progress: animation.drive(CurveTween(curve: const Interval(0, 0.74))),
          ),
          Transform.translate(
            offset: const Offset(0, -16),
            child: Column(
              children: [
                _arrive(
                  0.5,
                  Text(
                    'Obol',
                    style: geist(
                      38,
                      FontWeight.w600,
                      height: 1.1,
                      letterSpacing: -1.7,
                    ).copyWith(color: Colors.white),
                  ),
                ),
                const SizedBox(height: Space.s),
                _arrive(0.58, Text('Daily clarity', style: Styles.body.copyWith(color: Brand.mist))),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
