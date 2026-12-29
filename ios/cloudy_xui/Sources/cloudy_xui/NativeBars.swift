// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import CoreText
import Flutter
import UIKit

// The iOS 26+ bars: Apple's own UINavigationBar (here) and UITabBar
// (NativeTabBar.swift) in a platform view each, in Apple's glass and adaptive
// item colours, with the package's Onest, its sprite glyphs (rendered by Dart
// to template images) and the sapphire selection and CTA. Dart sends the whole
// bar as data (`update`); native reports what the user did, the extent the bar
// covers from its own edge of the screen (`extent`), which the page hands its
// body as padding, and how far its last line of words reaches (`words`), which
// holds the page's fade down to it.

/// The package's bundled Onest, registered with Core Text once. Its file is
/// the Flutter asset `packages/cloudy_xui/fonts/Onest-wght.ttf`, found through
/// the registrar's asset key lookup in the app bundle.
enum BarFonts {
  private static var postScriptName: String?

  static func register(_ registrar: FlutterPluginRegistrar) {
    guard postScriptName == nil else { return }
    let key = registrar.lookupKey(forAsset: "fonts/Onest-wght.ttf", fromPackage: "cloudy_xui")
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else {
      NSLog("cloudy_xui: no Onest at the asset key %@; the bars keep the system font", key)
      return
    }
    let url = URL(fileURLWithPath: path) as CFURL
    var error: Unmanaged<CFError>?
    if !CTFontManagerRegisterFontsForURL(url, .process, &error) {
      // An earlier engine in this process registering it first is fine.
      NSLog("cloudy_xui: Onest registration: %@", String(describing: error?.takeRetainedValue()))
    }
    let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url) as? [CTFontDescriptor]
    postScriptName = descriptors?.first.flatMap {
      CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String
    }
  }

  /// Onest at `size` on the variable font's `wght` axis at `weight`, else the
  /// system font at the nearest weight.
  static func onest(_ size: CGFloat, weight: CGFloat) -> UIFont {
    guard let name = postScriptName else {
      let system: UIFont.Weight = weight >= 600 ? .semibold : weight >= 500 ? .medium : .regular
      return .systemFont(ofSize: size, weight: system)
    }
    let wghtAxis = 0x7767_6874  // 'wght'
    let descriptor = UIFontDescriptor(fontAttributes: [
      .name: name,
      UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [
        wghtAxis: weight
      ],
    ])
    return UIFont(descriptor: descriptor, size: size)
  }
}

/// An ARGB colour Dart sent under `key`.
func barColor(_ map: [String: Any], _ key: String) -> UIColor? {
  (map[key] as? Int).map { UIColor(argb: UInt32(truncatingIfNeeded: $0)) }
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

/// A template glyph Dart rendered at 3x.
func barGlyph(_ raw: Any?) -> UIImage? {
  (raw as? FlutterStandardTypedData).flatMap {
    UIImage(data: $0.data, scale: 3)?.withRenderingMode(.alwaysTemplate)
  }
}

/// A bar item as Dart sends it.
struct BarItemSpec {
  let label: String
  let icon: UIImage?
  let enabled: Bool

  /// Nil for no item (Dart's null); a malformed item is dropped and logged.
  init?(_ raw: Any?) {
    if raw == nil || raw is NSNull { return nil }
    guard let map = raw as? [String: Any] else {
      NSLog("cloudy_xui: bar item dropped, not a map: %@", String(reflecting: raw))
      return nil
    }
    guard let label = map["label"] as? String else {
      NSLog("cloudy_xui: bar item dropped, label is %@", String(reflecting: map["label"]))
      return nil
    }
    guard let enabled = map["enabled"] as? Bool else {
      NSLog("cloudy_xui: bar item dropped, enabled is %@", String(reflecting: map["enabled"]))
      return nil
    }
    self.label = label
    self.enabled = enabled
    icon = barGlyph(map["icon"])
  }
}

/// Calls back after every layout, so its bar's extent stays current, and
/// after every move into or out of a window.
final class ReportingView: UIView {
  var onLayout: (() -> Void)?
  var onWindow: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    onLayout?()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    onWindow?()
  }
}

/// A platform view holding one bar: its channel, and the extent report.
class BarHost: NSObject, FlutterPlatformView {
  let container = ReportingView()
  let channel: FlutterMethodChannel
  private var lastExtent: CGFloat = -1
  private var lastWords: CGFloat?

  init(viewId: Int64, name: String, messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "\(name)/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    container.onLayout = { [weak self] in self?.reportExtent() }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "update" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.apply(call.arguments)
      result(nil)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { container }

  /// Apple's colours follow the app's theme, which Dart sends, not the OS
  /// appearance.
  func applyStyle(_ map: [String: Any]) {
    container.overrideUserInterfaceStyle = (map["dark"] as? Bool ?? false) ? .dark : .light
  }

  /// The bar's extent from its own screen edge; zero before it is laid out.
  func extent() -> CGFloat { 0 }

  /// How far the bar's last line of words reaches from the same edge; nil
  /// when it shows none.
  func words() -> CGFloat? { nil }

  func apply(_ args: Any?) {}

  func reportExtent() {
    let extent = extent()
    guard extent > 0 else { return }
    let words = words()
    guard extent != lastExtent || words != lastWords else { return }
    lastExtent = extent
    lastWords = words
    var report: [String: Any] = ["extent": Double(extent)]
    if let words { report["words"] = Double(words) }
    channel.invokeMethod("extent", arguments: report)
  }
}

/// A UINavigationBar that says when its own content was laid out, so the
/// extent and lines it shows are reported once it has settled.
final class ReportingNavBar: UINavigationBar {
  var onLayout: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    onLayout?()
  }
}

/// Hands each platform view its id, its creation params and the messenger
/// its channel rides: the bars' and the controls' views.
final class ChannelViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  private let make: (Int64, Any?, FlutterBinaryMessenger) -> FlutterPlatformView

  init(
    messenger: FlutterBinaryMessenger,
    make: @escaping (Int64, Any?, FlutterBinaryMessenger) -> FlutterPlatformView
  ) {
    self.messenger = messenger
    self.make = make
  }

  func createArgsCodec() -> any FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    make(viewId, args, messenger)
  }
}

// MARK: the top bar

/// A standalone UINavigationBar holding one item. A side menu's button or the
/// way back leading, the title and subtitle, the actions as one trailing group
/// sharing a capsule, the CTA as its own prominent sapphire item.
final class NavBarHost: BarHost, UINavigationBarDelegate {
  private static let ctaTag = -1
  private static let menuTag = -2

  private let bar = ReportingNavBar()
  private let page = UINavigationItem(title: "")
  /// The room of the status bar over it, as Dart lays the page out: UIKit's own
  /// safe area shrinks while a page is moved up, and the bar would slide on it.
  private lazy var top = bar.topAnchor.constraint(equalTo: container.topAnchor)
  private var lastArgs: Any?
  private var sizeObserver: NSObjectProtocol?
  private var wordsText = ""
  private var hasSubtitle = false

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    super.init(viewId: viewId, name: "cloudy_xui/navbar", messenger: messenger)
    bar.delegate = self
    bar.onLayout = { [weak self] in self?.reportExtent() }
    bar.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      top,
    ])
    bar.setItems([page], animated: false)
    apply(args)
    sizeObserver = NotificationCenter.default.addObserver(
      forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      guard let self else { return }
      self.apply(self.lastArgs)
    }
  }

  deinit {
    if let sizeObserver { NotificationCenter.default.removeObserver(sizeObserver) }
  }

  override func extent() -> CGFloat { bar.frame.height > 0 ? bar.frame.maxY : 0 }

  /// The lower edge of the last line of words the bar shows, in the bar's own
  /// space: its subtitle when it has one, else its title. Apple stacks the two
  /// lines and centres the block in the navigation bar's 44pt content area, so
  /// the bar's own scaled fonts tell where that line ends at every text size.
  override func words() -> CGFloat? {
    guard !wordsText.isEmpty else { return nil }
    let title = scaled(16, weight: 600, .subheadline)
    let subtitle = scaled(12, weight: 400, .caption1)
    let block = title.lineHeight + (hasSubtitle ? subtitle.lineHeight : 0)
    return Self.contentHeight / 2 + block / 2
  }

  /// The standard height of a navigation bar's content, in which Apple centres
  /// its title and subtitle.
  private static let contentHeight: CGFloat = 44

  override func apply(_ args: Any?) {
    guard let map = args as? [String: Any] else { return }
    lastArgs = args
    applyStyle(map)
    applyAppearance()
    top.constant = map["inset"] as? Double ?? 0
    let title = map["title"] as? String ?? ""
    page.title = title
    let subtitle = map["subtitle"] as? String
    if #available(iOS 26.0, *) {
      page.subtitle = subtitle
    }
    hasSubtitle = subtitle.map { !$0.isEmpty } ?? false
    wordsText = subtitle.flatMap { $0.isEmpty ? nil : $0 } ?? title
    page.leftBarButtonItems = BarItemSpec(map["menu"]).map { [barItem($0, tag: Self.menuTag)] }
    page.rightBarButtonItems = trailingItems(map)
  }

  /// Apple's default bar with Onest at the web's sizes: the title
  /// `.logo-name` 600 16, the subtitle the caption 400 12, the items `.btn`
  /// 500 14, each scaled with Dynamic Type as Apple's bar scales that slot.
  /// Fonts only, so Apple keeps its adaptive colours.
  private func applyAppearance() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithDefaultBackground()
    appearance.titleTextAttributes = [.font: scaled(16, weight: 600, .subheadline)]
    if #available(iOS 26.0, *) {
      appearance.subtitleTextAttributes = [.font: scaled(12, weight: 400, .caption1)]
    }
    let items = UIBarButtonItemAppearance(style: .plain)
    items.normal.titleTextAttributes = [.font: scaled(14, weight: 500, .body)]
    appearance.buttonAppearance = items
    appearance.doneButtonAppearance = items
    appearance.prominentButtonAppearance = items
    bar.standardAppearance = appearance
    bar.scrollEdgeAppearance = appearance
    bar.compactAppearance = appearance
  }

  /// Onest at `size`, grown with the user's text size as `style` grows, no
  /// further than the extra-extra-large size. That is how Apple's own bar
  /// sizes these slots (measured on iOS 27, its fonts read at the large and
  /// the accessibility extra-extra-large settings): the title `.subheadline`
  /// 15 -> 19, the subtitle `.caption1` 12 -> 16, the items `.body` 17 -> 21.
  private func scaled(_ size: CGFloat, weight: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
    // The sizes up to the cap, smallest first: `UIContentSizeCategory` is
    // `Comparable` only from iOS 17, under the package's iOS 15 floor.
    let uncapped: [UIContentSizeCategory] = [
      .unspecified, .extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge,
    ]
    let preferred = UIApplication.shared.preferredContentSizeCategory
    let category = uncapped.contains(preferred) ? preferred : .extraExtraLarge
    return UIFontMetrics(forTextStyle: style).scaledFont(
      for: BarFonts.onest(size, weight: weight),
      compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
  }

  /// The CTA trailing, split from the actions by a fixed space, the actions
  /// before it in Dart's order (rightBarButtonItems run trailing to leading).
  private func trailingItems(_ map: [String: Any]) -> [UIBarButtonItem] {
    var items: [UIBarButtonItem] = []
    if let cta = BarItemSpec(map["cta"]) {
      let item = barItem(cta, tag: Self.ctaTag)
      if #available(iOS 26.0, *) { item.style = .prominent }
      item.tintColor = barColor(map, "accent")
      // A disabled CTA's label reads `--text-disabled`, as the web's
      // disabled filled button does; the drawn label never dims itself.
      if let ink = barColor(map, cta.enabled ? "onAccent" : "textDisabled") {
        inkCta(item, cta, ink)
      }
      items.append(item)
      items.append(.fixedSpace(0))
    }
    let actions = (map["actions"] as? [Any] ?? []).compactMap(BarItemSpec.init)
    for (index, spec) in actions.enumerated().reversed() {
      items.append(barItem(spec, tag: index))
    }
    return items
  }

  /// The CTA's label in the web's on-accent ink: iOS 26's prominent item
  /// paints a title or a template image white over its fill and takes no
  /// title colour (its appearance's and the item's own title attributes
  /// measured ignored on the iOS 27 simulator), so the label goes in as an
  /// image drawn in the ink, kept in its own colours; the item keeps the
  /// label as its accessibility label.
  private func inkCta(_ item: UIBarButtonItem, _ spec: BarItemSpec, _ ink: UIColor) {
    if let icon = spec.icon {
      item.image = icon.withTintColor(ink, renderingMode: .alwaysOriginal)
      return
    }
    let attributes: [NSAttributedString.Key: Any] = [
      .font: scaled(14, weight: 500, .body), .foregroundColor: ink,
    ]
    let text = spec.label as NSString
    let size = text.size(withAttributes: attributes)
    // The bar insets a title 16pt a side and an image 6, measured on the
    // iOS 27 simulator: 10 more a side keeps the title item's capsule.
    let pad: CGFloat = 10
    let image = UIGraphicsImageRenderer(
      size: CGSize(width: size.width + 2 * pad, height: ceil(size.height))
    ).image { _ in text.draw(at: CGPoint(x: pad, y: 0), withAttributes: attributes) }
    item.title = nil
    item.image = image.withRenderingMode(.alwaysOriginal)
  }

  private func barItem(_ spec: BarItemSpec, tag: Int) -> UIBarButtonItem {
    let item =
      spec.icon.map {
        UIBarButtonItem(image: $0, style: .plain, target: self, action: #selector(tapped(_:)))
      }
      ?? UIBarButtonItem(
        title: spec.label, style: .plain, target: self, action: #selector(tapped(_:)))
    item.accessibilityLabel = spec.label
    item.isEnabled = spec.enabled
    item.tag = tag
    return item
  }

  @objc private func tapped(_ sender: UIBarButtonItem) {
    switch sender.tag {
    case Self.menuTag: channel.invokeMethod("menu", arguments: nil)
    case Self.ctaTag: channel.invokeMethod("cta", arguments: nil)
    default: channel.invokeMethod("action", arguments: ["index": sender.tag])
    }
  }

  func position(for bar: UIBarPositioning) -> UIBarPosition { .topAttached }
}
