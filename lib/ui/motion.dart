import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'splash_scope.dart';
import 'theme/tokens.dart';

// Obol's motion: pages, sheets and dialogs grow from what was tapped
// ([GrowSurface]), and a tab's sections rise into place ([RiseScope]).

const _growIn = Duration(milliseconds: 460);
const _growOut = Duration(milliseconds: 360);
const _growCurve = Cubic(0.35, 0, 0.1, 1);

/// Where something was opened from: its place on screen, colour and corners.
class TapOrigin {
  TapOrigin._(this._rect, this.color, this.radius, [this._source]);

  final Rect _rect;

  /// Null when the tap was not on a [TapSource].
  final Color? color;
  final double radius;
  final BuildContext? _source;

  /// The place now, in global coordinates: the list may have scrolled or
  /// changed since the tap. Falls back to where it was if it is gone.
  Rect get rect => _source != null && _source.mounted ? _globalRect(_source) ?? _rect : _rect;

  static TapOrigin? _last;
  static final _sinceTap = Stopwatch();

  static void _press(TapOrigin origin) {
    _last = origin;
    _sinceTap
      ..reset()
      ..start();
  }

  /// The tap that is opening something now, once. Null if nothing was just
  /// tapped (keyboard, screen reader, deep link), so callers can fall back.
  static TapOrigin? take() {
    final origin = _sinceTap.elapsedMilliseconds < 1000 ? _last : null;
    _last = null;
    return origin;
  }
}

Rect? _globalRect(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
}

/// Marks [child] as something pages can grow from, with the [color] and
/// [radius] it is drawn with.
class TapSource extends StatelessWidget {
  const TapSource({super.key, required this.color, required this.radius, required this.child});
  final Color color;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _TapTracker.claim(e, _globalRect(context), color, radius, context),
    child: child,
  );
}

/// Remembers the last tap under it. A tap on a [TapSource] keeps that
/// shape; any other tap becomes a small circle under the finger.
class TapTracker extends StatelessWidget {
  const TapTracker({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) =>
        _TapTracker.claim(e, Rect.fromCircle(center: e.position, radius: 24), null, 24, null),
    // A long press may open something well after the finger went down.
    onPointerUp: (_) => TapOrigin._sinceTap.reset(),
    child: child,
  );
}

abstract final class _TapTracker {
  static Duration? _time;
  static int? _pointer;

  /// Listeners hear a tap innermost first, so the first to claim it wins.
  static void claim(PointerDownEvent e, Rect? rect, Color? color, double radius, BuildContext? source) {
    if (rect == null || (_pointer == e.pointer && _time == e.timeStamp)) return;
    _pointer = e.pointer;
    _time = e.timeStamp;
    TapOrigin._press(TapOrigin._(rect, color, radius, source));
  }
}

/// A full page that grows from what was tapped, and folds back into it.
CustomTransitionPage<void> growPage(GoRouterState state, Widget child, {bool fullscreenDialog = false}) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: state.extra,
      fullscreenDialog: fullscreenDialog,
      transitionDuration: _growIn,
      reverseTransitionDuration: _growOut,
      transitionsBuilder: (context, animation, _, child) => GrowSurface(
        animation: animation,
        color: context.colors.bg,
        folds: true,
        child: fullscreenDialog ? child : _EdgeSwipeBack(child: child),
      ),
      child: child,
    );

/// iOS habit: a swipe in from the left edge goes back.
class _EdgeSwipeBack extends StatefulWidget {
  const _EdgeSwipeBack({required this.child});
  final Widget child;

  @override
  State<_EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<_EdgeSwipeBack> {
  double _distance = 0;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) => _distance = 0,
            onHorizontalDragUpdate: (d) => _distance += d.primaryDelta ?? 0,
            onHorizontalDragEnd: (d) {
              if (_distance > 60 || (d.primaryVelocity ?? 0) > 500) Navigator.maybePop(context);
            },
          ),
        ),
      ],
    );
  }
}

/// Opens [builder] over the page as a popup whose surface is a
/// [GrowSurface] driven by the route's own animation.
class GrowPopupRoute<T> extends PopupRoute<T> {
  GrowPopupRoute({required this.builder, required this.barrierLabel, super.settings});
  final Widget Function(BuildContext context, Animation<double> animation) builder;

  @override
  final String barrierLabel;
  @override
  Color get barrierColor => Colors.black54;
  @override
  bool get barrierDismissible => true;
  @override
  Duration get transitionDuration => _growIn;
  @override
  Duration get reverseTransitionDuration => _growOut;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> _) =>
      builder(context, animation);
}

/// Draws [child] growing out of the tapped element: the element's shape and
/// colour open up to the child's own place while its content fades in.
///
/// With reduced motion, or when nothing was tapped, the child fades in.
class GrowSurface extends StatefulWidget {
  const GrowSurface({
    super.key,
    required this.animation,
    required this.color,
    this.borderRadius = BorderRadius.zero,
    this.folds = false,
    required this.child,
  });
  final Animation<double> animation;

  /// Whether it closes by shrinking whole, for pages, rather than by the way
  /// it opened.
  final bool folds;

  /// The child's own background, reached at the end.
  final Color color;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  State<GrowSurface> createState() => _GrowSurfaceState();
}

class _GrowSurfaceState extends State<GrowSurface> {
  final TapOrigin? _origin = TapOrigin.take();
  late CurvedAnimation _grow;
  late CurvedAnimation _content;
  late CurvedAnimation _folded;
  bool _folding = false;

  @override
  void initState() {
    super.initState();
    _curve();
  }

  @override
  void didUpdateWidget(GrowSurface old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_onStatus);
      _grow.dispose();
      _content.dispose();
      _folded.dispose();
      _curve();
    }
  }

  void _curve() {
    _grow = CurvedAnimation(parent: widget.animation, curve: _growCurve, reverseCurve: _growCurve.flipped);
    _content = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.25, 0.75, curve: Curves.easeOut),
      reverseCurve: const Interval(0.45, 1),
    );
    // Whole until it is nearly back in place.
    _folded = CurvedAnimation(parent: widget.animation, curve: const Interval(0.42, 0.62));
    widget.animation.addStatusListener(_onStatus);
  }

  /// A page closed while still opening goes back the way it came.
  void _onStatus(AnimationStatus status) {
    final folding =
        widget.folds && status == AnimationStatus.reverse && (_folding || widget.animation.value > 0.95);
    if (folding != _folding && status != AnimationStatus.dismissed) setState(() => _folding = folding);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _grow.dispose();
    _content.dispose();
    _folded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plain = context.reduceMotion || _origin == null;
    // One tree shape either way, so the page keeps its state if the setting
    // changes while it is open.
    return _GrowBox(
      animation: _grow,
      origin: plain ? null : _origin,
      color: widget.color,
      borderRadius: widget.borderRadius,
      folding: _folding,
      child: FadeTransition(
        opacity: plain ? widget.animation : (_folding ? _folded : _content),
        child: widget.child,
      ),
    );
  }
}

class _GrowBox extends SingleChildRenderObjectWidget {
  const _GrowBox({
    required this.animation,
    required this.origin,
    required this.color,
    required this.borderRadius,
    required this.folding,
    super.child,
  });
  final Animation<double> animation;
  final TapOrigin? origin;
  final Color color;
  final BorderRadius borderRadius;
  final bool folding;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGrow(animation, origin, color, borderRadius, folding);

  @override
  void updateRenderObject(BuildContext context, _RenderGrow box) => box
    ..animation = animation
    ..origin = origin
    ..color = color
    ..borderRadius = borderRadius
    ..folding = folding;
}

/// Lays the child out in its final place and only paints it differently, so
/// a page is laid out once and taps already land where they should.
class _RenderGrow extends RenderProxyBox {
  _RenderGrow(this._animation, this._origin, this._color, this._borderRadius, this._folding);

  Animation<double> _animation;
  set animation(Animation<double> value) {
    if (value == _animation) return;
    if (attached) _animation.removeListener(markNeedsPaint);
    _animation = value;
    if (attached) _animation.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  TapOrigin? _origin;
  set origin(TapOrigin? value) {
    if (value == _origin) return;
    _origin = value;
    markNeedsPaint();
  }

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  BorderRadius _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  bool _folding;
  set folding(bool value) {
    if (value == _folding) return;
    _folding = value;
    markNeedsPaint();
  }

  final _clip = LayerHandle<ClipRRectLayer>();
  final _scale = LayerHandle<TransformLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    _scale.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final origin = _origin;
    final t = _animation.value;
    if (origin == null || t >= 1) {
      _clip.layer = null;
      _scale.layer = null;
      super.paint(context, offset);
      return;
    }
    final toLocal = Matrix4.tryInvert(getTransformTo(null));
    if (toLocal == null) return;
    final from = MatrixUtils.transformRect(toLocal, origin.rect);
    final rect = Rect.lerp(from, Offset.zero & size, t)!;
    final radius = BorderRadius.lerp(BorderRadius.circular(origin.radius), _borderRadius, t)!;
    // The shape fades at the very end of closing, so what was tapped is
    // back in view before the surface has gone.
    // Folding, a page keeps its own colour until it is small.
    final tone = _folding ? (t / 0.3).clamp(0.0, 1.0) : t;
    final color = Color.lerp(origin.color ?? _color, _color, tone)!.withValues(alpha: math.min(1, t / 0.08));
    final shape = radius.toRRect(rect);
    context.canvas.drawRRect(shape.shift(offset), Paint()..color = color);
    _clip.layer = context.pushClipRRect(needsCompositing, offset, rect, shape, (context, offset) {
      if (_folding) {
        final scale = rect.width / size.width;
        _scale.layer = context.pushTransform(
          needsCompositing,
          offset,
          Matrix4.identity()
            ..translateByDouble(rect.left, rect.top, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1),
          super.paint,
          oldLayer: _scale.layer,
        );
      } else {
        // The content's top edge travels with the shape.
        _scale.layer = null;
        super.paint(context, offset + Offset(0, rect.top));
      }
    }, oldLayer: _clip.layer);
  }
}

/// Plays the arrival of a tab: each [Rise] inside comes up in turn. Runs
/// once, when the tab opens, so rows scrolled to later are simply there.
class RiseScope extends StatefulWidget {
  const RiseScope({super.key, required this.child});
  final Widget child;

  @override
  State<RiseScope> createState() => _RiseScopeState();
}

class _RiseScopeState extends State<RiseScope> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  SplashController? _splash;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final splash = SplashScope.maybeOf(context);
    if (context.reduceMotion) {
      _controller.value = 1;
    } else if (splash != null && !splash.leaving) {
      // Wait under the splash until it starts to clear.
      _splash = splash..addListener(_onSplash);
    } else {
      _controller.forward();
    }
  }

  void _onSplash() {
    if (!_splash!.leaving) return;
    _splash!.removeListener(_onSplash);
    _controller.forward();
  }

  @override
  void dispose() {
    _splash?.removeListener(_onSplash);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _RiseProgress(animation: _controller, underSplash: _splash != null, child: widget.child);
}

class _RiseProgress extends InheritedWidget {
  const _RiseProgress({required this.animation, required this.underSplash, required super.child});
  final Animation<double> animation;
  final bool underSplash;

  @override
  bool updateShouldNotify(_RiseProgress old) => animation != old.animation || underSplash != old.underSplash;
}

/// One section of a tab, [index]th to rise. Does nothing outside a
/// [RiseScope].
class Rise extends StatelessWidget {
  const Rise(this.index, {super.key, this.splashTarget = false, required this.child});
  final int index;

  /// The section the splash turns into; it is already in place by then.
  final bool splashTarget;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RiseProgress>();
    if (scope == null || (splashTarget && scope.underSplash)) return child;
    final start = math.min(index, 7) * 0.065;
    final t = scope.animation.drive(
      CurveTween(curve: Interval(start, start + 0.5, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(
        animation: t,
        builder: (context, child) => Transform.translate(offset: Offset(0, 22 * (1 - t.value)), child: child),
        child: child,
      ),
    );
  }
}
