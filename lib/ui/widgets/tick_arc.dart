import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// A gauge of ticks bent round its [child], lit for the share of today's
/// amount that is left. With [after], the ticks an expense would use up are
/// half lit. Fills the space it is given. It is a picture of numbers shown
/// beside it, so screen readers skip it.
class TickArc extends StatelessWidget {
  const TickArc({super.key, required this.value, this.after, required this.child});

  /// The share left now, and once the expense being typed is saved, from 0
  /// to 1. Anything outside that range is treated as the nearest end.
  final double value;
  final double? after;
  final Widget child;

  static const ticks = 57;

  /// How many ticks to light for [share]: none only when nothing is left.
  static int lit(double share) {
    if (share.isNaN || share <= 0) return 0;
    return (math.min(share, 1) * ticks).round().clamp(1, ticks);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = lit(value).toDouble();
    final then = after == null ? now : math.min(now, lit(after!).toDouble());
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(now, then)),
      duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, n, child) => CustomPaint(
        painter: _ArcPainter(now: n.dx, then: n.dy, on: c.onHero, off: c.heroTrack),
        child: child,
      ),
      child: CustomSingleChildLayout(
        delegate: const _InArc(),
        // Smaller when the ring is, rather than cut off.
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
  }
}

/// Open at the bottom: from lower left, over the top, to lower right.
const _start = 140 * math.pi / 180;
const _sweep = 260 * math.pi / 180;

/// The largest arc that fits [size], centred in it.
({Offset centre, double radius}) _fit(Size size) {
  final ratio = 1 + math.sin(40 * math.pi / 180);
  final r = math.min(size.width / 2, size.height / ratio);
  return (centre: Offset(size.width / 2, (size.height - r * ratio) / 2 + r), radius: r);
}

double _tickLength(double radius) => radius * 0.135;

class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.now, required this.then, required this.on, required this.off});
  final double now;
  final double then;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final (:centre, :radius) = _fit(size);
    if (radius <= 0) return;
    final paint = Paint()
      ..strokeWidth = radius * 0.027
      ..strokeCap = StrokeCap.round;
    final outer = radius - paint.strokeWidth;
    final half = Color.lerp(off, on, 0.42)!;
    for (var i = 0; i < TickArc.ticks; i++) {
      final direction = Offset.fromDirection(_start + _sweep * i / (TickArc.ticks - 1));
      paint.color = i < then.round() ? on : (i < now.round() ? half : off);
      canvas.drawLine(centre + direction * (outer - _tickLength(radius)), centre + direction * outer, paint);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) => now != old.now || then != old.then || on != old.on || off != old.off;
}

/// Centres the content a little above the middle of the ring, inside it.
class _InArc extends SingleChildLayoutDelegate {
  const _InArc();

  double _inner(Size size) {
    final r = _fit(size).radius;
    return r - _tickLength(r);
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final inner = math.max(0.0, _inner(constraints.biggest));
    return BoxConstraints(maxWidth: inner * 1.72, maxHeight: inner * 1.3);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final (:centre, :radius) = _fit(size);
    return Offset(centre.dx - childSize.width / 2, centre.dy - radius * 0.04 - childSize.height / 2);
  }

  @override
  bool shouldRelayout(_InArc old) => false;
}
