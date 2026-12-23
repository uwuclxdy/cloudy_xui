// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import Flutter
import UIKit

// CloudyMenu on iOS 26+: Apple's own UIMenu, presented from the anchor's rect
// over the Flutter view. Dart sends the rows as data under a present id
// (`presentMenu`); the call's reply is the pick as `{index, version}` (the
// row's index in the rows of the version the user saw: 0 at the present, Dart's
// number for each `updateMenu`), nil as the menu starts to close with no pick,
// or the error `declined` for a present UIKit never displayed, once per
// present. `updateMenu` swaps the rows of the menu that is up and `dismissMenu`
// closes it, each only for the present it names. A divider splits the rows into
// Apple's inline groups, so Apple draws the separator.
//
// A row carrying `checked` is a checkbox row: Apple draws its checkmark and
// its touch keeps the menu up. Native flips it in the rows it holds and
// redraws them inside the touch's own action, then calls `menuToggled {id,
// index, version, checked}` on the plugin's channel; the present's reply
// stays open. A redraw that waits on Dart's `updateMenu` blanks every row on
// each touch (measured 2026-11-07, iOS 27.0 sim, 11/11 touches).

/// One entry of a menu as Dart sends it: a row, or a divider.
enum MenuEntry {
  case row(label: String, destructive: Bool, enabled: Bool, icon: UIImage?, checked: Bool?)
  case divider

  init?(_ raw: Any) {
    guard let map = raw as? [String: Any] else { return nil }
    if map["divider"] as? Bool == true {
      self = .divider
      return
    }
    guard
      let label = map["label"] as? String,
      let destructive = map["destructive"] as? Bool,
      let enabled = map["enabled"] as? Bool
    else { return nil }
    let icon = map["icon"]
    if let icon, !(icon is NSNull), !(icon is FlutterStandardTypedData) { return nil }
    var checked: Bool?
    if let raw = map["checked"], !(raw is NSNull) {
      guard let value = raw as? Bool else { return nil }
      checked = value
    }
    self = .row(
      label: label, destructive: destructive, enabled: enabled, icon: barGlyph(icon),
      checked: checked)
  }
}

/// The anchor's rect in the Flutter view's points, as Dart sends it.
func menuAnchor(_ raw: Any?) -> CGRect? {
  guard
    let map = raw as? [String: Any],
    let x = map["x"] as? Double, let y = map["y"] as? Double,
    let width = map["width"] as? Double, let height = map["height"] as? Double,
    [x, y, width, height].allSatisfy(\.isFinite), width >= 0, height >= 0
  else { return nil }
  return CGRect(x: x, y: y, width: width, height: height)
}

/// A menu's rows as parsed, or the error naming the first bad one.
enum MenuRows {
  case rows([MenuEntry])
  case invalid(FlutterError)
}

/// Parses a menu's rows.
func menuEntries(_ raw: Any?) -> MenuRows {
  guard let raw = raw as? [Any] else {
    return .invalid(
      FlutterError(code: "bad-menu", message: "items must be a list", details: String(describing: raw)))
  }
  var entries: [MenuEntry] = []
  for (index, item) in raw.enumerated() {
    guard let entry = MenuEntry(item) else {
      return .invalid(
        FlutterError(
          code: "bad-menu-item",
          message:
            "item \(index) is not {label, destructive, enabled, icon: bytes or null,"
            + " checked: bool or absent} or {divider: true}",
          details: String(describing: item)))
    }
    entries.append(entry)
  }
  return .rows(entries)
}

/// One row of Apple's menu: Apple draws a destructive row red, a disabled
/// one grey with no action, and a checked one with its checkmark; a row that
/// `keepsPresented` leaves the menu up when touched. Both the menu and the
/// select build their rows here.
func menuRow(
  _ label: String, image: UIImage? = nil, destructive: Bool = false, enabled: Bool,
  checked: Bool = false, keepsPresented: Bool = false, pick: @escaping () -> Void
) -> UIAction {
  var attributes: UIMenuElement.Attributes = []
  if destructive { attributes.insert(.destructive) }
  if !enabled { attributes.insert(.disabled) }
  if keepsPresented, #available(iOS 16.0, *) { attributes.insert(.keepsMenuPresented) }
  return UIAction(title: label, image: image, attributes: attributes, state: checked ? .on : .off) {
    _ in pick()
  }
}

/// Presents Apple's menu for Dart, one at a time: a new present closes the
/// one still up with no pick. Each present carries Dart's id, so an update
/// or a dismiss naming another present, or one already closing, changes
/// nothing.
@available(iOS 26.0, *)
final class MenuPresenter {
  private let host: () -> UIView?
  private weak var source: MenuSource?
  /// Sends what native reports unasked (`menuToggled`) on the plugin's own
  /// channel.
  private let report: (_ method: String, _ arguments: [String: Any]) -> Void

  init(
    host: @escaping () -> UIView?,
    report: @escaping (_ method: String, _ arguments: [String: Any]) -> Void
  ) {
    self.host = host
    self.report = report
  }

  func present(_ arguments: Any?, result: @escaping FlutterResult) {
    guard
      let map = arguments as? [String: Any],
      let id = map["id"] as? Int,
      let anchor = menuAnchor(map["anchor"]),
      let dark = map["dark"] as? Bool
    else {
      result(
        FlutterError(
          code: "bad-menu",
          message:
            "presentMenu wants {id: int, anchor: {finite x, y, width >= 0, height >= 0},"
            + " items: list, dark: bool}",
          details: String(describing: arguments)))
      return
    }
    let entries: [MenuEntry]
    switch menuEntries(map["items"]) {
    case .rows(let parsed): entries = parsed
    case .invalid(let error):
      result(error)
      return
    }
    guard let view = host() else {
      result(FlutterError(code: "no-view", message: "no Flutter view to present over", details: nil))
      return
    }
    close(id: nil)
    let button = MenuSource(id: id, frame: anchor, reply: result)
    button.entries = entries
    button.menu = menu(entries, version: 0, for: button)
    button.showsMenuAsPrimaryAction = true
    // The app's theme, as every native view takes it.
    button.overrideUserInterfaceStyle = dark ? .dark : .light
    view.addSubview(button)
    source = button
    button.performPrimaryAction()
    // A present UIKit declines never displays: it replies `declined`, which
    // Dart reads apart from a close (no present again follows it), rather
    // than leave the button over the anchor.
    DispatchQueue.main.async { [weak button] in
      guard let button, !button.displayed else { return }
      button.abandon(
        FlutterError(code: "declined", message: "UIKit did not present the menu", details: nil))
    }
  }

  /// Shows the rows Dart sent for present `id` as `version`, if that
  /// present is the one up.
  func update(_ arguments: Any?, result: @escaping FlutterResult) {
    guard
      let map = arguments as? [String: Any],
      let id = map["id"] as? Int,
      let version = map["version"] as? Int
    else {
      result(
        FlutterError(
          code: "bad-menu", message: "updateMenu wants {id: int, version: int, items: list}",
          details: String(describing: arguments)))
      return
    }
    let entries: [MenuEntry]
    switch menuEntries(map["items"]) {
    case .rows(let parsed): entries = parsed
    case .invalid(let error):
      result(error)
      return
    }
    if let source = live(id) {
      source.entries = entries
      source.version = version
      redraw(source)
    }
    result(nil)
  }

  /// Swaps the open menu's rows for the ones `source` holds now.
  private func redraw(_ source: MenuSource) {
    let updated = menu(source.entries, version: source.version, for: source)
    source.menu = updated
    source.contextMenuInteraction?.updateVisibleMenu { _ in updated }
  }

  /// The source of present `id` (any, for nil) while its menu is up, or
  /// presenting; one that started to close is gone to every caller.
  private func live(_ id: Int?) -> MenuSource? {
    guard let source, !source.ended, id == nil || source.id == id else { return nil }
    return source
  }

  /// Closes the menu that is up, which replies nil; `id` nil closes any.
  func close(id: Int?) {
    guard let source = live(id) else { return }
    if source.displayed {
      source.contextMenuInteraction?.dismissMenu()
      source.finish(nil)
    } else {
      source.abandon(nil)
    }
  }

  /// The rows in groups split at each divider, each an inline menu, so
  /// Apple draws the separators; an empty group is dropped. A pick replies
  /// its row's index and the rows' `version` through `source`; a checkbox
  /// row's touch toggles it instead.
  private func menu(_ entries: [MenuEntry], version: Int, for source: MenuSource) -> UIMenu {
    var groups: [[UIMenuElement]] = [[]]
    for (index, entry) in entries.enumerated() {
      switch entry {
      case .divider:
        groups.append([])
      case .row(let label, let destructive, let enabled, let icon, let checked?):
        groups[groups.count - 1].append(
          menuRow(
            label, image: icon, destructive: destructive, enabled: enabled, checked: checked,
            keepsPresented: true
          ) { [weak self, weak source] in
            guard let self, let source else { return }
            self.toggle(index, of: source)
          })
      case .row(let label, let destructive, let enabled, let icon, nil):
        groups[groups.count - 1].append(
          menuRow(label, image: icon, destructive: destructive, enabled: enabled) {
            [weak source] in
            source?.finish(["index": index, "version": version])
          })
      }
    }
    return UIMenu(
      children: groups.filter { !$0.isEmpty }.map {
        UIMenu(options: .displayInline, children: $0)
      })
  }

  /// A checkbox row's touch: the row flips in the rows `source` holds and
  /// the menu redraws inside this action's own turn, before Dart hears, so
  /// the check never waits on it.
  func toggle(_ index: Int, of source: MenuSource) {
    guard let checked = source.flip(index) else { return }
    redraw(source)
    report(
      "menuToggled",
      ["id": source.id, "index": index, "version": source.version, "checked": checked])
  }
}

/// The empty button Apple's menu presents from, laid over the anchor, so the
/// menu grows out of the anchor's rect. It takes no touch and no
/// accessibility focus of its own. It replies once: the pick, else nil as
/// the menu starts to close, and leaves the view once its close animation
/// has run.
@available(iOS 26.0, *)
final class MenuSource: UIButton {
  let id: Int
  private(set) var displayed = false
  /// Set once the menu starts to close: the button only waits out the
  /// animation, and no update, dismiss or new present reaches it.
  private(set) var ended = false
  private var reply: FlutterResult?
  /// The rows the menu shows, under Dart's `version` of them, a checkbox
  /// row's touch flipped in place.
  var entries: [MenuEntry] = []
  var version = 0

  init(id: Int, frame: CGRect, reply: @escaping FlutterResult) {
    self.id = id
    self.reply = reply
    super.init(frame: frame)
    isAccessibilityElement = false
    accessibilityElementsHidden = true
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }

  func finish(_ value: Any?) {
    guard let reply else { return }
    self.reply = nil
    reply(value)
  }

  /// Flips checkbox row `index`, returning its new state; nil for any other
  /// entry.
  func flip(_ index: Int) -> Bool? {
    guard entries.indices.contains(index),
      case .row(let label, let destructive, let enabled, let icon, let checked?) = entries[index]
    else { return nil }
    entries[index] = .row(
      label: label, destructive: destructive, enabled: enabled, icon: icon, checked: !checked)
    return !checked
  }

  /// Replies `value` and leaves at once, for a menu that never displayed.
  func abandon(_ value: Any?) {
    finish(value)
    removeFromSuperview()
  }

  override func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willDisplayMenuFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?
  ) {
    super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
    displayed = true
  }

  override func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willEndFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?
  ) {
    super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
    // The close starts here, so nil goes one turn on. That relies on a
    // pick's action replying no later than this turn: it replied before
    // willEnd in 16 of 16 touch picks (measured 2026-11-07, iOS 27.0 sim,
    // debug build); a pick replying later would be lost behind the nil. The
    // animator completes about 1.6 s on (same runs), long after the menu has
    // gone, and only the button's leaving waits for it.
    ended = true
    DispatchQueue.main.async { [weak self] in self?.finish(nil) }
    let leave: () -> Void = { [weak self] in self?.removeFromSuperview() }
    if let animator { animator.addCompletion(leave) } else { leave() }
  }
}
