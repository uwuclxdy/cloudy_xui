// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import Flutter
import UIKit

// showCloudyAlert on iOS 26+: Apple's own UIAlertController, presented over the
// engine's view controller (the registrar's, as Apple's menu) or what it
// presents on top. Dart sends the alert as data (`presentAlert`: title,
// message, actions as {label, role}, the preferred action's index, the app's
// theme and its sapphire); the call's reply is the picked action's index,
// exactly once per present: nil when the alert goes with no pick, an error when
// it never shows.

/// One action as Dart sends it.
struct AlertActionSpec {
  let label: String
  let style: UIAlertAction.Style

  init?(_ raw: Any) {
    guard
      let map = raw as? [String: Any],
      let label = map["label"] as? String,
      let role = map["role"] as? String
    else { return nil }
    switch role {
    case "normal": style = .default
    case "cancel": style = .cancel
    case "destructive": style = .destructive
    default: return nil
    }
    self.label = label
  }
}

/// An alert as Dart sends it.
struct AlertSpec {
  let title: String
  let message: String?
  let actions: [AlertActionSpec]
  let preferred: Int?
  let dark: Bool
  let tint: UIColor
}

/// A parsed `presentAlert`, or the error naming what is bad.
enum AlertRequest {
  case alert(AlertSpec)
  case invalid(FlutterError)
}

/// Parses `presentAlert`. UIKit raises on a second cancel action, so one is
/// refused here.
func parseAlert(_ arguments: Any?) -> AlertRequest {
  let shape =
    "presentAlert wants {title: string, message: string?, actions: non-empty list of"
    + " {label: string, role: normal | cancel | destructive} with at most one cancel,"
    + " preferred: action index?, dark: bool, tint: ARGB int}"
  guard
    let map = arguments as? [String: Any],
    let title = map["title"] as? String,
    let rawActions = map["actions"] as? [Any], !rawActions.isEmpty,
    let dark = map["dark"] as? Bool,
    let tint = barColor(map, "tint")
  else {
    return .invalid(
      FlutterError(code: "bad-alert", message: shape, details: String(describing: arguments)))
  }
  let actions = rawActions.compactMap(AlertActionSpec.init)
  let message = map["message"].flatMap { $0 is NSNull ? nil : $0 }
  let preferred = map["preferred"].flatMap { $0 is NSNull ? nil : $0 }
  guard
    actions.count == rawActions.count,
    actions.filter({ $0.style == .cancel }).count <= 1,
    message == nil || message is String,
    preferred == nil || (preferred as? Int).map(actions.indices.contains) == true
  else {
    return .invalid(
      FlutterError(code: "bad-alert", message: shape, details: String(describing: arguments)))
  }
  return .alert(
    AlertSpec(
      title: title, message: message as? String, actions: actions, preferred: preferred as? Int,
      dark: dark, tint: tint))
}

/// Presents Apple's alert for `arguments` over `host` and replies through
/// `result` once.
@available(iOS 26.0, *)
func presentAlert(
  _ arguments: Any?, over host: UIViewController?, result: @escaping FlutterResult
) {
  let spec: AlertSpec
  switch parseAlert(arguments) {
  case .alert(let parsed): spec = parsed
  case .invalid(let error):
    result(error)
    return
  }
  guard let presenter = alertPresenter(over: host) else {
    result(
      FlutterError(
        code: "no-presenter", message: "no view controller to present Apple's alert from",
        details: nil))
    return
  }
  let reply = AlertReply(result)
  let alert = UIAlertController(title: spec.title, message: spec.message, preferredStyle: .alert)
  for (index, action) in spec.actions.enumerated() {
    alert.addAction(UIAlertAction(title: action.label, style: action.style) { _ in reply.send(index) })
  }
  if let preferred = spec.preferred { alert.preferredAction = alert.actions[preferred] }
  // The app's theme, as every native view takes it, and the tint Dart sends
  // (the light theme's deeper sapphire in both themes), which iOS 27 paints
  // only as the preferred action's fill under its white title (iOS 27.0
  // simulator, 2026-10-17).
  alert.overrideUserInterfaceStyle = spec.dark ? .dark : .light
  alert.view.tintColor = spec.tint
  presenter.present(alert, animated: true)
  // A present UIKit refuses (its presenter busy or leaving) never shows.
  if alert.presentingViewController == nil {
    reply.send(
      FlutterError(
        code: "present-refused",
        message: "UIKit did not present Apple's alert from \(type(of: presenter))", details: nil))
  }
}

/// The view controller on top of `host`, past every presentation not on its
/// way out.
func alertPresenter(over host: UIViewController?) -> UIViewController? {
  guard var top = host else { return nil }
  while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
  return top
}

/// One present's reply: the first value sent, else nil once the alert (which
/// holds this through its actions) is gone without a pick.
final class AlertReply {
  private var result: FlutterResult?

  init(_ result: @escaping FlutterResult) {
    self.result = result
  }

  func send(_ value: Any?) {
    guard let result else { return }
    self.result = nil
    result(value)
  }

  deinit {
    if let result { DispatchQueue.main.async { result(nil) } }
  }
}
