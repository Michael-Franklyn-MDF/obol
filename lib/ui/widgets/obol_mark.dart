import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Paints the Obol mark: a coin in six equal pieces (six obols made a
/// drachma) with today's piece lifted out in [slice].
///
/// The mark is drawn on a 100 unit square fitted to [box]; the coin fills
/// about 64 of it. [simple] joins the five other pieces for use at 32 logical
/// pixels and below, where the gaps would close up. [progress] runs from 0
/// (nothing) to 1 (finished): the pieces are dealt in turn, then today's
/// piece pops out.
///
/// The app and `tool/render_icons_test.dart` both draw with this.
void paintObolMark(
  Canvas canvas,
  Rect box, {
  required Color coin,
  required Color slice,
  bool simple = false,
  double progress = 1,
}) {
  canvas
    ..save()
    ..translate(box.left, box.top)
    ..scale(box.width / 100, box.height / 100);
  if (simple) {
    canvas.translate(-1.6, 2.6);
    _drawPiece(canvas, _sector(math.pi / 3 + 0.07, 2 * math.pi - 0.07), coin, 2);
    canvas.translate(3.4, -5.9);
    _drawPiece(canvas, _sector(0.02, math.pi / 3 - 0.02), slice, 2);
    canvas.restore();
    return;
  }

  // Nudged so the mark looks centred with one piece raised.
  canvas.translate(-1.2, 2);
  double phase(double start, double end) => ((progress - start) / (end - start)).clamp(0.0, 1.0);
  for (var i = 1; i < 6; i++) {
    final start = (i - 1) * 0.11;
    final t = Curves.easeOutCubic.transform(phase(start, start + 0.32));
    if (t == 0) continue;
    canvas
      ..save()
      ..translate(50, 50)
      ..rotate(-(1 - t) * math.pi / 3)
      ..translate(-50, -50);
    _drawPiece(canvas, _piece(i), coin, 2.2, opacity: t);
    canvas.restore();
  }
  final appear = Curves.easeOutCubic.transform(phase(0.52, 0.72));
  if (appear > 0) {
    final lift = Curves.easeOutBack.transform(phase(0.68, 1));
    canvas
      ..translate(50 + 2.5 * lift, 50 - 4.33 * lift)
      ..scale(0.4 + 0.6 * appear)
      ..translate(-50, -50);
    _drawPiece(canvas, _piece(0), slice, 2.2, opacity: appear);
  }
  canvas.restore();
}

const _coinRadius = 31.0;

/// Half the gap between pieces, before the rounded corners are added.
const _halfGap = 2.9;

/// A point at [angle], clockwise from twelve o'clock.
Offset _at(double radius, double angle) =>
    Offset(50 + radius * math.sin(angle), 50 - radius * math.cos(angle));

/// One sixth of the coin, with parallel gaps on both sides. The inner corner
/// is where the two gap edges meet.
Path _piece(int index) {
  final middle = (index + 0.5) * math.pi / 3;
  final edge = math.asin(_halfGap / _coinRadius);
  final start = _at(_coinRadius, middle - math.pi / 6 + edge);
  final end = _at(_coinRadius, middle + math.pi / 6 - edge);
  final inner = _at(2 * _halfGap, middle);
  return Path()
    ..moveTo(start.dx, start.dy)
    ..arcToPoint(end, radius: const Radius.circular(_coinRadius))
    ..lineTo(inner.dx, inner.dy)
    ..close();
}

Path _sector(double from, double to) {
  final start = _at(_coinRadius, from);
  final end = _at(_coinRadius, to);
  return Path()
    ..moveTo(50, 50)
    ..lineTo(start.dx, start.dy)
    ..arcToPoint(end, radius: const Radius.circular(_coinRadius), largeArc: to - from > math.pi)
    ..close();
}

/// Fills [path] and strokes it in the same colour, which rounds its corners.
void _drawPiece(Canvas canvas, Path path, Color color, double rounding, {double opacity = 1}) {
  // Fill and stroke overlap, so a fading piece is flattened first.
  final fading = opacity < 1;
  if (fading) {
    canvas.saveLayer(
      path.getBounds().inflate(rounding),
      Paint()..color = Colors.black.withValues(alpha: opacity),
    );
  }
  canvas
    ..drawPath(path, Paint()..color = color)
    ..drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = rounding
        ..strokeJoin = StrokeJoin.round,
    );
  if (fading) canvas.restore();
}

/// The Obol mark at [size], picking the simple drawing when small.
class ObolMark extends StatelessWidget {
  const ObolMark({super.key, required this.size, required this.coin, this.slice, this.progress});
  final double size;
  final Color coin;

  /// Today's piece; citron unless given.
  final Color? slice;

  /// Animates the mark being dealt; finished when null.
  final Animation<double>? progress;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(coin, slice ?? context.colors.pop, simple: size <= 32, progress: progress),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.coin, this.slice, {required this.simple, this.progress}) : super(repaint: progress);
  final Color coin;
  final Color slice;
  final bool simple;
  final Animation<double>? progress;

  @override
  void paint(Canvas canvas, Size size) => paintObolMark(
    canvas,
    Offset.zero & size,
    coin: coin,
    slice: slice,
    simple: simple,
    progress: progress?.value ?? 1,
  );

  @override
  bool shouldRepaint(_MarkPainter old) =>
      coin != old.coin || slice != old.slice || simple != old.simple || progress != old.progress;
}
