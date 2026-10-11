import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var probe: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerProbe(flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// The glass check's native half: macOS UI tests cannot click, so the app
  /// answers a hit test at a Flutter point and captures its own window; the
  /// bars' screen also sizes the window and reports its number.
  private func registerProbe(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "cloudy_xui_example/probe", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "hitTest":
        guard let x = args?["x"] as? Double, let y = args?["y"] as? Double else {
          result(FlutterError(code: "bad-point", message: "hitTest wants {x, y}", details: nil))
          return
        }
        result(self.hitTestName(x: x, y: y))
      case "capture":
        guard let path = args?["path"] as? String else {
          result(FlutterError(code: "bad-path", message: "capture wants {path}", details: nil))
          return
        }
        result(self.capture(to: path))
      case "click":
        guard let x = args?["x"] as? Double, let y = args?["y"] as? Double else {
          result(FlutterError(code: "bad-point", message: "click wants {x, y}", details: nil))
          return
        }
        self.click(x: x, y: y)
        result(nil)
      case "resize":
        guard let w = args?["w"] as? Double, let h = args?["h"] as? Double else {
          result(FlutterError(code: "bad-size", message: "resize wants {w, h}", details: nil))
          return
        }
        self.setContentSize(NSSize(width: w, height: h))
        result(nil)
      case "windowNumber":
        result(self.windowNumber)
      case "quit":
        result(nil)
        NSApp.terminate(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    probe = channel
  }

  /// Flutter's top-left point in the content view's own coordinates.
  private func contentPoint(x: Double, y: Double) -> NSPoint? {
    guard let content = contentView else { return nil }
    return NSPoint(x: x, y: content.isFlipped ? y : content.bounds.height - y)
  }

  /// The class of the view a click at Flutter's top-left point reaches from
  /// the window, and from the plugin's glass container (the engine's
  /// platform-view wrapper sits between the two).
  private func hitTestName(x: Double, y: Double) -> String {
    guard let content = contentView, let frame = content.superview,
      let point = contentPoint(x: x, y: y)
    else { return "no-content" }
    let window = content.convert(point, to: nil)
    func name(_ view: NSView?) -> String { view.map { String(describing: type(of: $0)) } ?? "nil" }
    func container(in view: NSView) -> NSView? {
      if String(describing: type(of: view)) == "GlassContainerView" { return view }
      return view.subviews.lazy.compactMap { container(in: $0) }.first
    }
    let glass = container(in: frame).map { view in
      name(view.superview.flatMap { view.hitTest($0.convert(window, from: nil)) })
    }
    return "window=\(name(frame.hitTest(frame.convert(window, from: nil)))) glass=\(glass ?? "absent")"
  }

  /// A left click at Flutter's top-left point through the window's own event
  /// dispatch: the up is queued first, so a view that tracks the press in its
  /// own loop finds it there.
  private func click(x: Double, y: Double) {
    guard let content = contentView, let point = contentPoint(x: x, y: y) else { return }
    let location = content.convert(point, to: nil)
    func event(_ type: NSEvent.EventType) -> NSEvent? {
      NSEvent.mouseEvent(
        with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
    }
    guard let down = event(.leftMouseDown), let up = event(.leftMouseUp) else { return }
    NSApp.postEvent(up, atStart: false)
    sendEvent(down)
  }

  private func capture(to path: String) -> String? {
    guard
      let image = CGWindowListCreateImage(
        .null, .optionIncludingWindow, CGWindowID(windowNumber),
        [.bestResolution, .boundsIgnoreFraming])
    else { return "no-image" }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else { return "no-png" }
    do {
      try data.write(to: URL(fileURLWithPath: path))
      return nil
    } catch {
      return "write-failed: \(error.localizedDescription)"
    }
  }
}
