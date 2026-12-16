/// Draws the Apple Pencil stroke in progress with PencilKit over a Flutter
/// canvas on iPad.
///
/// Flutter keeps receiving every touch, so the app records the stroke exactly as
/// before. While the pen is down, PencilKit shows it; once the app has painted
/// the finished stroke, [PencilLiveInk.commit] removes the PencilKit ink.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// A rectangle where the pen writes, and the ink to draw there.
@immutable
final class PencilInkRegion {
  /// Creates a writing region.
  const PencilInkRegion({
    required this.bounds,
    required this.color,
    required this.width,
    this.pressureSensitive = true,
  });

  /// The region in global logical pixels, including any zoom, for example
  /// `MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size)`.
  final Rect bounds;

  /// The ink color.
  final Color color;

  /// The line width on screen, in logical pixels.
  final double width;

  /// Whether the line width follows pen pressure and speed. When false, the
  /// line keeps one width (the monoline ink, iPadOS 17 and later).
  final bool pressureSensitive;

  @override
  bool operator ==(Object other) =>
      other is PencilInkRegion &&
      other.bounds == bounds &&
      other.color == color &&
      other.width == width &&
      other.pressureSensitive == pressureSensitive;

  @override
  int get hashCode => Object.hash(bounds, color, width, pressureSensitive);

  @override
  String toString() =>
      'PencilInkRegion($bounds, $color, width: $width, '
      'pressureSensitive: $pressureSensitive)';
}

/// The PencilKit ink layer above the app's Flutter view. Use [instance].
///
/// On iPhone and on other platforms [claim] returns false and nothing else
/// happens.
final class PencilLiveInk {
  /// Creates a separate controller, for tests.
  @visibleForTesting
  PencilLiveInk({
    MethodChannel channel = const MethodChannel('pencil_live_ink'),
  }) : _channel = channel;

  /// The controller of the app.
  static final PencilLiveInk instance = PencilLiveInk();

  static bool get _isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  final MethodChannel _channel;
  // The native side keeps one canvas per region and finds it by this id.
  final Map<Object, ({int id, PencilInkRegion region})> _regions = {};
  final Set<int> _claimed = {};
  int _nextId = 0;
  bool _isReady = false;
  bool _isSendScheduled = false;
  bool _isListening = false;

  /// Sets the writing region of [owner], or removes it when [region] is null.
  ///
  /// Call it again when the canvas moves, zooms or changes its ink; unchanged
  /// regions are not sent again.
  void setRegion(Object owner, PencilInkRegion? region) {
    if (!_isIOS) return;
    final current = _regions[owner];
    if (current?.region == region) return;
    if (region == null) {
      _regions.remove(owner);
    } else {
      _listen();
      _regions[owner] = (id: current?.id ?? _nextId++, region: region);
    }
    if (_isSendScheduled) return;
    _isSendScheduled = true;
    scheduleMicrotask(_sendRegions);
  }

  /// Takes over the pen contact [pointer] that starts at [position], in global
  /// logical pixels. Call it synchronously in your pointer down handler.
  ///
  /// Returns true when PencilKit draws this contact: record the stroke, but do
  /// not paint it until it ends. Returns false when the position is outside
  /// every region or the native layer is not ready yet.
  ///
  /// The ink of contacts that are not claimed, such as a tap on a toolbar over
  /// a region, is removed at once.
  bool claim(int pointer, Offset position) {
    if (!_isReady || !_isInRegion(position)) return false;
    _claimed.add(pointer);
    return true;
  }

  /// Removes the PencilKit ink. Call it once the finished stroke is on screen.
  ///
  /// While the next stroke is being drawn the ink stays, and the commit of that
  /// stroke removes both.
  void commit() {
    if (_isIOS) unawaited(_invoke<void>('commit'));
  }

  /// Cancels the stroke PencilKit is drawing and removes the ink, for example
  /// when the stroke is cancelled or replaced with a straight line.
  void discard() {
    if (_isIOS) unawaited(_invoke<void>('discard'));
  }

  /// Stops listening to pointer events. Only tests need it.
  @visibleForTesting
  void dispose() {
    if (!_isListening) return;
    _isListening = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
  }

  void _listen() {
    if (_isListening) return;
    _isListening = true;
    // Global routes run after the hit-tested widgets, so claim() comes first.
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent &&
        event.kind == PointerDeviceKind.stylus &&
        !_claimed.contains(event.pointer) &&
        _isInRegion(event.position)) {
      discard();
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _claimed.remove(event.pointer);
    }
  }

  // PencilKit draws only the contacts that start inside a region.
  bool _isInRegion(Offset position) =>
      _regions.values.any((entry) => entry.region.bounds.contains(position));

  Future<void> _sendRegions() async {
    _isSendScheduled = false;
    final isReady = await _invoke<bool>('update', {
      'regions': [
        for (final (:id, :region) in _regions.values)
          <String, Object>{
            'id': id,
            'x': region.bounds.left,
            'y': region.bounds.top,
            'width': region.bounds.width,
            'height': region.bounds.height,
            'color': region.color.toARGB32(),
            'lineWidth': region.width,
            'monoline': !region.pressureSensitive,
          },
      ],
    });
    _isReady = isReady ?? false;
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('pencil_live_ink: $method failed: $error');
      return null;
    }
  }
}
