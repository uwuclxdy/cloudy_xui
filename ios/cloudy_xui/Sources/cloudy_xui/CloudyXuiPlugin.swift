// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import Flutter
import UIKit

public class CloudyXuiPlugin: NSObject, FlutterPlugin {
  private static let transparency = ReduceTransparencyStream()
  var channel: FlutterMethodChannel?
  private var sizeObserver: NSObjectProtocol?
  // Apple's menu (iOS 26+): a MenuPresenter.
  private var menus: AnyObject?
  // The view controller Apple's alert presents over, the engine's own.
  private var alertHost: () -> UIViewController? = { nil }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "cloudy_xui", binaryMessenger: registrar.messenger())
    let instance = CloudyXuiPlugin()
    instance.channel = channel
    instance.alertHost = { [weak registrar] in registrar?.viewController }
    if #available(iOS 26.0, *) {
      instance.menus = instance.menuPresenter { [weak registrar] in registrar?.viewController?.view }
    }
    registrar.addMethodCallDelegate(instance, channel: channel)
    // The engine calls detachFromEngine(for:) only on what a plugin published.
    registrar.publish(instance)
    FlutterEventChannel(
      name: "cloudy_xui/reduce_transparency", binaryMessenger: registrar.messenger()
    ).setStreamHandler(transparency)
    registrar.register(GlassViewFactory(messenger: registrar.messenger()), withId: "cloudy_xui/glass")
    BarFonts.register(registrar)
    registrar.register(
      ChannelViewFactory(messenger: registrar.messenger()) { id, args, messenger in
        NavBarHost(viewId: id, args: args, messenger: messenger)
      }, withId: "cloudy_xui/navbar")
    registrar.register(
      ChannelViewFactory(messenger: registrar.messenger()) { id, args, messenger in
        TabBarHost(viewId: id, args: args, messenger: messenger)
      }, withId: "cloudy_xui/tabbar")
    let cover = LaunchCover<FlutterViewController>.controlCover(for: registrar)
    registrar.register(
      ChannelViewFactory(messenger: registrar.messenger()) { id, args, messenger in
        if let host = ControlHost(viewId: id, args: args, messenger: messenger, cover: cover) {
          return host
        }
        return EmptyHost(frame: .zero)
      }, withId: "cloudy_xui/control")
  }

  /// Apple's menu over `host`, reporting what native sends unasked
  /// (`menuToggled`) on this plugin's own channel.
  @available(iOS 26.0, *)
  func menuPresenter(host: @escaping () -> UIView?) -> MenuPresenter {
    MenuPresenter(
      host: host,
      report: { [weak self] method, arguments in
        self?.channel?.invokeMethod(method, arguments: arguments)
      })
  }

  // An engine going away (add-to-app, an engine group) drops its text-size
  // watch.
  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    if let sizeObserver { NotificationCenter.default.removeObserver(sizeObserver) }
    sizeObserver = nil
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "glassSupport":
      var reply: [String: Any] = [
        "available": false,
        "reduceTransparency": UIAccessibility.isReduceTransparencyEnabled,
      ]
      if #available(iOS 26.0, *) {
        reply["available"] = true
        // Apple's controls go native only here.
        reply["controls"] = controlSizes()
        reply["metrics"] = controlMetrics()
        watchTextSize()
      }
      result(reply)
    case "presentMenu", "updateMenu", "dismissMenu":
      guard #available(iOS 26.0, *), let menus = menus as? MenuPresenter else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "presentMenu": menus.present(call.arguments, result: result)
      case "updateMenu": menus.update(call.arguments, result: result)
      default:
        guard let id = (call.arguments as? [String: Any])?["id"] as? Int else {
          result(
            FlutterError(
              code: "bad-menu", message: "dismissMenu wants {id: int}",
              details: String(describing: call.arguments)))
          return
        }
        menus.close(id: id)
        result(nil)
      }
    case "presentAlert":
      guard #available(iOS 26.0, *) else {
        result(FlutterMethodNotImplemented)
        return
      }
      presentAlert(call.arguments, over: alertHost(), result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

extension CloudyXuiPlugin {
  /// The user's text size grows every button's title: the controls are
  /// measured again and sent, so Dart's estimate for a control mounting or
  /// changing after it follows.
  @available(iOS 26.0, *)
  fileprivate func watchTextSize() {
    guard sizeObserver == nil else { return }
    sizeObserver = NotificationCenter.default.addObserver(
      forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel?.invokeMethod("metrics", arguments: controlMetrics())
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

/// One corner of a per-corner shape: a fixed radius, or concentric with the
/// container's corner, never under its minimum when it has one. A concentric
/// corner with an inset takes the radius a corner that far in from the
/// container's would resolve to, times its scale, wherever the pane stands.
struct CornerSpec: Equatable {
  let radius: CGFloat
  let concentric: Bool
  let minimum: CGFloat?
  let inset: CGFloat?
  let scale: CGFloat

  init?(_ raw: Any) {
    guard
      let map = raw as? [String: Any],
      let radius = map["radius"] as? Double, radius.isFinite,
      let concentric = map["concentric"] as? Bool
    else { return nil }
    if let minimum = map["minimum"] {
      guard let minimum = minimum as? Double, minimum.isFinite else { return nil }
      self.minimum = CGFloat(minimum)
    } else {
      minimum = nil
    }
    if let inset = map["inset"] {
      guard
        let inset = inset as? Double, inset.isFinite,
        let scale = map["scale"] as? Double, scale.isFinite
      else { return nil }
      self.inset = CGFloat(inset)
      self.scale = CGFloat(scale)
    } else {
      inset = nil
      scale = 1
    }
    self.radius = CGFloat(radius)
    self.concentric = concentric
  }

  @available(iOS 26.0, *)
  var cornerRadius: UICornerRadius {
    concentric ? .containerConcentric(minimum: minimum) : .fixed(Double(radius))
  }
}

/// One pane as Dart sends it: the rect in the host's points, the corner
/// shape (with its four corners, top left, top right, bottom left, bottom
/// right, when the shape is per-corner), and whether the glass takes the
/// touch.
struct PaneSpec: Equatable {
  let id: Int
  let frame: CGRect
  let shape: String
  let radius: CGFloat
  let corners: [CornerSpec]?
  let interactive: Bool

  init?(_ raw: Any) {
    guard
      let map = raw as? [String: Any],
      let id = map["id"] as? Int,
      let x = map["x"] as? Double, let y = map["y"] as? Double,
      let width = map["w"] as? Double, let height = map["h"] as? Double,
      let shape = map["shape"] as? String,
      ["capsule", "radius", "concentric", "corners"].contains(shape),
      let radius = map["radius"] as? Double,
      let interactive = map["interactive"] as? Bool,
      [x, y, width, height, radius].allSatisfy(\.isFinite)
    else { return nil }
    if shape == "corners" {
      guard
        let raw = map["corners"] as? [Any], raw.count == 4
      else { return nil }
      let corners = raw.compactMap(CornerSpec.init)
      guard corners.count == 4 else { return nil }
      self.corners = corners
    } else {
      corners = nil
    }
    self.id = id
    frame = CGRect(x: x, y: y, width: width, height: height)
    self.shape = shape
    self.radius = CGFloat(radius)
    self.interactive = interactive
  }

  /// Whether a corner resolves against the container's.
  var concentric: Bool {
    shape == "concentric" || (corners?.contains { $0.concentric } ?? false)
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
            + " with four {finite radius, concentric, finite minimum?} corners when its shape is corners",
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
        let radii = self.container.update(spacing: spacing, panes: panes)
        // Dart paints the tint and clips the content on the radii a
        // concentric corner resolved to.
        result(radii.isEmpty ? nil : ["radii": radii])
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

  /// Applies the panes; returns each concentric pane's resolved corners,
  /// top left, top right, bottom left, bottom right, by pane id.
  func update(spacing newSpacing: CGFloat, panes newPanes: [PaneSpec]) -> [Int: [Double]] {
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
    var radii: [Int: [Double]] = [:]
    for spec in newPanes where spec.concentric {
      guard let view = panes[spec.id] else { continue }
      radii[spec.id] = [.topLeft, .topRight, .bottomLeft, .bottomRight].map {
        Double(view.effectiveRadius(corner: $0))
      }
    }
    return radii
  }

  private func apply(_ spec: PaneSpec, to view: GlassPaneView, over old: PaneSpec?) {
    view.frame = spec.frame
    view.interactive = spec.interactive
    if old?.interactive != spec.interactive {
      let effect = UIGlassEffect(style: .regular)
      effect.isInteractive = spec.interactive
      view.effect = effect
    }
    if old?.shape != spec.shape || old?.radius != spec.radius || old?.corners != spec.corners {
      // cornerConfiguration, never layer.cornerRadius: glass ignores the layer.
      switch spec.shape {
      case "capsule": view.cornerConfiguration = .capsule()
      case "concentric": view.cornerConfiguration = .corners(radius: .containerConcentric())
      case "corners":
        let corners = spec.corners ?? []
        // The container corner's own radius, read off the pane where it
        // stands (a concentric corner resolves to that radius less the
        // pane's inset), so an inset corner can resolve at its own inset.
        var reach: CGFloat = 0
        if corners.contains(where: { $0.concentric && $0.inset != nil }) {
          view.cornerConfiguration = .corners(radius: .containerConcentric())
          reach = view.effectiveRadius(corner: .bottomLeft) + spec.frame.minX
        }
        let r = corners.map { corner -> UICornerRadius in
          guard corner.concentric, let inset = corner.inset else { return corner.cornerRadius }
          return .fixed(Double(max(reach - inset, corner.minimum ?? 0) * corner.scale))
        }
        view.cornerConfiguration = .corners(
          topLeftRadius: r[0], topRightRadius: r[1], bottomLeftRadius: r[2], bottomRightRadius: r[3])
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
