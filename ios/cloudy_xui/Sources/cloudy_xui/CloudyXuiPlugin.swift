import Flutter
import UIKit

public class CloudyXuiPlugin: NSObject, FlutterPlugin {
  private static let transparency = ReduceTransparencyStream()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "cloudy_xui", binaryMessenger: registrar.messenger())
    let instance = CloudyXuiPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
    FlutterEventChannel(
      name: "cloudy_xui/reduce_transparency", binaryMessenger: registrar.messenger()
    ).setStreamHandler(transparency)
    registrar.register(GlassViewFactory(messenger: registrar.messenger()), withId: "cloudy_xui/glass")
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getPlatformVersion":
      result("iOS " + UIDevice.current.systemVersion)
    case "glassSupport":
      var available = false
      if #available(iOS 26.0, *) {
        available = true
      }
      result([
        "available": available,
        "reduceTransparency": UIAccessibility.isReduceTransparencyEnabled,
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// Streams Reduce Transparency: the current value on listen, then each change.
final class ReduceTransparencyStream: NSObject, FlutterStreamHandler {
  private var observer: NSObjectProtocol?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    events(UIAccessibility.isReduceTransparencyEnabled)
    observer = NotificationCenter.default.addObserver(
      forName: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      object: nil,
      queue: .main
    ) { _ in
      events(UIAccessibility.isReduceTransparencyEnabled)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer {
      NotificationCenter.default.removeObserver(observer)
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

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    if #available(iOS 26.0, *) {
      return GlassHost(frame: frame, viewId: viewId, messenger: messenger)
    }
    // Dart builds the platform view only where glass is on.
    return EmptyHost(frame: frame)
  }
}

final class EmptyHost: NSObject, FlutterPlatformView {
  private let root: UIView

  init(frame: CGRect) {
    root = UIView(frame: frame)
    super.init()
  }

  func view() -> UIView { root }
}

/// One pane as Dart sends it: the rect in the host's points, the corner
/// shape, the tint, and whether the glass takes the touch.
struct PaneSpec: Equatable {
  let id: Int
  let frame: CGRect
  let shape: String
  let radius: CGFloat
  let tint: UInt32?
  let interactive: Bool

  init?(_ raw: Any) {
    guard
      let map = raw as? [String: Any],
      let id = map["id"] as? Int,
      let x = map["x"] as? Double, let y = map["y"] as? Double,
      let width = map["w"] as? Double, let height = map["h"] as? Double,
      let shape = map["shape"] as? String,
      ["capsule", "radius", "concentric"].contains(shape),
      let radius = map["radius"] as? Double,
      let interactive = map["interactive"] as? Bool,
      [x, y, width, height, radius].allSatisfy(\.isFinite)
    else { return nil }
    switch map["tint"] {
    case let argb as Int where argb >= 0 && argb <= Int(UInt32.max):
      tint = UInt32(argb)
    case is NSNull, nil:
      tint = nil
    default:
      return nil
    }
    self.id = id
    frame = CGRect(x: x, y: y, width: width, height: height)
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
            "pane \(index) is not {id, finite x y w h, shape, finite radius, tint, interactive}",
          details: String(describing: item)))
    }
    panes.append(pane)
  }
  return .panes(CGFloat(spacing), panes)
}

@available(iOS 26.0, *)
final class GlassHost: NSObject, FlutterPlatformView {
  private let container: GlassContainerView
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
    container = GlassContainerView(frame: frame)
    channel = FlutterMethodChannel(name: "cloudy_xui/glass/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.report = { [weak self] phase, id, touch, point in
      self?.channel.invokeMethod(
        "pointer",
        arguments: [
          "phase": phase, "id": id, "touch": touch, "x": Double(point.x), "y": Double(point.y),
        ])
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "setPanes" else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch parsePanes(call.arguments) {
      case .panes(let spacing, let panes):
        self.container.update(spacing: spacing, panes: panes)
        result(nil)
      case .invalid(let error):
        result(error)
      }
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { container }
}

/// The grouping glass. A touch landing on no interactive pane passes through
/// to Flutter.
@available(iOS 26.0, *)
final class GlassContainerView: UIVisualEffectView {
  /// Reports a phase of one touch: pane id, touch id, point in the host.
  var report: ((String, Int, Int, CGPoint) -> Void)?
  private var nextTouch = 0
  private var panes: [Int: GlassPaneView] = [:]
  private var specs: [Int: PaneSpec] = [:]
  private var spacing: CGFloat = 0

  init(frame: CGRect) {
    super.init(effect: UIGlassContainerEffect())
    self.frame = frame
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let hit = super.hitTest(point, with: event)
    return hit === self || hit === contentView ? nil : hit
  }

  func update(spacing newSpacing: CGFloat, panes newPanes: [PaneSpec]) {
    if newSpacing != spacing {
      let effect = UIGlassContainerEffect()
      effect.spacing = newSpacing
      self.effect = effect
      spacing = newSpacing
    }
    let live = Set(newPanes.map(\.id))
    for (id, view) in panes where !live.contains(id) {
      view.removeFromSuperview()
      panes[id] = nil
      specs[id] = nil
    }
    for spec in newPanes {
      apply(spec, to: panes[spec.id] ?? addPane(spec.id), over: specs[spec.id])
      specs[spec.id] = spec
    }
  }

  private func apply(_ spec: PaneSpec, to view: GlassPaneView, over old: PaneSpec?) {
    view.frame = spec.frame
    view.interactive = spec.interactive
    if old?.tint != spec.tint || old?.interactive != spec.interactive {
      let effect = UIGlassEffect(style: .regular)
      effect.tintColor = spec.tint.map(UIColor.init(argb:))
      effect.isInteractive = spec.interactive
      view.effect = effect
    }
    if old?.shape != spec.shape || old?.radius != spec.radius {
      // cornerConfiguration, never layer.cornerRadius: glass ignores the layer.
      switch spec.shape {
      case "capsule": view.cornerConfiguration = .capsule()
      case "concentric": view.cornerConfiguration = .corners(radius: .containerConcentric())
      default: view.cornerConfiguration = .corners(radius: .fixed(spec.radius))
      }
    }
  }

  private func addPane(_ id: Int) -> GlassPaneView {
    let view = GlassPaneView(effect: nil)
    view.isMultipleTouchEnabled = true
    view.addGestureRecognizer(
      TouchReporter(
        nextId: { [weak self] in
          guard let self else { return 0 }
          self.nextTouch += 1
          return self.nextTouch
        },
        report: { [weak self] phase, touchId, touch in
          guard let self else { return }
          self.report?(phase, id, touchId, touch.location(in: self))
        }))
    contentView.addSubview(view)
    panes[id] = view
    return view
  }
}

/// One glass pane. An interactive pane takes the touch, so its press response
/// plays; any other passes it through to Flutter.
@available(iOS 26.0, *)
final class GlassPaneView: UIVisualEffectView {
  var interactive = false

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    interactive ? super.hitTest(point, with: event) : nil
  }
}

/// Watches a pane's touches without claiming them and reports each phase of
/// each touch under that touch's own stable id.
final class TouchReporter: UIGestureRecognizer {
  private let nextId: () -> Int
  private let report: (String, Int, UITouch) -> Void
  private var ids: [ObjectIdentifier: Int] = [:]

  init(nextId: @escaping () -> Int, report: @escaping (String, Int, UITouch) -> Void) {
    self.nextId = nextId
    self.report = report
    super.init(target: nil, action: nil)
    cancelsTouchesInView = false
    delaysTouchesEnded = false
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    super.touchesBegan(touches, with: event)
    for touch in touches {
      let id = nextId()
      ids[ObjectIdentifier(touch)] = id
      report("down", id, touch)
    }
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    super.touchesMoved(touches, with: event)
    for touch in touches {
      if let id = ids[ObjectIdentifier(touch)] { report("move", id, touch) }
    }
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    super.touchesEnded(touches, with: event)
    finish(touches, as: "up")
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    super.touchesCancelled(touches, with: event)
    finish(touches, as: "cancel")
  }

  override func reset() {
    super.reset()
    ids.removeAll()
  }

  private func finish(_ touches: Set<UITouch>, as phase: String) {
    for touch in touches {
      if let id = ids.removeValue(forKey: ObjectIdentifier(touch)) { report(phase, id, touch) }
    }
    // Only once the last touch lifts: failing earlier drops the fingers still down.
    if ids.isEmpty { state = .failed }
  }
}

extension UIColor {
  convenience init(argb: UInt32) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255)
  }
}
