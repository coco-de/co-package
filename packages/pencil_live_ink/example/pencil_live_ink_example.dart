/// A drawing board whose strokes PencilKit shows while the pen is down.
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:pencil_live_ink/pencil_live_ink.dart';

/// Starts the example.
void main() => runApp(
  const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(color: Color(0xFFFFFFFF), child: _Board()),
  ),
);

const _color = Color(0xFF1E40AF);
const _width = 3.0;

class _Board extends StatefulWidget {
  const _Board();

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  final _ink = PencilLiveInk.instance;
  final _canvas = GlobalKey();
  final _strokes = <List<Offset>>[];
  // The stroke PencilKit shows; the app does not paint it until the pen lifts.
  List<Offset>? _hidden;

  @override
  void dispose() {
    _ink.setRegion(this, null);
    super.dispose();
  }

  void _reportRegion() {
    final box = _canvas.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    _ink.setRegion(
      this,
      PencilInkRegion(
        bounds: MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
        color: _color,
        width: _width,
        pressureSensitive: false,
      ),
    );
  }

  void _onDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.stylus) return;
    final stroke = [event.localPosition];
    setState(() {
      _strokes.add(stroke);
      if (_ink.claim(event.pointer, event.position)) _hidden = stroke;
    });
  }

  void _onMove(PointerMoveEvent event) {
    if (event.kind != PointerDeviceKind.stylus) return;
    setState(() => _strokes.last.add(event.localPosition));
  }

  void _onUp(PointerUpEvent event) {
    if (_hidden == null) return;
    setState(() => _hidden = null);
    // Remove the PencilKit ink after Flutter has put the stroke on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Timer(const Duration(milliseconds: 50), _ink.commit);
    });
  }

  void _onCancel(PointerCancelEvent event) {
    if (_hidden == null) return;
    _ink.discard();
    setState(() {
      _strokes.remove(_hidden);
      _hidden = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportRegion());

    return SafeArea(
      child: Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onCancel,
        child: CustomPaint(
          key: _canvas,
          painter: _StrokePainter(_strokes, _hidden),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes, this.hidden);

  final List<List<Offset>> strokes;
  final List<Offset>? hidden;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _color
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final points in strokes) {
      if (identical(points, hidden)) continue;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}
