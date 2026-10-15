import Flutter
import UIKit

// The iOS 26+ controls (cloudy's ruling, 2026-10-13): Apple's own UISwitch,
// UISlider, UIButton and UISegmentedControl, one per platform view, in
// Apple's colours, shape and motion, the sapphire Dart sends where cloudy
// picked it (the switch's on-track, the filled button's glass) and where
// Apple shows its tint (the slider's filled track), Onest on the titles. Dart
// sends the control as data at creation and in each `update`; native reports
// each user change (`changed`) or press (`pressed`) and the control's own
// size (`size`), which Dart lays the view out at.

/// A button as Dart sends it: its tier, Apple's size, and its content.
struct ButtonSpec: Equatable {
  /// The four tiers, each its own glass (cloudy's ruling, 2026-10-13, "4
  /// distinct").
  enum Style: String {
    case fill, primary, secondary, danger
  }

  let style: Style
  let size: UIButton.Configuration.Size
  let title: String?
  let image: UIImage?
  let loading: Bool
  /// Whether it is its group's selected one (a pager's current page).
  let selected: Bool

  /// Apple's three sizes, as Dart names them.
  static let sizes: [(String, UIButton.Configuration.Size)] = [
    ("small", .small), ("medium", .medium), ("large", .large),
  ]

  init(
    style: Style, size: UIButton.Configuration.Size, title: String?, image: UIImage?, loading: Bool,
    selected: Bool = false
  ) {
    self.style = style
    self.size = size
    self.title = title
    self.image = image
    self.loading = loading
    self.selected = selected
  }

  init?(_ map: [String: Any]) {
    guard
      let style = (map["style"] as? String).flatMap(Style.init(rawValue:)),
      let size = ButtonSpec.sizes.first(where: { $0.0 == map["size"] as? String })?.1,
      let loading = map["loading"] as? Bool,
      let selected = map["selected"] as? Bool
    else { return nil }
    switch map["title"] {
    case nil, is NSNull: title = nil
    case let title as String: self.title = title
    default: return nil
    }
    switch map["icon"] {
    case nil, is NSNull: image = nil
    case let raw:
      guard let image = barGlyph(raw) else { return nil }
      self.image = image
    }
    guard title != nil || image != nil else { return nil }
    self.style = style
    self.size = size
    self.loading = loading
    self.selected = selected
  }
}

/// Apple's button with VoiceOver's selected trait following Dart's
/// `selected`, and a loading button reading not enabled as the drawn one
/// does, on top of the traits UIKit gives it (button, not enabled). A
/// loading button keeps `isEnabled`, so Apple's glass and indicator keep
/// their enabled look.
final class ControlButton: UIButton {
  var accessibilitySelected = false
  var accessibilityBusy = false

  override var accessibilityTraits: UIAccessibilityTraits {
    get {
      var traits = super.accessibilityTraits
      if accessibilitySelected { traits.insert(.selected) } else { traits.remove(.selected) }
      if accessibilityBusy { traits.insert(.notEnabled) }
      return traits
    }
    set { super.accessibilityTraits = newValue }
  }
}

/// A control as Dart sends it.
struct ControlSpec {
  enum Kind: Equatable {
    case toggle(isOn: Bool)
    case slider(value: Double, min: Double, max: Double)
    case button(ButtonSpec)
    case segmented(titles: [String], selected: Int)
  }

  let kind: Kind
  let enabled: Bool
  let label: String?
  /// A tooltip's message around the control, read after its label.
  let hint: String?
  /// A menu anchor's open state; nil when the control anchors no menu.
  let expanded: Bool?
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
    case "button":
      guard let button = ButtonSpec(map) else { return nil }
      kind = .button(button)
    case "segmented":
      guard
        let titles = map["segments"] as? [String], let selected = map["value"] as? Int,
        titles.indices.contains(selected)
      else { return nil }
      kind = .segmented(titles: titles, selected: selected)
    default:
      return nil
    }
    if let label = map["label"] {
      guard let label = label as? String else { return nil }
      self.label = label
    } else {
      label = nil
    }
    switch map["hint"] {
    case nil, is NSNull: hint = nil
    case let hint as String: self.hint = hint
    default: return nil
    }
    switch map["expanded"] {
    case nil, is NSNull: expanded = nil
    case let expanded as Bool: self.expanded = expanded
    default: return nil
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
/// out at it, on whatever frame that view mounts. A button and a segmented
/// control size by their content instead (`controlMetrics`).
func controlSizes() -> [String: Any] {
  ["switch": sizeReport(ownSize(UISwitch())), "slider": sizeReport(ownSize(UISlider()))]
}

/// The title font: Onest at the web's `.btn` label size for Apple's button
/// size (`.btn-sm` 12, `.btn` 14, `.btn-lg` 16, at 500, as the top bar's
/// items set it), grown with the user's text size as Apple's own title font
/// for that size grows.
private func buttonFont(_ apple: UIFont?, _ size: UIButton.Configuration.Size) -> UIFont {
  let points: CGFloat = size == .small ? 12 : size == .large ? 16 : 14
  let style = (apple?.fontDescriptor.object(forKey: .textStyle) as? String)
    .map(UIFont.TextStyle.init(rawValue:)) ?? .body
  return UIFontMetrics(forTextStyle: style).scaledFont(for: BarFonts.onest(points, weight: 500))
}

/// Dresses `button` as `spec`: fill is prominent glass tinted `tint`, primary
/// glass, secondary clear glass, danger glass in Apple's destructive role.
@available(iOS 26.0, *)
func configureButton(_ button: UIButton, _ spec: ButtonSpec, tint: UIColor) {
  var config: UIButton.Configuration
  switch spec.style {
  case .fill: config = .prominentGlass()
  case .primary, .danger: config = .glass()
  case .secondary: config = .clearGlass()
  }
  config.buttonSize = spec.size
  // The destructive role alone leaves a glass title in the label colour
  // (measured on the iOS 27 simulator), so its red goes on as well.
  if spec.style == .danger { config.baseForegroundColor = .systemRed }
  config.title = spec.title
  config.image = spec.image
  // The web's `.btn { gap: var(--space-2) }`, 8: Apple's glass sets the
  // image, or the activity indicator in its place, flush to the title.
  config.imagePadding = 8
  config.showsActivityIndicator = spec.loading
  let size = spec.size
  config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
    var outgoing = incoming
    outgoing.font = buttonFont(incoming.font, size)
    return outgoing
  }
  button.configuration = config
  button.role = spec.style == .danger ? .destructive : .normal
  button.tintColor = spec.style == .danger ? nil : tint
}

/// What UIKit draws a button at, at each of Apple's sizes, for the launch
/// probe: Dart lays every button out at it, on whatever frame that button
/// mounts. Each shape's width
/// leaves its title out, which Dart measures in the title font native
/// reports (`font`): a title-only button, a glyph and a title, the activity
/// indicator and a title, a glyph alone. The indicator takes a glyph's place
/// in the glyph's box (measured on the iOS 27.0 simulator), so a loading
/// button with a glyph takes the glyph's shape. The glyph stands in at the
/// bar glyphs' 20pt box. One tier stands for all four: on the iOS 27.0
/// simulator every shape of every tier measured alike, and measuring all
/// four took 137 to 174 ms; a view's own report corrects any tier that ever
/// draws otherwise.
@available(iOS 26.0, *)
func buttonMetrics() -> [String: Any] {
  let glyph = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { _ in }
    .withRenderingMode(.alwaysTemplate)
  let reference = "Measure"
  var sizes: [String: Any] = [:]
  for (name, size) in ButtonSpec.sizes {
    func drawn(_ title: String?, _ image: UIImage?, loading: Bool) -> UIButton {
      let button = UIButton(type: .system)
      configureButton(
        button, ButtonSpec(style: .primary, size: size, title: title, image: image, loading: loading),
        tint: .tintColor)
      button.layoutIfNeeded()
      return button
    }
    let titled = drawn(reference, nil, loading: false)
    let font = titled.titleLabel?.font ?? buttonFont(nil, size)
    let titleWidth = (reference as NSString).size(withAttributes: [.font: font]).width
    func lessTitle(_ button: UIButton) -> [String: Any] {
      let own = ownSize(button)
      return ["width": Double(own.width - titleWidth), "height": Double(own.height)]
    }
    sizes[name] = [
      "font": Double(font.pointSize),
      "title": lessTitle(titled),
      "glyphTitle": lessTitle(drawn(reference, glyph, loading: false)),
      "spinnerTitle": lessTitle(drawn(reference, nil, loading: true)),
      "glyph": sizeReport(ownSize(drawn(nil, glyph, loading: false))),
    ]
  }
  return sizes
}

/// Apple's segmented control with Onest on its titles at Apple's own sizes
/// and weights (13pt regular, the selected segment 13pt medium, read off a
/// live control on iOS 27), which Apple keeps as the text size grows (its own
/// control measured 174x31 for Day, Week, Month at both the large and the
/// extra-extra-large text size on the iOS 27.0 simulator). Its segments run
/// left to right in any layout direction, as the drawn control's do and as
/// the keys Dart lays over them expect.
func segmentedControl() -> UISegmentedControl {
  let segmented = UISegmentedControl()
  segmented.setTitleTextAttributes([.font: BarFonts.onest(13, weight: 400)], for: .normal)
  segmented.setTitleTextAttributes([.font: BarFonts.onest(13, weight: 500)], for: .selected)
  segmented.semanticContentAttribute = .forceLeftToRight
  return segmented
}

/// Puts `titles` on `segmented`, left to right, unless it shows them already.
func setTitles(_ segmented: UISegmentedControl, _ titles: [String]) {
  guard (0..<segmented.numberOfSegments).map({ segmented.titleForSegment(at: $0) }) != titles
  else { return }
  segmented.removeAllSegments()
  for (i, title) in titles.enumerated() {
    segmented.insertSegment(withTitle: title, at: i, animated: false)
  }
}

/// What UIKit draws a segmented control at, for the launch probe: Dart lays
/// every segmented control out at it, on whatever frame that control mounts.
/// Apple gives every segment the widest title's width in the selected
/// title's font (`font`), rounded up to a whole point, plus the segment's
/// padding (`segment`'s width), whichever segment is selected (measured over
/// 33 titles on the iOS 27.0 simulator).
func segmentedMetrics() -> [String: Any] {
  let reference = "Measure"
  let segmented = segmentedControl()
  setTitles(segmented, [reference])
  let font =
    segmented.titleTextAttributes(for: .selected)?[.font] as? UIFont
    ?? BarFonts.onest(13, weight: 500)
  let titleWidth = (reference as NSString).size(withAttributes: [.font: font]).width
  let own = ownSize(segmented)
  return [
    "font": Double(font.pointSize),
    "segment": ["width": Double(own.width - titleWidth.rounded(.up)), "height": Double(own.height)],
  ]
}

/// Every content-sized kind's metrics, for the launch probe and again after
/// each change of the user's text size.
@available(iOS 26.0, *)
func controlMetrics() -> [String: Any] {
  ["button": buttonMetrics(), "segmented": segmentedMetrics()]
}

/// The wire shape every `update` must take, for the error naming a bad one.
private let controlShape =
  "{kind: switch, value: bool | kind: slider, finite value, min < max"
  + " | kind: button, style: fill|primary|secondary|danger, size: small|medium|large,"
  + " title: string?, icon: PNG bytes?, loading: bool, selected: bool"
  + " | kind: segmented, segments: [string], value: an index into them}"
  + " with {enabled: bool, tint: ARGB int, dark: bool, label: string?, hint: string?,"
  + " expanded: bool?}"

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
    case .button: control = ControlButton(type: .system)
    // Inside a Flutter scrollable the engine's accessibility hit test returns
    // the list, never a segment, so VoiceOver touch cannot pick one there
    // (flutter/flutter#194389).
    case .segmented: control = segmentedControl()
    }
    channel = FlutterMethodChannel(name: "cloudy_xui/control/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    control.frame = container.bounds
    control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    container.addSubview(control)
    if control is UIButton {
      control.addTarget(self, action: #selector(pressed), for: .primaryActionTriggered)
    } else {
      control.addTarget(self, action: #selector(changed), for: .valueChanged)
    }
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
      // Dart lays new content out at what it derives from the launch
      // metrics, so the size UIKit draws goes back even when unchanged.
      self.reported = nil
      self.reportSize()
    }
    container.onLayout = { [weak self] in self?.reportSize() }
    // A new text size regrows a button's title without a new frame. The
    // handler runs before UIKit re-applies the button's configuration (a
    // report from inside it read the old size on the iOS 27.0 simulator), so
    // the button re-applies it and reports on the next turn of the main loop.
    if #available(iOS 17.0, *) {
      // The factory builds every view on the main thread.
      MainActor.assumeIsolated {
        _ = container.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
          [weak self] (_: ReportingView, _) in
          DispatchQueue.main.async {
            guard let self else { return }
            (self.control as? UIButton)?.setNeedsUpdateConfiguration()
            self.reportSize()
          }
        }
      }
    }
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
    case .button: return control is UIButton
    case .segmented: return control is UISegmentedControl
    }
  }

  private func apply(_ spec: ControlSpec) {
    // Apple's colours follow the app's theme, which Dart sends, not the OS
    // appearance.
    container.overrideUserInterfaceStyle = spec.dark ? .dark : .light
    control.isEnabled = spec.enabled
    control.accessibilityLabel = spec.label
    control.accessibilityHint = spec.hint
    if #available(iOS 18.0, *) {
      control.accessibilityExpandedStatus =
        switch spec.expanded {
        case true?: .expanded
        case false?: .collapsed
        case nil: .unsupported
        }
    }
    switch (spec.kind, control) {
    case (.toggle(let isOn), let toggle as UISwitch):
      toggle.onTintColor = spec.tint
      if toggle.isOn != isOn { toggle.setOn(isOn, animated: container.window != nil) }
    case (.slider(let value, let min, let max), let slider as UISlider):
      slider.tintColor = spec.tint
      slider.minimumValue = Float(min)
      slider.maximumValue = Float(max)
      if slider.value != Float(value) { slider.setValue(Float(value), animated: false) }
    case (.button(let content), let button as UIButton):
      if #available(iOS 26.0, *) { configureButton(button, content, tint: spec.tint) }
      // A loading button swallows presses, as the drawn one does; Apple's
      // indicator shows it busy.
      button.isUserInteractionEnabled = !content.loading
      (button as? ControlButton)?.accessibilitySelected = content.selected
      (button as? ControlButton)?.accessibilityBusy = content.loading
    case (.segmented(let titles, let selected), let segmented as UISegmentedControl):
      setTitles(segmented, titles)
      if segmented.selectedSegmentIndex != selected { segmented.selectedSegmentIndex = selected }
    default:
      break
    }
  }

  private func reportSize() {
    // A button applies its configuration at layout; its size follows it.
    control.layoutIfNeeded()
    let size = ownSize(control)
    guard size != reported else { return }
    reported = size
    channel.invokeMethod("size", arguments: sizeReport(size))
  }

  @objc private func pressed() {
    channel.invokeMethod("pressed", arguments: nil)
  }

  @objc private func changed() {
    switch control {
    case let toggle as UISwitch:
      channel.invokeMethod("changed", arguments: ["value": toggle.isOn])
    case let slider as UISlider:
      channel.invokeMethod("changed", arguments: ["value": Double(slider.value)])
    case let segmented as UISegmentedControl:
      channel.invokeMethod("changed", arguments: ["value": segmented.selectedSegmentIndex])
    default:
      break
    }
  }
}
