// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_board/src/data/model/protobuf/scribble.pb.dart';
import 'package:open_board/src/module/scribble.notifier.dart';
import 'package:open_board/src/module/scribble_mode.notifier.dart';
import 'package:open_board/src/module/scribble_painter.dart';
import 'package:open_board/src/module/state/drawing_state.dart';
import 'package:open_board/src/module/state/scribble.state.dart';
import 'package:open_board/src/module/widgets/scribble_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final tool in [
    DrawingTool.pen,
    DrawingTool.fixedPen,
    DrawingTool.uniformPen,
  ]) {
    testWidgets(
      'should_paint_latest_pen_point_when_drawing_with_${tool.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final drawingState = DrawingState();
        final previousTool = drawingState.selectedTool.value;
        final previousPointerMode = drawingState.pointerMode.value;
        drawingState.pointerMode.value = .penOnly;
        drawingState.selectedTool.value = tool;
        final notifier = ScribbleNotifier(
          scribble: Scribble(width: 300, height: 400),
        );
        final modeNotifier = ScribbleModeNotifier();
        addTearDown(() {
          drawingState.selectedTool.value = previousTool;
          drawingState.pointerMode.value = previousPointerMode;
          notifier.dispose();
          modeNotifier.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 300,
                height: 400,
                child: ScribbleWidget(
                  notifier: notifier,
                  modeNotifier: modeNotifier,
                  isScribbleEnable: true,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Finder strokePaint({required bool active}) => find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is ScribblePainter &&
              (widget.painter! as ScribblePainter).isActiveLine == active,
        );

        final start = tester.getCenter(find.byType(ScribbleWidget));
        final pen = await tester.startGesture(start, kind: .stylus);
        await tester.pump();
        final firstPoint =
            (notifier.currentState as Drawing).activeLine!.points.single;
        expect(
          strokePaint(active: true),
          paints..path(includes: [Offset(firstPoint.x, firstPoint.y)]),
        );

        await pen.moveTo(start + const Offset(50, 0));
        await tester.pump();
        final tip = (notifier.currentState as Drawing).activeLine!.points.last;
        final tipPosition = Offset(tip.x, tip.y);
        expect(notifier.currentState.scribble.strokes, isEmpty);
        expect(
          strokePaint(active: true),
          paints..path(includes: [tipPosition]),
        );

        if (tool == .uniformPen) {
          await pen.cancel();
        } else {
          await pen.up();
        }
        await tester.pump();
        expect((notifier.currentState as Drawing).activeLine, isNull);
        expect(notifier.currentState.scribble.strokes, hasLength(1));
        expect(
          strokePaint(active: false),
          paints..path(includes: [tipPosition]),
        );
        notifier.undo();
        expect(notifier.currentState.scribble.strokes, isEmpty);
        notifier.redo();
        expect(notifier.currentState.scribble.strokes, hasLength(1));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  }
}
