import Cocoa
import FlutterMacOS

public class CloudyXuiPlugin: NSObject, FlutterPlugin {
  private static let transparency = ReduceTransparencyStream()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "cloudy_xui", binaryMessenger: registrar.messenger)
    let instance = CloudyXuiPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
    FlutterEventChannel(
      name: "cloudy_xui/reduce_transparency", binaryMessenger: registrar.messenger
    ).setStreamHandler(transparency)
    registrar.register(GlassViewFactory(messenger: registrar.messenger), withId: "cloudy_xui/glass")
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getPlatformVersion":
      result("macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
    case "glassSupport":
      var available = false
      if #available(macOS 26.0, *) {
        available = true
      }
      result([
        "available": available,
        "reduceTransparency": NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// Streams Reduce Transparency: the current value on listen, then each change
/// to the display accessibility options.
final class ReduceTransparencyStream: NSObject, FlutterStreamHandler {
  private var observer: NSObjectProtocol?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    let workspace = NSWorkspace.shared
    events(workspace.accessibilityDisplayShouldReduceTransparency)
    observer = workspace.notificationCenter.addObserver(
      forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
      object: nil,
      queue: .main
    ) { _ in
      events(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    observer = nil
    return nil
  }
}

final class GlassViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    if #available(macOS 26.0, *) {
      return GlassContainerView(viewId: viewId, messenger: messenger)
    }
    // Dart builds the platform view only where glass is on.
    return NSView()
  }
}

/// One pane as Dart sends it: the rect in the host's points (top-left
/// origin), the corner shape, and whether the glass takes the click. macOS
/// glass takes one corner radius, so a per-corner shape parses only as four
/// equal fixed corners, which become its radius.
struct PaneSpec: Equatable {
  let id: Int
  let frame: NSRect
  let shape: String
  let radius: CGFloat
  let interactive: Bool

  init?(_ raw: Any) {
    guard
      let map = raw as? [String: Any],
      let id = map["id"] as? Int,
      let x = map["x"] as? Double, let y = map["y"] as? Double,
      let width = map["w"] as? Double, let height = map["h"] as? Double,
      let shape = map["shape"] as? String,
      ["capsule", "radius", "concentric", "corners"].contains(shape),
      var radius = map["radius"] as? Double,
      let interactive = map["interactive"] as? Bool,
      [x, y, width, height, radius].allSatisfy(\.isFinite)
    else { return nil }
    if shape == "corners" {
      guard
        let corners = map["corners"] as? [[String: Any]], corners.count == 4,
        let first = corners[0]["radius"] as? Double, first.isFinite,
        corners.allSatisfy({
          $0["concentric"] as? Bool == false && $0["radius"] as? Double == first
        })
      else { return nil }
      radius = first
    }
    self.id = id
    frame = NSRect(x: x, y: y, width: width, height: height)
    self.shape = shape
    self.radius = CGFloat(radius)
    self.interactive = interactive
  }
}

/// A parsed `setPanes`: its spacing and panes, or the error naming what is bad.
enum PaneUpdate {
  case panes(CGFloat, [PaneSpec])
  case invalid(FlutterError)
}

/// Parses `setPanes`, naming the first bad pane.
func parsePanes(_ arguments: Any?) -> PaneUpdate {
  guard
    let map = arguments as? [String: Any],
    let spacing = map["spacing"] as? Double, spacing.isFinite,
    let raw = map["panes"] as? [Any]
  else {
    return .invalid(
      FlutterError(
        code: "bad-panes", message: "setPanes wants {spacing: finite double, panes: list}",
        details: String(describing: arguments)))
  }
  var panes: [PaneSpec] = []
  for (index, item) in raw.enumerated() {
    guard let pane = PaneSpec(item) else {
      return .invalid(
        FlutterError(
          code: "bad-pane",
          message:
            "pane \(index) is not {id, finite x y w h, shape, finite radius, interactive}"
            + " with four equal fixed corners when its shape is corners",
          details: String(describing: item)))
    }
    panes.append(pane)
  }
  return .panes(CGFloat(spacing), panes)
}

/// A top-left-origin view, so Dart's rects and the reported points need no
/// flip.
final class FlippedView: NSView {
  override var isFlipped: Bool { true }
}

/// The grouping glass and the host's channel. A click landing on no
/// interactive pane passes through to Flutter.
@available(macOS 26.0, *)
final class GlassContainerView: NSGlassEffectContainerView {
  private let channel: FlutterMethodChannel
  private let host = FlippedView()
  private var panes: [Int: GlassPaneView] = [:]
  private var specs: [Int: PaneSpec] = [:]

  init(viewId: Int64, messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "cloudy_xui/glass/\(viewId)", binaryMessenger: messenger)
    super.init(frame: .zero)
    host.autoresizingMask = [.width, .height]
    contentView = host
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "setPanes" else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch parsePanes(call.arguments) {
      case .panes(let spacing, let panes):
        self.update(spacing: spacing, panes: panes)
        result(nil)
      case .invalid(let error):
        result(error)
      }
    }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    let hit = super.hitTest(point)
    return hit === self || hit === host ? nil : hit
  }

  private func update(spacing newSpacing: CGFloat, panes newPanes: [PaneSpec]) {
    spacing = newSpacing
    let live = Set(newPanes.map(\.id))
    for (id, view) in panes where !live.contains(id) {
      view.removeFromSuperview()
      panes[id] = nil
      specs[id] = nil
    }
    for spec in newPanes {
      apply(spec, to: panes[spec.id] ?? addPane(spec.id))
      specs[spec.id] = spec
    }
  }

  private func apply(_ spec: PaneSpec, to view: GlassPaneView) {
    view.frame = spec.frame
    view.interactive = spec.interactive
    // macOS has no concentric glass corner: Dart's fallback radius stands in.
    view.cornerRadius =
      spec.shape == "capsule" ? min(spec.frame.width, spec.frame.height) / 2 : spec.radius
    if #available(macOS 27.0, *) {
      view.effectIsInteractive = spec.interactive
    }
  }

  private func addPane(_ id: Int) -> GlassPaneView {
    let view = GlassPaneView(frame: .zero)
    view.style = .regular
    view.report = { [weak self] phase, location in
      guard let self else { return }
      let point = self.host.convert(location, from: nil)
      self.channel.invokeMethod(
        "pointer",
        // The one mouse is touch 0.
        arguments: [
          "phase": phase, "id": id, "touch": 0, "x": Double(point.x), "y": Double(point.y),
        ])
    }
    host.addSubview(view)
    panes[id] = view
    return view
  }
}

/// One glass pane. An interactive pane takes the click and reports it, with
/// the hover around it; any other passes the mouse through to Flutter.
@available(macOS 26.0, *)
final class GlassPaneView: NSGlassEffectView {
  var interactive = false
  /// Reports a phase at a point in window coordinates.
  var report: ((String, NSPoint) -> Void)?
  private var tracking: NSTrackingArea?
  private var pressed = false

  override func hitTest(_ point: NSPoint) -> NSView? {
    interactive ? super.hitTest(point) : nil
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let tracking {
      removeTrackingArea(tracking)
    }
    let area = NSTrackingArea(
      rect: .zero,
      options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
      owner: self)
    addTrackingArea(area)
    tracking = area
  }

  override func mouseDown(with event: NSEvent) {
    if interactive {
      pressed = true
      report?("down", event.locationInWindow)
    }
    super.mouseDown(with: event)
    // The glass may track the press in its own loop and swallow the mouse-up:
    // a button already released here ends the press where the pointer is.
    if pressed, NSEvent.pressedMouseButtons & 1 == 0, let window {
      pressed = false
      report?("up", window.mouseLocationOutsideOfEventStream)
    }
  }

  override func mouseDragged(with event: NSEvent) {
    super.mouseDragged(with: event)
    if pressed { report?("move", event.locationInWindow) }
  }

  override func mouseUp(with event: NSEvent) {
    super.mouseUp(with: event)
    if pressed {
      pressed = false
      report?("up", event.locationInWindow)
    }
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    if interactive { report?("hover", event.locationInWindow) }
  }

  override func mouseMoved(with event: NSEvent) {
    super.mouseMoved(with: event)
    if interactive { report?("hover", event.locationInWindow) }
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    if interactive { report?("exit", event.locationInWindow) }
  }
}
