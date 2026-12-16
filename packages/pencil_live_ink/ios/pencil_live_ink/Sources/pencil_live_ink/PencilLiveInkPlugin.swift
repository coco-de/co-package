import Flutter
import PencilKit
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Draws the stroke in progress on PencilKit canvases above the Flutter view.
/// Flutter still receives every touch and records the stroke itself.
public class PencilLiveInkPlugin: NSObject, FlutterPlugin {
  private let registrar: FlutterPluginRegistrar
  private var overlay: LiveInkOverlayView?

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "pencil_live_ink", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(
      PencilLiveInkPlugin(registrar: registrar), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "update":
      let arguments = call.arguments as? [String: Any]
      result(update(areas: LiveInkArea.list(from: arguments?["regions"])))
    case "commit":
      overlay?.commit()
      result(nil)
    case "discard":
      overlay?.discard()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func update(areas: [LiveInkArea]) -> Bool {
    // Apple Pencil works on iPad only; leave the touch path of iPhones alone.
    guard UIDevice.current.userInterfaceIdiom == .pad,
      let controller = registrar.viewController, let host = controller.view
    else { return false }
    if overlay == nil && areas.isEmpty { return true }
    let overlay = self.overlay ?? LiveInkOverlayView(controller: controller)
    self.overlay = overlay
    if overlay.superview !== host {
      overlay.frame = host.bounds
      host.addSubview(overlay)
    }
    overlay.show(areas)
    return true
  }
}

/// One writing region and the ink for it, in Flutter logical pixels (= points).
struct LiveInkArea {
  let id: Int
  let frame: CGRect
  let color: UIColor
  let lineWidth: CGFloat
  let monoline: Bool

  var tool: PKInkingTool {
    var type = PKInkingTool.InkType.pen
    if monoline, #available(iOS 17.0, *) { type = .monoline }
    let range = type.validWidthRange
    return PKInkingTool(
      type, color: color, width: min(max(lineWidth, range.lowerBound), range.upperBound))
  }

  static func list(from value: Any?) -> [LiveInkArea] {
    guard let items = value as? [[String: Any]] else { return [] }
    return items.compactMap { item in
      guard
        let id = item["id"] as? Int,
        let x = item["x"] as? Double,
        let y = item["y"] as? Double,
        let width = item["width"] as? Double,
        let height = item["height"] as? Double,
        let argb = (item["color"] as? NSNumber)?.int64Value,
        let lineWidth = item["lineWidth"] as? Double,
        let monoline = item["monoline"] as? Bool
      else { return nil }
      let color = UIColor(
        red: CGFloat((argb >> 16) & 0xff) / 255,
        green: CGFloat((argb >> 8) & 0xff) / 255,
        blue: CGFloat(argb & 0xff) / 255,
        alpha: CGFloat((argb >> 24) & 0xff) / 255)
      return LiveInkArea(
        id: id,
        frame: CGRect(x: x, y: y, width: width, height: height),
        color: color,
        lineWidth: CGFloat(lineWidth),
        monoline: monoline)
    }
  }
}

/// A transparent layer over the Flutter view with one canvas per writing
/// region. Touches outside the regions pass through to Flutter.
final class LiveInkOverlayView: UIView {
  private var canvases: [Int: LiveInkCanvas] = [:]
  private weak var controller: UIViewController?
  private var forwarder: TouchForwarder?
  private var isPencilDown = false
  private var fallback: DispatchWorkItem?

  init(controller: UIViewController) {
    self.controller = controller
    super.init(frame: .zero)
    backgroundColor = .clear
    isMultipleTouchEnabled = true
    accessibilityElementsHidden = true
    autoresizingMask = [.flexibleWidth, .flexibleHeight]
    installForwarder()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  func show(_ areas: [LiveInkArea]) {
    let ids = Set(areas.map(\.id))
    for (id, canvas) in canvases where !ids.contains(id) {
      canvas.view.removeFromSuperview()
      canvases[id] = nil
    }
    for area in areas {
      if let canvas = canvases[area.id] {
        canvas.apply(area)
      } else {
        let canvas = LiveInkCanvas()
        canvases[area.id] = canvas
        addSubview(canvas.view)
        canvas.acceptPencilOnly()
        canvas.apply(area)
      }
    }
    isHidden = canvases.isEmpty
  }

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    canvases.values.contains { $0.view.frame.contains(point) }
  }

  /// The app painted the stroke. While the next stroke is being drawn, keep the
  /// ink; that stroke's commit removes both.
  func commit() {
    guard !isPencilDown else { return }
    clear()
  }

  func discard() {
    canvases.values.forEach { $0.cancelStroke() }
    clear()
  }

  private func clear() {
    fallback?.cancel()
    canvases.values.forEach { $0.clear() }
  }

  private func pencilDown() {
    isPencilDown = true
    fallback?.cancel()
    canvases.values.forEach { $0.keepNewStrokes() }
  }

  private func pencilUp() {
    isPencilDown = false
    // Never leave ink on screen, even if no commit arrives.
    let work = DispatchWorkItem { [weak self] in self?.clear() }
    fallback = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
  }

  // `TouchForwarder` delivers the touches. Passing them up the responder chain
  // as well would deliver them to Flutter twice.
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}

  private func installForwarder() {
    if let old = forwarder { removeGestureRecognizer(old) }
    let recognizer = TouchForwarder(controller: controller)
    recognizer.onPencilDown = { [weak self] in self?.pencilDown() }
    recognizer.onPencilUp = { [weak self] in self?.pencilUp() }
    recognizer.onIdle = { [weak self] in self?.reinstallForwarderIfStuck() }
    addGestureRecognizer(recognizer)
    forwarder = recognizer
  }

  // A recognizer can stay .failed after mixed Apple Pencil and finger touches
  // (https://github.com/flutter/flutter/issues/136244).
  private func reinstallForwarderIfStuck() {
    if #available(iOS 26.0, *) { return }
    DispatchQueue.main.async { [weak self] in
      guard let self, let forwarder = self.forwarder, forwarder.state != .possible else { return }
      self.installForwarder()
    }
  }
}

/// A canvas that only displays ink: no undo history, keyboard or edit menu.
final class DisplayCanvasView: PKCanvasView {
  override var undoManager: UndoManager? { nil }
  override var canBecomeFirstResponder: Bool { false }
  override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool { false }
}

/// The PencilKit canvas of one writing region.
final class LiveInkCanvas: NSObject, PKCanvasViewDelegate {
  let view = DisplayCanvasView()
  private var dropsLateStrokes = false

  override init() {
    super.init()
    view.backgroundColor = .clear
    view.isOpaque = false
    view.drawingPolicy = .pencilOnly
    view.isScrollEnabled = false
    // Keep Flutter's status bar tap (scroll to top) working.
    view.scrollsToTop = false
    view.contentInsetAdjustmentBehavior = .never
    // Draw the exact colors the app chose, also in dark mode.
    view.overrideUserInterfaceStyle = .light
    view.delegate = self
  }

  /// Fingers never reach PencilKit; they go to Flutter only.
  func acceptPencilOnly() { restrict(view) }

  private func restrict(_ target: UIView) {
    let pencil = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
    target.gestureRecognizers?.forEach { $0.allowedTouchTypes = pencil }
    target.subviews.forEach(restrict)
  }

  func apply(_ area: LiveInkArea) {
    view.frame = area.frame
    let tool = area.tool
    if (view.tool as? PKInkingTool) != tool { view.tool = tool }
  }

  func keepNewStrokes() { dropsLateStrokes = false }

  func cancelStroke() {
    let recognizer = view.drawingGestureRecognizer
    recognizer.isEnabled = false
    recognizer.isEnabled = true
  }

  func clear() {
    dropsLateStrokes = true
    removeStrokes()
  }

  // Remove strokes that PencilKit finishes after the canvas was cleared.
  func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
    if dropsLateStrokes { removeStrokes() }
  }

  private func removeStrokes() {
    if !view.drawing.strokes.isEmpty { view.drawing = PKDrawing() }
  }
}

/// Passes touches to the `FlutterViewController`, as Flutter platform views do.
final class TouchForwarder: UIGestureRecognizer, UIGestureRecognizerDelegate {
  private weak var controller: UIViewController?
  private var activeTouches = 0
  var onPencilDown: (() -> Void)?
  var onPencilUp: (() -> Void)?
  var onIdle: (() -> Void)?

  init(controller: UIViewController?) {
    self.controller = controller
    super.init(target: nil, action: nil)
    cancelsTouchesInView = false
    delaysTouchesBegan = false
    delaysTouchesEnded = false
    // A resting palm must not stop the pencil touch that follows.
    requiresExclusiveTouchType = false
    delegate = self
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    activeTouches += touches.count
    if hasPencil(touches) { onPencilDown?() }
    controller?.touchesBegan(touches, with: event)
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    controller?.touchesMoved(touches, with: event)
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    controller?.touchesEnded(touches, with: event)
    finish(touches)
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    controller?.touchesCancelled(touches, with: event)
    finish(touches)
  }

  private func hasPencil(_ touches: Set<UITouch>) -> Bool {
    touches.contains { $0.type == .pencil }
  }

  private func finish(_ touches: Set<UITouch>) {
    if hasPencil(touches) { onPencilUp?() }
    activeTouches = max(0, activeTouches - touches.count)
    guard activeTouches == 0 else { return }
    state = .failed
    onIdle?()
  }

  override func reset() {
    super.reset()
    activeTouches = 0
  }

  override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }

  override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool { true }
}
