// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import Flutter
import UIKit

/// A standalone UITabBar: the items with the sprite glyphs, their labels and
/// count badges in the web chip's colours, the selection in sapphire, every
/// selection reported to Dart and pushed back from it.
final class TabBarHost: BarHost, UITabBarDelegate {
  private let bar = UITabBar()

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    super.init(viewId: viewId, name: "cloudy_xui/tabbar", messenger: messenger)
    bar.delegate = self
    bar.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      bar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
    ])
    apply(args)
  }

  override func extent() -> CGFloat {
    bar.frame.height > 0 ? container.bounds.height - bar.frame.minY : 0
  }

  override func apply(_ args: Any?) {
    guard let map = args as? [String: Any] else { return }
    applyStyle(map)
    applyAppearance(map)
    bar.tintColor = barColor(map, "accent")
    let items = (map["items"] as? [Any] ?? []).enumerated().map { index, raw in
      let entry = raw as? [String: Any] ?? [:]
      let item = UITabBarItem(
        title: entry["label"] as? String, image: barGlyph(entry["icon"]), tag: index)
      item.badgeValue = entry["badge"] as? String
      return item
    }
    bar.items = items
    let selected = map["selected"] as? Int ?? 0
    bar.selectedItem = items.indices.contains(selected) ? items[selected] : nil
  }

  /// Apple's default bar with Onest at `.tab-box`'s 500 12 and the web
  /// `.tab-badge` chip (500 10, its fill and label). Title fonts only, so
  /// Apple keeps its adaptive item colours. The labels keep their size under
  /// every text size, as Apple's own tab bar keeps its labels (measured on
  /// iOS 27: 10pt at the large and the accessibility extra-extra-large
  /// settings); UIKit shows the Large Content Viewer on a long press instead.
  private func applyAppearance(_ map: [String: Any]) {
    let appearance = UITabBarAppearance()
    appearance.configureWithDefaultBackground()
    let title: [NSAttributedString.Key: Any] = [.font: BarFonts.onest(12, weight: 500)]
    let badge: [NSAttributedString.Key: Any] = [
      .font: BarFonts.onest(10, weight: 500),
      .foregroundColor: barColor(map, "chipText") ?? UIColor.label,
    ]
    for layout in [
      appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
      appearance.compactInlineLayoutAppearance,
    ] {
      layout.normal.titleTextAttributes = title
      layout.selected.titleTextAttributes = title
      // UIKit reads the badge per item state; an unset one is Apple's red.
      for state in [layout.normal, layout.selected, layout.disabled, layout.focused] {
        state.badgeBackgroundColor = barColor(map, "chip")
        state.badgeTextAttributes = badge
      }
    }
    bar.standardAppearance = appearance
    bar.scrollEdgeAppearance = appearance
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    channel.invokeMethod("selected", arguments: ["index": item.tag])
  }
}
