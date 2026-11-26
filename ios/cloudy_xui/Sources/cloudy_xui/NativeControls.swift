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
  /// distinct"), and Apple's plain button, a notice strip's action: tinted
  /// text, no background and no glass.
  enum Style: String {
    case fill, primary, secondary, danger, plain
  }

  let style: Style
  let size: UIButton.Configuration.Size
  let title: String?
  let image: UIImage?
  let loading: Bool

  /// Apple's three sizes, as Dart names them.
  static let sizes: [(String, UIButton.Configuration.Size)] = [
    ("small", .small), ("medium", .medium), ("large", .large),
  ]

  init(
    style: Style, size: UIButton.Configuration.Size, title: String?, image: UIImage?, loading: Bool
  ) {
    self.style = style
    self.size = size
    self.title = title
    self.image = image
    self.loading = loading
  }

  init?(_ map: [String: Any]) {
    guard
      let style = (map["style"] as? String).flatMap(Style.init(rawValue:)),
      let size = ButtonSpec.sizes.first(where: { $0.0 == map["size"] as? String })?.1,
      let loading = map["loading"] as? Bool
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
  }
}

/// Apple's button, a kind of its own beside the select's pop-up button.
final class ControlButton: UIButton {}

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
/// UIKit opens it from the real button. It keeps the options it shows, the
/// pick the user made included.
final class SelectButton: UIButton {
  var shown: SelectSpec?
}

/// A control as Dart sends it.
struct ControlSpec {
  enum Kind: Equatable {
    case toggle(isOn: Bool, busy: Bool)
    case slider(value: Double, min: Double, max: Double)
    case button(ButtonSpec)
    case segmented(titles: [String], selected: Int, rtl: Bool)
    case select(SelectSpec, invalid: Bool)
    case progress(value: Double)
    case spinner
  }

  let kind: Kind
  /// Whether the user can use the control; true for a kind that takes no
  /// touch (the progress view, the spinner), for which Dart sends none.
  let enabled: Bool
  /// Whether the control's accessibility elements stay hidden: a Flutter node
  /// of the control's own speaks for it, or it is decorative.
  let accessibilityHidden: Bool
  let tint: UIColor
  let dark: Bool

  init?(_ raw: Any?) {
    guard
      let map = raw as? [String: Any],
      let tint = barColor(map, "tint"),
      let dark = map["dark"] as? Bool,
      let accessibilityHidden = map["accessibilityHidden"] as? Bool
    else { return nil }
    switch map["kind"] as? String {
    case "switch":
      guard let isOn = map["value"] as? Bool, let busy = map["busy"] as? Bool else { return nil }
      kind = .toggle(isOn: isOn, busy: busy)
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
        titles.indices.contains(selected), let rtl = map["rtl"] as? Bool
      else { return nil }
      kind = .segmented(titles: titles, selected: selected, rtl: rtl)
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
    self.accessibilityHidden = accessibilityHidden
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
/// glass, secondary clear glass, danger glass in Apple's destructive role,
/// plain Apple's plain button, its title in `tint`.
@available(iOS 26.0, *)
func configureButton(_ button: UIButton, _ spec: ButtonSpec, tint: UIColor) {
  var config: UIButton.Configuration
  switch spec.style {
  case .fill: config = .prominentGlass()
  case .primary, .danger: config = .glass()
  case .secondary: config = .clearGlass()
  case .plain: config = .plain()
  }
  config.buttonSize = spec.size
  // The destructive role alone leaves a glass title in the label colour
  // (measured on the iOS 27 simulator), so its red goes on as well.
  if spec.style == .danger { config.baseForegroundColor = .systemRed }
  config.title = spec.title
  // UIKit wraps a configuration title whose box falls short of the intrinsic
  // size (measured on the iOS 27.0 simulator); the slot keeps the label on
  // one line ending in `…` instead.
  config.titleLineBreakMode = .byTruncatingTail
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
/// bar glyphs' 20pt box. One tier stands for all four glass ones: on the iOS
/// 27.0 simulator every shape of every glass tier measured alike, and
/// measuring all four took 137 to 174 ms; a view's own report corrects any
/// tier that ever draws otherwise. The plain button (`plain` under each
/// size) draws a glyph alone in a shorter box than glass (40x30 against
/// 40x40 at the small size), so it is measured on its own.
@available(iOS 26.0, *)
func buttonMetrics() -> [String: Any] {
  var sizes: [String: Any] = [:]
  for (name, size) in ButtonSpec.sizes {
    var tier = buttonShapes(.primary, size)
    tier["plain"] = buttonShapes(.plain, size)
    sizes[name] = tier
  }
  return sizes
}

/// What UIKit draws a button of `style` at at `size`, each shape's width
/// less its title, and the title font.
@available(iOS 26.0, *)
private func buttonShapes(_ style: ButtonSpec.Style, _ size: UIButton.Configuration.Size)
  -> [String: Any]
{
  let glyph = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { _ in }
    .withRenderingMode(.alwaysTemplate)
  let reference = "Measure"
  func drawn(_ title: String?, _ image: UIImage?, loading: Bool) -> UIButton {
    let button = UIButton(type: .system)
    configureButton(
      button, ButtonSpec(style: style, size: size, title: title, image: image, loading: loading),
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
  return [
    "font": Double(font.pointSize),
    "title": lessTitle(titled),
    "glyphTitle": lessTitle(drawn(reference, glyph, loading: false)),
    "spinnerTitle": lessTitle(drawn(reference, nil, loading: true)),
    "glyph": sizeReport(ownSize(drawn(nil, glyph, loading: false))),
  ]
}

/// Apple's segmented control with Onest on its titles at Apple's own sizes
/// and weights (13pt regular, the selected segment 13pt medium, read off a
/// live control on iOS 27), which Apple keeps as the text size grows (its own
/// control measured 174x31 for Day, Week, Month at both the large and the
/// extra-extra-large text size on the iOS 27.0 simulator). Which way its
/// segments run is the text direction Dart sends (`setDirection`).
func segmentedControl() -> UISegmentedControl {
  let segmented = UISegmentedControl()
  segmented.setTitleTextAttributes([.font: BarFonts.onest(13, weight: 400)], for: .normal)
  segmented.setTitleTextAttributes([.font: BarFonts.onest(13, weight: 500)], for: .selected)
  return segmented
}

/// Runs `segmented`'s segments from the right when `rtl`, else from the left,
/// whatever the app's own layout direction: the keys Dart lays over them run
/// in the same direction.
func setDirection(_ segmented: UISegmentedControl, rtl: Bool) {
  let wanted: UISemanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
  guard segmented.semanticContentAttribute != wanted else { return }
  segmented.semanticContentAttribute = wanted
  segmented.setNeedsLayout()
}

/// Puts `titles` on `segmented`, in reading order, unless it shows them already.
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
/// greyed. A pick calls `pick` with the option's index. The menu is rebuilt
/// only when the options or the pick it shows change, so an update of
/// anything else leaves an open menu up.
@available(iOS 26.0, *)
func configureSelect(
  _ button: SelectButton, _ spec: SelectSpec, danger: UIColor?, pick: @escaping (Int) -> Void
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
    pick: { _ in })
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
  "{kind: switch, value: bool, busy: bool | kind: slider, finite value, min < max"
  + " | kind: button, style: fill|primary|secondary|danger|plain, size: small|medium|large,"
  + " title: string?, icon: PNG bytes?, loading: bool"
  + " | kind: segmented, segments: [string], value: an index into them, rtl: bool"
  + " | kind: select, options: [string], optionsEnabled: [bool] as many,"
  + " value: an index into them, invalid: bool"
  + " | kind: progress, value: 0...1 | kind: spinner}"
  + " with {enabled: bool (none for progress and spinner), tint: ARGB int, dark: bool,"
  + " accessibilityHidden: bool}"

/// Keeps each view it covers transparent while the launch screen lies over
/// Flutter's UI. The engine adds every platform view to the FlutterView above
/// the launch screen it lays over the first frame and fades out once that
/// frame is drawn (engine 5f77625673, `FlutterPlatformViewsController.mm`
/// `bringLayersIntoView`, `SplashScreenManager.swift`), so a control on the
/// first frame showed on the bare launch screen for 8 to 9 frames with this
/// package and 12 to 14 in a package-free app (iOS 27.0 simulator). The first
/// cover on a screen that has not shown Flutter's UI (`shows`) takes its
/// launch screen (`launchScreen`); from then on a view is hidden while that
/// launch screen is in the window, until the screen first shows Flutter's UI,
/// which latches.
/// With no launch screen taken (none configured, a pushed or presented screen,
/// a first cover after the launch screen left), a view shows at once. A
/// covered view in the window as the fade starts fades in inside the fade's
/// own animation, as the page under it does; one joining the window during
/// the fade takes the rest of it; any other shows once `shows` turns true,
/// which the engine sets as the launch screen leaves the view, in the same
/// main-loop turn, and only while the screen's view is in a window. A screen
/// first covered after Flutter's first frame, while the launch screen still
/// fades, shows its controls over that fade: the engine hands the launch
/// screen over (`splashScreenView`) only until the fade starts. The watch
/// moves with `screen`: a new screen's watch replaces the old one's, and
/// whatever waited on the old one shows.
final class LaunchCover<Screen: NSObject> {
  private let screen: () -> Screen?
  private let shows: KeyPath<Screen, Bool>
  private let launchScreen: (Screen) -> UIView?
  /// The screen the cover last watched.
  private(set) weak var watched: Screen?
  /// The watched screen's launch screen, until that screen shows Flutter's UI,
  /// the watch moves, or the launch screen is deallocated.
  private weak var launch: UIView?
  private var watches: [NSKeyValueObservation] = []
  private let covered = NSHashTable<UIView>.weakObjects()

  init(
    screen: @escaping () -> Screen?, shows: KeyPath<Screen, Bool>,
    launchScreen: @escaping (Screen) -> UIView?
  ) {
    self.screen = screen
    self.shows = shows
    self.launchScreen = launchScreen
  }

  func cover(_ view: ReportingView) {
    guard let current = screen() else { return }
    watch(current)
    guard let launch, launch.window != nil else { return }
    view.alpha = 0
    covered.add(view)
    view.onWindow = { [weak self, weak view] in
      guard let self, let view else { return }
      self.joined(view)
    }
  }

  private func watch(_ current: Screen) {
    guard current !== watched else { return }
    release()
    watched = current
    guard !current[keyPath: shows], let launch = launchScreen(current) else { return }
    self.launch = launch
    watches.append(
      current.observe(shows) { [weak self] screen, _ in
        guard let self, screen[keyPath: self.shows] else { return }
        self.release()
      })
    // The fade sets the launch screen's alpha inside its animation block,
    // where this runs.
    watches.append(
      launch.observe(\.alpha) { [weak self] launch, _ in
        guard let self, launch.alpha < 1 else { return }
        // A view outside the window kept no animation set here: it showed
        // whole over the fading launch screen once the engine added it (iOS
        // 27.0 simulator), so it waits to join.
        for view in self.covered.allObjects where view.window != nil {
          view.alpha = 1
          self.covered.remove(view)
        }
      })
  }

  /// A covered view joining the window mid-fade runs the fade's own timing,
  /// from transparent.
  private func joined(_ view: UIView) {
    guard covered.contains(view), view.window != nil, let launch, launch.window != nil,
      let fade = launch.layer.animation(forKey: "opacity")?.copy() as? CABasicAnimation
    else { return }
    // The copy is this view's alone; UIKit's delegate stays with the launch
    // screen's fade.
    fade.delegate = nil
    fade.isAdditive = false
    fade.fromValue = 0
    fade.toValue = 1
    fade.beginTime = view.layer.convertTime(fade.beginTime, from: launch.layer)
    UIView.performWithoutAnimation { view.alpha = 1 }
    view.layer.add(fade, forKey: "opacity")
    covered.remove(view)
  }

  /// Stops watching, and shows whatever waited.
  private func release() {
    for watch in watches { watch.invalidate() }
    watches = []
    launch = nil
    for view in covered.allObjects { view.alpha = 1 }
    covered.removeAllObjects()
  }
}

extension LaunchCover where Screen == FlutterViewController {
  /// What tells a FlutterViewController shows Flutter's UI.
  static var displaying: KeyPath<FlutterViewController, Bool> { \.isDisplayingFlutterUI }

  /// A FlutterViewController's launch screen, until its fade starts.
  static func launchScreen(of controller: FlutterViewController) -> UIView? {
    controller.splashScreenView
  }

  /// The cover the controls of `registrar`'s engine share, over the launch
  /// screen of whichever FlutterViewController the engine shows.
  static func controlCover(for registrar: FlutterPluginRegistrar)
    -> LaunchCover<FlutterViewController>
  {
    LaunchCover(
      screen: { [weak registrar] in registrar?.viewController as? FlutterViewController },
      shows: displaying, launchScreen: launchScreen(of:))
  }
}

/// One Apple control in a platform view.
final class ControlHost: NSObject, FlutterPlatformView {
  private let container = ReportingView()
  /// A UIControl, or a view that takes no touch (the progress view, the
  /// spinner).
  private let control: UIView
  private let channel: FlutterMethodChannel
  private var reported: CGSize?
  /// Whether a switch refuses the user's flips: the app's request runs.
  private var busy = false

  /// Nil, logged, for creation params naming no control this host builds.
  init?(
    viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger,
    cover: LaunchCover<FlutterViewController>
  ) {
    guard let spec = ControlSpec(args) else {
      NSLog("cloudy_xui: no native control for %@; wanted %@", String(describing: args), controlShape)
      return nil
    }
    switch spec.kind {
    case .toggle: control = UISwitch()
    case .slider: control = UISlider()
    case .button: control = ControlButton(type: .system)
    case .segmented: control = segmentedControl()
    case .select: control = SelectButton(type: .system)
    case .progress: control = progressView()
    case .spinner: control = spinnerView()
    }
    channel = FlutterMethodChannel(name: "cloudy_xui/control/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    cover.cover(container)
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
    // Inside a Flutter scrollable the engine's accessibility hit test never
    // asks a platform view's native subtree (flutter/flutter#194389), so the
    // control's own Flutter node speaks for it, and UIKit's element would be
    // a second stop. A view scrolled into the list's cache extent leaves the
    // window, and there the hidden flag alone still let a slider's and a
    // segmented control's elements through (XCUITest, iOS 27.0 simulator):
    // the container lists none of its own.
    container.accessibilityElementsHidden = spec.accessibilityHidden
    container.accessibilityElements = spec.accessibilityHidden ? [] : nil
    (control as? UIControl)?.isEnabled = spec.enabled
    switch (spec.kind, control) {
    case (.toggle(let isOn, let busy), let toggle as UISwitch):
      toggle.onTintColor = spec.tint
      // A busy switch keeps its enabled look (`isEnabled`) and takes no new
      // touch, as a loading button does.
      self.busy = busy
      toggle.isUserInteractionEnabled = !busy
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
    case (.select(let select, let invalid), let button as SelectButton):
      if #available(iOS 26.0, *) {
        configureSelect(button, select, danger: invalid ? spec.tint : nil) { [weak self] index in
          self?.channel.invokeMethod("changed", arguments: ["value": index])
          // The pick retitled the button, which relays out no view on glass
          // (its frame kept the old title's width on the iOS 27.0
          // simulator), and an app taking the pick sends no update: the new
          // size goes from here, once UIKit applied the new title.
          DispatchQueue.main.async { self?.reportSize() }
        }
      }
    case (.segmented(let titles, let selected, let rtl), let segmented as UISegmentedControl):
      setDirection(segmented, rtl: rtl)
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
      // Busy refuses a flip whatever brought it (a touch that began before
      // busy landed): the switch goes back on its own animation, and the app
      // hears nothing.
      guard !busy else {
        toggle.setOn(!toggle.isOn, animated: true)
        return
      }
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
