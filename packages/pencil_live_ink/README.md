# pencil_live_ink

Draws the Apple Pencil stroke in progress with PencilKit over a Flutter canvas
on iPad. Your app keeps recording the stroke from Flutter pointer events, so
storage, undo and rendering of finished strokes stay as they are.

A stroke drawn by Flutter reaches the screen a few frames after the pen moves.
PencilKit renders the stroke in progress with predicted touches and its own
low-latency path, the same way Apple's apps do.

## Requirements

- iPad with Apple Pencil, iPadOS 15 or later. The constant-width ink needs
  iPadOS 17; older versions fall back to the pen ink.
- On iPhone and on other platforms every call does nothing, so one code path
  works everywhere.

## Usage

```dart
final ink = PencilLiveInk.instance;

// After each frame: where the pen writes, in global logical pixels.
ink.setRegion(
  this,
  PencilInkRegion(bounds: canvasRect, color: color, width: onScreenWidth),
);

// Pointer down (stylus). True: PencilKit draws this stroke, so don't paint it.
final hidden = ink.claim(event.pointer, event.position);

// Pointer up: paint the stroke, then remove the PencilKit ink.
WidgetsBinding.instance.addPostFrameCallback((_) {
  Timer(const Duration(milliseconds: 50), ink.commit);
});

// Pointer cancel, or the stroke changed shape (e.g. straightened):
ink.discard();
```

[`example/pencil_live_ink_example.dart`](example/pencil_live_ink_example.dart)
is a complete drawing board.

- `setRegion` sends only changed regions. Call it again when the canvas moves,
  zooms or changes its ink, and with `null` when it goes away, is covered by a
  dialog or another route, or stops taking pen input.
- Call `claim` synchronously in your pointer down handler. It returns false
  outside the regions, until the native layer is ready, on iPhone and on other
  platforms; paint the live stroke yourself then.
- The ink of pen contacts inside a region that nobody claims, such as a tap on
  a toolbar drawn over it, is removed at once.

## How it works

A transparent view is added to the `FlutterViewController` with one
`PKCanvasView` per region. Touches inside a region go to Flutter as they do for
platform views, and PencilKit draws the pencil ones. Touches outside the
regions reach Flutter as usual.

## Limitations

- The live line is PencilKit's rendering, so it can look slightly different
  from your own renderer when the pen lifts.
- Flutter popups drawn over a writing region are below the PencilKit layer. Ink
  from tapping them is removed right away.
- One `FlutterViewController`; multiple views are not supported.
