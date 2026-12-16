import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pencil_live_ink/pencil_live_ink.dart';

const _channel = MethodChannel('pencil_live_ink');

const _region = PencilInkRegion(
  bounds: Rect.fromLTWH(10, 20, 300, 400),
  color: Color(0xFF1E40AF),
  width: 1.5,
  pressureSensitive: false,
);

void main() {
  final calls = <MethodCall>[];
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  setUp(() {
    calls.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return call.method == 'update' ? true : null;
        });
  });

  List<String> methods() => [for (final call in calls) call.method];

  List<Object?> sentRegions() =>
      (calls.last.arguments as Map<Object?, Object?>)['regions']!
          as List<Object?>;

  PencilLiveInk createInk() {
    final ink = PencilLiveInk();
    addTearDown(ink.dispose);
    return ink;
  }

  testWidgets('sends changed regions only', (tester) async {
    createInk()
      ..setRegion('page', _region)
      ..setRegion('page', _region);
    await tester.pump();

    expect(methods(), ['update']);
    expect(sentRegions(), [
      {
        'id': 0,
        'x': 10.0,
        'y': 20.0,
        'width': 300.0,
        'height': 400.0,
        'color': 0xFF1E40AF,
        'lineWidth': 1.5,
        'monoline': true,
      },
    ]);
  }, variant: ios);

  testWidgets('claims only contacts inside a region the layer draws', (
    tester,
  ) async {
    final ink = createInk()..setRegion('page', _region);
    // The native layer has not answered yet.
    expect(ink.claim(1, const Offset(50, 50)), isFalse);
    await tester.pump();

    expect(ink.claim(2, const Offset(50, 50)), isTrue);
    expect(ink.claim(3, const Offset(5, 5)), isFalse);
    ink.setRegion('page', null);
    expect(ink.claim(4, const Offset(50, 50)), isFalse);
    await tester.pump();
  }, variant: ios);

  testWidgets('keeps the id of an owner and drops removed regions', (
    tester,
  ) async {
    final ink = createInk()
      ..setRegion('left', _region)
      ..setRegion('right', _region);
    await tester.pump();

    ink
      ..setRegion(
        'right',
        const PencilInkRegion(
          bounds: Rect.fromLTWH(400, 20, 300, 400),
          color: Color(0xFF000000),
          width: 2,
        ),
      )
      ..setRegion('left', null);
    await tester.pump();

    final region = sentRegions().single! as Map<Object?, Object?>;
    expect(region['id'], 1);
    expect(region['x'], 400.0);
    expect(region['monoline'], isFalse);
  }, variant: ios);

  testWidgets('discards unclaimed pen contacts inside a region', (
    tester,
  ) async {
    final ink = createInk()..setRegion('page', _region);
    await tester.pump();
    await tester.pumpWidget(
      Listener(
        onPointerDown: (event) {
          if (event.pointer == 1) ink.claim(event.pointer, event.position);
        },
        child: const ColoredBox(color: Color(0xFFFFFFFF)),
      ),
    );
    calls.clear();

    final stroke = await tester.startGesture(
      const Offset(50, 50),
      kind: PointerDeviceKind.stylus,
      pointer: 1,
    );
    await stroke.up();
    final finger = await tester.startGesture(const Offset(50, 50), pointer: 2);
    await finger.up();
    // Nothing is drawn outside the regions, so nothing is removed.
    final outside = await tester.startGesture(
      const Offset(5, 5),
      kind: PointerDeviceKind.stylus,
      pointer: 3,
    );
    await outside.up();
    expect(methods(), isEmpty);

    final tap = await tester.startGesture(
      const Offset(50, 50),
      kind: PointerDeviceKind.stylus,
      pointer: 4,
    );
    await tap.up();
    expect(methods(), ['discard']);
  }, variant: ios);

  testWidgets('does nothing on other platforms', (tester) async {
    final ink = createInk()
      ..setRegion('page', _region)
      ..commit()
      ..discard();
    await tester.pump();

    expect(ink.claim(1, const Offset(50, 50)), isFalse);
    expect(methods(), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
