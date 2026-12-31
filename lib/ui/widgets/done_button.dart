import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// A main button that says a save worked by itself: it closes up into a
/// circle, draws a tick, and then calls [onDone] to leave.
///
/// The saving happens at once in [onSave], so nothing is lost by leaving
/// early. It returns false when there was something to put right first.
class DoneButton extends StatefulWidget {
  const DoneButton({
    super.key,
    required this.label,
    required this.doneLabel,
    required this.onSave,
    required this.onDone,
    this.style,
  });
  final String label;

  /// What screen readers hear once it is saved.
  final String doneLabel;
  final bool Function() onSave;

  /// Not called if the page has been left in the meantime.
  final VoidCallback onDone;
  final ButtonStyle? style;

  @override
  State<DoneButton> createState() => _DoneButtonState();
}

class _DoneButtonState extends State<DoneButton> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
    // With reduced motion the tick is still shown for a moment, but still.
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _press() async {
    if (_done || !widget.onSave()) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() => _done = true);
    await _controller.forward().orCancel.catchError((_) {});
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = context.reduceMotion;
    final button = FilledButton(
      style: widget.style,
      onPressed: _press,
      child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
    // The button keeps its place in the layout and the tick is drawn over it.
    return Semantics(
      container: _done,
      liveRegion: _done,
      label: _done ? widget.doneLabel : null,
      child: CustomPaint(
        foregroundPainter: _done
            ? _DonePainter(
                animation: still ? const AlwaysStoppedAnimation(1) : _controller,
                from: c.accent,
                fill: c.pop,
                tick: c.onPop,
                burst: Theme.of(context).brightness == Brightness.dark ? c.pop : c.onTint,
                corner: context.isWide ? Radii.desktopControl : Radii.pill,
              )
            : null,
        child: ExcludeSemantics(
          excluding: _done,
          child: IgnorePointer(
            ignoring: _done,
            child: Opacity(opacity: _done ? 0 : 1, child: button),
          ),
        ),
      ),
    );
  }
}

class _DonePainter extends CustomPainter {
  _DonePainter({
    required this.animation,
    required this.from,
    required this.fill,
    required this.tick,
    required this.burst,
    required this.corner,
  }) : super(repaint: animation);
  final Animation<double> animation;
  final Color from;
  final Color fill;
  final Color tick;
  final Color burst;
  final double corner;

  static double _part(double t, double begin, double end, Curve curve) =>
      curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final centre = size.center(Offset.zero);
    final close = _part(t, 0, 0.36, Curves.easeInOutCubicEmphasized);
    final draw = _part(t, 0.3, 0.56, Curves.easeOutCubic);
    // A small bounce as the tick lands.
    final pop = 1 + 0.1 * math.sin(math.pi * _part(t, 0.34, 0.62, Curves.easeOut));
    final height = size.height * pop;
    final width = size.width + (height - size.width) * close;
    final radius = math.min(corner, size.height / 2) * (1 - close) + height / 2 * close;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centre, width: width, height: height),
        Radius.circular(radius),
      ),
      Paint()..color = Color.lerp(from, fill, close)!,
    );

    // Obol's gauge ticks, thrown outwards.
    final out = _part(t, 0.4, 0.8, Curves.easeOutCubic);
    if (out > 0 && out < 1) {
      final paint = Paint()
        ..color = burst.withValues(alpha: 1 - out)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      final near = size.height * (0.56 + 0.26 * out);
      for (var i = 0; i < 12; i++) {
        final way = Offset.fromDirection(i * math.pi / 6 - math.pi / 2);
        canvas.drawLine(centre + way * near, centre + way * (near + 7 * (1 - out) + 1), paint);
      }
    }
    paintTick(canvas, centre, size.height * 0.46, draw, tick);
  }

  @override
  bool shouldRepaint(_DonePainter old) => true;
}

/// Draws the first [progress] of a tick [size] wide around [centre].
void paintTick(Canvas canvas, Offset centre, double size, double progress, Color color) {
  if (progress <= 0) return;
  final path = Path()
    ..moveTo(centre.dx - size * 0.42, centre.dy + size * 0.03)
    ..lineTo(centre.dx - size * 0.12, centre.dy + size * 0.32)
    ..lineTo(centre.dx + size * 0.42, centre.dy - size * 0.3);
  final line = path.computeMetrics().single;
  canvas.drawPath(
    line.extractPath(0, line.length * progress),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, size * 0.14)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
}

/// A small tick that draws itself when it appears.
class DrawnTick extends StatelessWidget {
  const DrawnTick({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: context.reduceMotion ? 1 : 0, end: 1),
    duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
    curve: Curves.easeInOutCubic,
    builder: (context, t, _) => CustomPaint(
      size: Size.square(size),
      painter: _TickPainter(t, IconTheme.of(context).color ?? context.colors.text),
    ),
  );
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.progress, this.color);
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintTick(canvas, size.center(Offset.zero), size.width * 0.8, progress, color);

  @override
  bool shouldRepaint(_TickPainter old) => progress != old.progress || color != old.color;
}
