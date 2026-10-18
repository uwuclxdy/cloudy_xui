import Flutter
import UIKit

// The iOS 26+ controls (cloudy's ruling, 2026-10-13): Apple's own UISwitch,
// UISlider, UIButton, UISegmentedControl, pop-up menu button (the select),
// UIProgressView and medium UIActivityIndicatorView (the spinner), one per
// platform view, in Apple's colours, shape and motion, the sapphire Dart
// sends where cloudy picked it (the switch's on-track, the filled button's
// glass, the spinner, 2026-10-18) and where Apple shows its tint (the
// slider's filled track, the progress view's fill), the danger Dart sends on
// an invalid select's title and chevrons, Onest on the titles. Dart sends the
// control as data at creation and in each `update`, and asks a select to
// open its menu (`primaryAction`); native reports each user change
// (`changed`) or press (`pressed`) and the control's own size (`size`),
// which Dart lays the view out at.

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

/// A select as Dart sends it: the options' titles, which take a pick, and
/// the picked one's index.
struct SelectSpec: Equatable {
  let titles: [String]
  let enabled: [Bool]
  let selected: Int

  init(titles: [String], enabled: [Bool], selected: Int) {
    self.titles = titles
    self.enabled = enabled
    self.selected = selected
  }

  init?(_ map: [String: Any]) {
    guard
      let titles = map["options"] as? [String], let enabled = map["optionsEnabled"] as? [Bool],
      titles.count == enabled.count, let selected = map["value"] as? Int,
      titles.indices.contains(selected)
    else { return nil }
    self.init(titles: titles, enabled: enabled, selected: selected)
  }
}

/// Apple's pop-up menu button: the menu hangs off the button itself, so
/// UIKit opens it from the real button and VoiceOver focus returns to it.
/// It keeps the options it shows, the pick the user made included.
final class SelectButton: UIButton {
  var shown: SelectSpec?
  /// Whether Dart named the field, so the title reads as the value.
  var labelled = false
}

/// A control as Dart sends it.
struct ControlSpec {
  enum Kind: Equatable {
    case toggle(isOn: Bool)
    case slider(value: Double, min: Double, max: Double)
    case button(ButtonSpec)
    case segmented(titles: [String], selected: Int)
    case select(SelectSpec, invalid: Bool)
    case progress(value: Double)
    case spinner
  }

  let kind: Kind
  /// Whether the user can use the control; true for a kind that takes no
  /// touch (the progress view, the spinner), for which Dart sends none.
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
    case "select":
      guard let select = SelectSpec(map), let invalid = map["invalid"] as? Bool else { return nil }
      kind = .select(select, invalid: invalid)
    case "progress":
      guard let value = map["value"] as? Double, (0...1).contains(value) else { return nil }
      kind = .progress(value: value)
    case "spinner":
      kind = .spinner
    default:
      return nil
    }
    switch kind {
    case .progress, .spinner:
      enabled = true
    default:
      guard let enabled = map["enabled"] as? Bool else { return nil }
      self.enabled = enabled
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
    self.tint = tint
    self.dark = dark
  }
}

/// The size UIKit draws a control at. Its intrinsic size is its alignment
/// rect, which the drawing can overhang (a switch's track), so the view Dart
/// sizes and the focus ring around it grow by the alignment insets.
private func ownSize(_ control: UIView) -> CGSize {
  let intrinsic = control.intrinsicContentSize
  let drawn = control.frame(forAlignmentRect: CGRect(origin: .zero, size: intrinsic)).size
  return CGSize(
    width: intrinsic.width == UIView.noIntrinsicMetric ? UIView.noIntrinsicMetric : drawn.width,
    height: intrinsic.height == UIView.noIntrinsicMetric
      ? control.sizeThatFits(.zero).height : drawn.height)
}

/// A size as Dart reads it: a control with no width of its own (the slider,
/// the progress view) reports none and fills what Dart gives it.
private func sizeReport(_ size: CGSize) -> [String: Any] {
  let width: Any = size.width == UIView.noIntrinsicMetric ? NSNull() : Double(size.width)
  return ["width": width, "height": Double(size.height)]
}

/// Each kind's size, for the launch probe: Dart lays the first view of a kind
/// out at it, on whatever frame that view mounts. A button and a segmented
/// control size by their content instead (`controlMetrics`).
func controlSizes() -> [String: Any] {
  [
    "switch": sizeReport(ownSize(UISwitch())), "slider": sizeReport(ownSize(UISlider())),
    "spinner": sizeReport(ownSize(spinnerView())), "progress": sizeReport(ownSize(progressView())),
  ]
}

/// Apple's medium activity indicator, turning from the start: Apple's own
/// keeps turning under Reduce Motion (measured on the iOS 27.0 simulator).
func spinnerView() -> UIActivityIndicatorView {
  let spinner = UIActivityIndicatorView(style: .medium)
  spinner.startAnimating()
  return spinner
}

/// Apple's progress view in its default style: its own track under the fill.
func progressView() -> UIProgressView {
  UIProgressView(progressViewStyle: .default)
}

/// The title font: Onest at the web's `.btn` label size for Apple's button
/// size (`.btn-sm` 12, `.btn` 14, `.btn-lg` 16, at 500, as the top bar's
/// items set it), grown with the user's text size as Apple's own title font
/// for that size grows.
private func buttonFont(_ apple: UIFont?, _ size: UIButton.Configuration.Size) -> UIFont {
  scaledOnest(apple, size == .small ? 12 : size == .large ? 16 : 14, weight: 500)
}

/// Onest at `points` and `weight`, grown with the user's text size as
/// `apple`, the title font UIKit picked, grows.
private func scaledOnest(_ apple: UIFont?, _ points: CGFloat, weight: CGFloat) -> UIFont {
  let style = (apple?.fontDescriptor.object(forKey: .textStyle) as? String)
    .map(UIFont.TextStyle.init(rawValue:)) ?? .body
  return UIFontMetrics(forTextStyle: style).scaledFont(for: BarFonts.onest(points, weight: weight))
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

/// Dresses `button` as Apple's pop-up menu button on glass (cloudy's pick,
/// 2026-10-18) showing `spec`: its title the picked option's in Onest at the
/// web select's 14 / 400 (grown with the user's text size), set on every
/// call, Apple's chevrons beside it, both in Apple's label colour, or in
/// `danger` when Dart sends one (an invalid select), and the options as a
/// single-selection menu with the picked row checked and the disabled ones
/// greyed. With a field label (`labelled`) VoiceOver reads it, then the
/// title as the value; without one the title is the button's own label, read
/// once. A pick calls `pick` with the option's index. The menu is rebuilt
/// only when the options or the pick it shows change, so an update of
/// anything else leaves an open menu up.
@available(iOS 26.0, *)
func configureSelect(
  _ button: SelectButton, _ spec: SelectSpec, danger: UIColor?, labelled: Bool,
  pick: @escaping (Int) -> Void
) {
  var config = button.configuration ?? .glass()
  config.indicator = .popup
  // The glass title ignores the button's tint (measured on the iOS 27.0
  // simulator); its foreground carries the danger.
  config.baseForegroundColor = danger
  config.title = spec.titles[spec.selected]
  config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
    var outgoing = incoming
    outgoing.font = scaledOnest(incoming.font, 14, weight: 400)
    return outgoing
  }
  button.configuration = config
  button.showsMenuAsPrimaryAction = true
  button.changesSelectionAsPrimaryAction = true
  button.labelled = labelled
  button.accessibilityValue = labelled ? spec.titles[spec.selected] : nil
  guard button.shown != spec else { return }
  button.shown = spec
  let menu = UIMenu(
    options: .singleSelection,
    children: spec.titles.enumerated().map { index, title in
      menuRow(title, enabled: spec.enabled[index], checked: index == spec.selected) {
        [weak button] in
        guard let button, let shown = button.shown else { return }
        // A row of rows the options have since replaced, which UIKit may run
        // after the re-render below: its index names another option now, so
        // it picks nothing and the button goes back to what it shows.
        let current = shown.titles == spec.titles && shown.enabled == spec.enabled
        let picked = current ? index : shown.selected
        // What the button shows now, so an update keeping the app's own
        // pick tells it apart and snaps it back.
        button.shown = SelectSpec(titles: shown.titles, enabled: shown.enabled, selected: picked)
        button.configuration?.title = shown.titles[picked]
        button.accessibilityValue = button.labelled ? shown.titles[picked] : nil
        // UIKit retitles the button from its own menu's checked row once
        // this returns, and a menu re-rendered while open picks in a copy
        // (the title went back to the old row on the iOS 27.0 simulator):
        // the button's menu takes the pick too.
        for (row, element) in (button.menu?.children ?? []).enumerated() {
          (element as? UIAction)?.state = row == picked ? .on : .off
        }
        if current { pick(index) }
      }
    })
  button.menu = menu
  // An open menu keeps the rows it was built with: re-render it in place, so
  // a pick on the old rows lands before this update's reply, where Dart's
  // in-flight guard drops it.
  button.contextMenuInteraction?.updateVisibleMenu { _ in menu }
}

/// What UIKit draws a select at, for the launch probe: Dart lays every
/// select out at it, on whatever frame that select mounts. Its width leaves
/// the title out, which Dart measures in the title font native reports
/// (`font`), as Apple's pop-up button is as wide as the picked title.
@available(iOS 26.0, *)
func selectMetrics() -> [String: Any] {
  let reference = "Measure"
  let select = SelectButton(type: .system)
  configureSelect(
    select, SelectSpec(titles: [reference], enabled: [true], selected: 0), danger: nil,
    labelled: false, pick: { _ in })
  select.layoutIfNeeded()
  let font = select.titleLabel?.font ?? scaledOnest(nil, 14, weight: 400)
  let titleWidth = (reference as NSString).size(withAttributes: [.font: font]).width
  let own = ownSize(select)
  return [
    "font": Double(font.pointSize),
    "title": ["width": Double(own.width - titleWidth), "height": Double(own.height)],
  ]
}

/// Every content-sized kind's metrics, for the launch probe and again after
/// each change of the user's text size.
@available(iOS 26.0, *)
func controlMetrics() -> [String: Any] {
  ["button": buttonMetrics(), "segmented": segmentedMetrics(), "select": selectMetrics()]
}

/// The wire shape every `update` must take, for the error naming a bad one.
private let controlShape =
  "{kind: switch, value: bool | kind: slider, finite value, min < max"
  + " | kind: button, style: fill|primary|secondary|danger, size: small|medium|large,"
  + " title: string?, icon: PNG bytes?, loading: bool, selected: bool"
  + " | kind: segmented, segments: [string], value: an index into them"
  + " | kind: select, options: [string], optionsEnabled: [bool] as many,"
  + " value: an index into them, invalid: bool"
  + " | kind: progress, value: 0...1 | kind: spinner}"
  + " with {enabled: bool (none for progress and spinner), tint: ARGB int, dark: bool,"
  + " label: string?, hint: string?, expanded: bool?}"

/// One Apple control in a platform view.
final class ControlHost: NSObject, FlutterPlatformView {
  private let container = ReportingView()
  /// A UIControl, or a view that takes no touch (the progress view, the
  /// spinner).
  private let control: UIView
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
    case .select: control = SelectButton(type: .system)
    case .progress: control = progressView()
    case .spinner: control = spinnerView()
    }
    channel = FlutterMethodChannel(name: "cloudy_xui/control/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    control.frame = container.bounds
    control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    container.addSubview(control)
    switch control {
    case is SelectButton:
      // A pick reports from its menu row.
      break
    case let button as UIButton:
      button.addTarget(self, action: #selector(pressed), for: .primaryActionTriggered)
    case let control as UIControl:
      control.addTarget(self, action: #selector(changed), for: .valueChanged)
    default:
      // The progress view and the spinner report nothing.
      break
    }
    apply(spec, animated: false)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      if call.method == "primaryAction" {
        self.runPrimaryAction(result)
        return
      }
      guard call.method == "update" else {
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
      self.apply(spec, animated: true)
      result(nil)
      // Dart lays new content out at what it derives from the launch
      // metrics, so the size UIKit draws goes back even when unchanged.
      self.reported = nil
      self.reportSize()
    }
    container.onLayout = { [weak self] in self?.reportSize() }
    // A new text size regrows a button's title without a new frame, and a
    // new display scale (the window moving to another screen) moves the pixel
    // grid UIKit rounds the control to, which Flutter, keeping the view's
    // point size, may never relay out. The handler runs before UIKit
    // re-applies the button's configuration (a report from inside it read the
    // old size on the iOS 27.0 simulator), so the button re-applies it and
    // reports on the next turn of the main loop.
    if #available(iOS 17.0, *) {
      // The factory builds every view on the main thread.
      MainActor.assumeIsolated {
        _ = container.registerForTraitChanges([
          UITraitPreferredContentSizeCategory.self, UITraitDisplayScale.self,
        ]) {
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
    case .button: return control is ControlButton
    case .segmented: return control is UISegmentedControl
    case .select: return control is SelectButton
    case .progress: return control is UIProgressView
    case .spinner: return control is UIActivityIndicatorView
    }
  }

  /// Opens a select's menu off its own button, for a key on the Flutter
  /// side; the menu then runs as a tap's would.
  private func runPrimaryAction(_ result: FlutterResult) {
    guard let select = control as? SelectButton else {
      result(
        FlutterError(
          code: "bad-control", message: "primaryAction runs only on a select",
          details: String(describing: type(of: control))))
      return
    }
    guard #available(iOS 17.4, *) else {
      result(FlutterError(code: "unsupported", message: "performPrimaryAction needs iOS 17.4", details: nil))
      return
    }
    select.performPrimaryAction()
    result(nil)
  }

  /// Shows `spec`; a progress view animates a new value in when `animated`
  /// (an update), never its first one.
  private func apply(_ spec: ControlSpec, animated: Bool) {
    // Apple's colours follow the app's theme, which Dart sends, not the OS
    // appearance.
    container.overrideUserInterfaceStyle = spec.dark ? .dark : .light
    (control as? UIControl)?.isEnabled = spec.enabled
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
    case (.select(let select, let invalid), let button as SelectButton):
      if #available(iOS 26.0, *) {
        configureSelect(
          button, select, danger: invalid ? spec.tint : nil, labelled: spec.label != nil
        ) { [weak self] index in
          self?.channel.invokeMethod("changed", arguments: ["value": index])
          // The pick retitled the button, which relays out no view on glass
          // (its frame kept the old title's width on the iOS 27.0
          // simulator), and an app taking the pick sends no update: the new
          // size goes from here, once UIKit applied the new title.
          DispatchQueue.main.async { self?.reportSize() }
        }
      }
    case (.segmented(let titles, let selected), let segmented as UISegmentedControl):
      setTitles(segmented, titles)
      if segmented.selectedSegmentIndex != selected { segmented.selectedSegmentIndex = selected }
    case (.progress(let value), let bar as UIProgressView):
      // The fill takes the tint; the track stays Apple's (cloudy's pick,
      // 2026-10-18).
      bar.progressTintColor = spec.tint
      if bar.progress != Float(value) { bar.setProgress(Float(value), animated: animated) }
    case (.spinner, let spinner as UIActivityIndicatorView):
      spinner.color = spec.tint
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
