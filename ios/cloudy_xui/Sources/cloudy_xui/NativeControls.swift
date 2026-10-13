import Flutter
import UIKit

// The iOS 26+ controls (cloudy's ruling, 2026-10-13): Apple's own UISwitch and
// UISlider, one per platform view, in Apple's colours, shape and motion, the
// theme's accent where cloudy picked it (the switch's on-track) and where
// Apple shows its tint (the slider's filled track). Dart sends the control as
// data at creation and in each `update`; native reports each user change
// (`changed`) and the control's own size (`size`), which Dart lays the view
// out at.

/// A control as Dart sends it.
struct ControlSpec {
  enum Kind: Equatable {
    case toggle(isOn: Bool)
    case slider(value: Double, min: Double, max: Double)
  }

  let kind: Kind
  let enabled: Bool
  let label: String?
  let tint: UIColor
  let dark: Bool

  init?(_ raw: Any?) {
    guard
      let map = raw as? [String: Any],
      let enabled = map["enabled"] as? Bool,
      let tint = barColor(map, "tint"),
      let dark = map["dark"] as? Bool
    else { return nil }
    switch map["kind"] as? String {
    case "switch":
      guard let isOn = map["value"] as? Bool else { return nil }
      kind = .toggle(isOn: isOn)
    case "slider":
      guard
        let value = map["value"] as? Double, let min = map["min"] as? Double,
        let max = map["max"] as? Double, [value, min, max].allSatisfy(\.isFinite), min < max
      else { return nil }
      kind = .slider(value: value, min: min, max: max)
    default:
      return nil
    }
    if let label = map["label"] {
      guard let label = label as? String else { return nil }
      self.label = label
    } else {
      label = nil
    }
    self.enabled = enabled
    self.tint = tint
    self.dark = dark
  }
}

/// The size UIKit draws a control at. Its intrinsic size is its alignment
/// rect, which the drawing can overhang (a switch's track), so the view Dart
/// sizes and the focus ring around it grow by the alignment insets.
private func ownSize(_ control: UIControl) -> CGSize {
  let intrinsic = control.intrinsicContentSize
  let drawn = control.frame(forAlignmentRect: CGRect(origin: .zero, size: intrinsic)).size
  return CGSize(
    width: intrinsic.width == UIView.noIntrinsicMetric ? UIView.noIntrinsicMetric : drawn.width,
    height: intrinsic.height == UIView.noIntrinsicMetric
      ? control.sizeThatFits(.zero).height : drawn.height)
}

/// A size as Dart reads it: a control with no width of its own (the slider)
/// reports none and fills what Dart gives it.
private func sizeReport(_ size: CGSize) -> [String: Any] {
  let width: Any = size.width == UIView.noIntrinsicMetric ? NSNull() : Double(size.width)
  return ["width": width, "height": Double(size.height)]
}

/// Each kind's size, for the launch probe: Dart lays the first view of a kind
/// out at it, on whatever frame that view mounts.
func controlSizes() -> [String: Any] {
  ["switch": sizeReport(ownSize(UISwitch())), "slider": sizeReport(ownSize(UISlider()))]
}

/// The wire shape every `update` must take, for the error naming a bad one.
private let controlShape =
  "{kind: switch, value: bool | kind: slider, finite value, min < max}"
  + " with {enabled: bool, tint: ARGB int, dark: bool, label: string?}"

/// One Apple control in a platform view.
final class ControlHost: NSObject, FlutterPlatformView {
  private let container = ReportingView()
  private let control: UIControl
  private let channel: FlutterMethodChannel
  private var reported: CGSize?

  /// Nil, logged, for creation params naming no control this host builds.
  init?(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    guard let spec = ControlSpec(args) else {
      NSLog("cloudy_xui: no native control for %@; wanted %@", String(describing: args), controlShape)
      return nil
    }
    switch spec.kind {
    case .toggle: control = UISwitch()
    case .slider: control = UISlider()
    }
    channel = FlutterMethodChannel(name: "cloudy_xui/control/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    control.frame = container.bounds
    control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    container.addSubview(control)
    control.addTarget(self, action: #selector(changed), for: .valueChanged)
    apply(spec)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "update" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let spec = ControlSpec(call.arguments), self.builds(spec.kind) else {
        result(
          FlutterError(
            code: "bad-control",
            message: "update wants \(controlShape), of the kind the view was created as",
            details: String(describing: call.arguments)))
        return
      }
      self.apply(spec)
      result(nil)
    }
    container.onLayout = { [weak self] in self?.reportSize() }
    // Before Dart's handler exists the channel's buffer holds this report.
    reportSize()
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { container }

  private func builds(_ kind: ControlSpec.Kind) -> Bool {
    switch kind {
    case .toggle: return control is UISwitch
    case .slider: return control is UISlider
    }
  }

  private func apply(_ spec: ControlSpec) {
    // Apple's colours follow the app's theme, which Dart sends, not the OS
    // appearance.
    container.overrideUserInterfaceStyle = spec.dark ? .dark : .light
    control.isEnabled = spec.enabled
    control.accessibilityLabel = spec.label
    switch (spec.kind, control) {
    case (.toggle(let isOn), let toggle as UISwitch):
      toggle.onTintColor = spec.tint
      if toggle.isOn != isOn { toggle.setOn(isOn, animated: container.window != nil) }
    case (.slider(let value, let min, let max), let slider as UISlider):
      slider.tintColor = spec.tint
      slider.minimumValue = Float(min)
      slider.maximumValue = Float(max)
      if slider.value != Float(value) { slider.setValue(Float(value), animated: false) }
    default:
      break
    }
  }

  private func reportSize() {
    let size = ownSize(control)
    guard size != reported else { return }
    reported = size
    channel.invokeMethod("size", arguments: sizeReport(size))
  }

  @objc private func changed() {
    switch control {
    case let toggle as UISwitch:
      channel.invokeMethod("changed", arguments: ["value": toggle.isOn])
    case let slider as UISlider:
      channel.invokeMethod("changed", arguments: ["value": Double(slider.value)])
    default:
      break
    }
  }
}
