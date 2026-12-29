// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import Flutter
import XCTest

// If your plugin has been explicitly set to "type: .dynamic" in the Package.swift,
// you will need to add your plugin as a dependency of RunnerTests within Xcode.

@testable import cloudy_xui

// This demonstrates a simple unit test of the Swift portion of this plugin's implementation.
//
// See https://developer.apple.com/documentation/xctest for more information about using XCTest.

class RunnerTests: XCTestCase {

  func testParsePanesRejectsNonFiniteGeometry() {
    let pane: [String: Any] = [
      "id": 0, "x": 16.0, "y": 8.0, "w": 44.0, "h": 44.0, "shape": "capsule", "radius": 22.0,
      "interactive": true,
    ]
    guard case .panes(let spacing, let panes) = parsePanes(["spacing": 0.0, "panes": [pane]]) else {
      return XCTFail("a well-formed pane list was refused")
    }
    XCTAssertEqual(spacing, 0)
    XCTAssertEqual(panes.map(\.radius), [22])
    var nanRadius = pane
    nanRadius["radius"] = Double.nan
    guard case .invalid(let paneError) = parsePanes(["spacing": 0.0, "panes": [nanRadius]]) else {
      return XCTFail("a NaN radius was accepted")
    }
    XCTAssertEqual(paneError.code, "bad-pane")
    var infiniteWidth = pane
    infiniteWidth["w"] = Double.infinity
    guard case .invalid(let widthError) = parsePanes(["spacing": 0.0, "panes": [infiniteWidth]]) else {
      return XCTFail("an infinite width was accepted")
    }
    XCTAssertEqual(widthError.code, "bad-pane")
    guard case .invalid(let spacingError) = parsePanes(["spacing": Double.infinity, "panes": [pane]])
    else {
      return XCTFail("an infinite spacing was accepted")
    }
    XCTAssertEqual(spacingError.code, "bad-panes")
  }

  func testLaunchCoverFadesViewsInWithTheLaunchScreenFade() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let screen = FakeScreen()
    let launch = UIView()
    window.addSubview(launch)
    screen.launch = launch
    let cover = makeCover(screen)
    let first = ReportingView()
    let second = ReportingView()
    let late = ReportingView()
    for view in [first, second, late] { cover.cover(view) }
    window.addSubview(first)
    window.addSubview(second)
    for view in [first, second, late] {
      XCTAssertEqual(view.alpha, 0, "a view created under the launch screen stays transparent")
    }
    UIView.animate(withDuration: 0.2) { launch.alpha = 0 }
    for view in [first, second] {
      XCTAssertEqual(view.alpha, 1, "the launch screen's fade fades every covered view in")
      XCTAssertEqual(
        view.layer.animation(forKey: "opacity")?.duration, 0.2,
        "the covered view fades in inside the launch screen's own fade")
    }
    XCTAssertEqual(late.alpha, 0, "a covered view outside the window waits for it")
    // The fade as committed: a start time of its own, and an additive form the
    // join must not inherit.
    let begin = launch.layer.convertTime(CACurrentMediaTime(), from: nil) - 0.05
    if let committed = launch.layer.animation(forKey: "opacity")?.copy() as? CABasicAnimation {
      committed.beginTime = begin
      committed.isAdditive = true
      launch.layer.add(committed, forKey: "opacity")
    }
    // A host on another clock, so the start time has to be converted.
    let host = UIView()
    host.layer.timeOffset = 5
    window.addSubview(host)
    host.addSubview(late)
    XCTAssertEqual(late.alpha, 1, "a covered view joining the window mid-fade fades in")
    let joinedFade = late.layer.animation(forKey: "opacity") as? CABasicAnimation
    XCTAssertEqual(
      joinedFade?.beginTime ?? -1, begin + 5, accuracy: 1e-6,
      "it starts when the launch screen's fade started, on its own clock")
    XCTAssertEqual(joinedFade?.isAdditive, false, "it fades in absolutely, never additively")
    XCTAssertEqual(joinedFade?.duration, 0.2, "it fades in on the launch screen's own clock")
    XCTAssertEqual(joinedFade?.fromValue as? Double, 0, "it fades in from transparent")
    XCTAssertEqual(joinedFade?.toValue as? Double, 1, "it fades in to whole")
    let during = ReportingView()
    cover.cover(during)
    XCTAssertEqual(during.alpha, 0, "a view created mid-fade outside the window waits")
    screen.showing = true
    XCTAssertEqual(during.alpha, 1, "Flutter's UI showing reveals every view still covered")
  }

  func testLaunchCoverHidesUntilFlutterShowsThenForGood() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let screen = FakeScreen()
    screen.launch = launchScreen(in: window)
    let cover = makeCover(screen)
    let first = ReportingView()
    let second = ReportingView()
    cover.cover(first)
    cover.cover(second)
    XCTAssertEqual(first.alpha, 0, "a view created before Flutter's UI shows stays transparent")
    XCTAssertEqual(second.alpha, 0, "every view created before Flutter's UI shows stays transparent")
    screen.showing = true
    XCTAssertEqual(first.alpha, 1, "Flutter's UI showing reveals the first view")
    XCTAssertEqual(second.alpha, 1, "Flutter's UI showing reveals every covered view")
    let later = ReportingView()
    cover.cover(later)
    XCTAssertEqual(later.alpha, 1, "a view created once Flutter's UI shows is never hidden")
    screen.showing = false
    let resumed = ReportingView()
    cover.cover(resumed)
    XCTAssertEqual(resumed.alpha, 1, "Flutter's UI leaving again hides nothing")
    XCTAssertEqual(first.alpha, 1, "Flutter's UI leaving again rehides nothing")
  }

  func testLaunchCoverHidesNothingOnceShownOrWithoutAScreen() {
    let shown = FakeScreen()
    shown.showing = true
    let view = ReportingView()
    makeCover(shown).cover(view)
    XCTAssertEqual(view.alpha, 1, "a view created while Flutter's UI shows is never hidden")
    let orphan = ReportingView()
    LaunchCover<FakeScreen>(screen: { nil }, shows: \.showing, launchScreen: { $0.launch })
      .cover(orphan)
    XCTAssertEqual(orphan.alpha, 1, "with no screen to watch, nothing is hidden")
  }

  func testLaunchCoverFollowsTheScreenItWatches() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let first = FakeScreen()
    first.launch = launchScreen(in: window)
    let second = FakeScreen()
    second.launch = launchScreen(in: window)
    var current = first
    let cover = LaunchCover(screen: { current }, shows: \.showing, launchScreen: { $0.launch })
    let early = ReportingView()
    cover.cover(early)
    XCTAssertEqual(early.alpha, 0, "a view created under the first screen's launch screen waits")
    current = second
    let view = ReportingView()
    cover.cover(view)
    XCTAssertEqual(view.alpha, 0, "a view created under the second screen's launch screen waits")
    XCTAssertEqual(early.alpha, 1, "leaving a screen reveals what waited on it")
    second.showing = true
    XCTAssertEqual(view.alpha, 1, "the second screen showing Flutter's UI reveals its views")
  }

  func testLaunchCoverHidesNothingWithNoLaunchScreenUp() {
    let screen = FakeScreen()
    let view = ReportingView()
    makeCover(screen).cover(view)
    XCTAssertEqual(view.alpha, 1, "with no launch screen, a view shows at once")
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let gone = FakeScreen()
    gone.launch = launchScreen(in: window)
    gone.launch?.removeFromSuperview()
    let late = ReportingView()
    makeCover(gone).cover(late)
    XCTAssertEqual(late.alpha, 1, "with the launch screen out of the window, a view shows at once")
  }

  func testLaunchCoverShowsTheFirstControlBuiltAfterABackgroundReturn() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let screen = FakeScreen()
    let launch = launchScreen(in: window)
    screen.launch = launch
    let cover = makeCover(screen)
    screen.showing = true
    launch.removeFromSuperview()
    screen.showing = false
    let view = ReportingView()
    cover.cover(view)
    XCTAssertEqual(view.alpha, 1, "a first control built after a background return shows at once")
  }

  func testLaunchCoverWatchesTheHostsFlutterViewController() throws {
    let root = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.windows.first?.rootViewController }
      .compactMap { $0 as? FlutterViewController }.first
    let controller = try XCTUnwrap(root, "the test host runs a FlutterViewController")
    let registrar = controller.registrar(forPlugin: "LaunchCoverProbe-\(UUID().uuidString)")
    let cover = LaunchCover<FlutterViewController>.controlCover(
      for: try XCTUnwrap(registrar, "the host's engine hands out a registrar"))
    cover.cover(ReportingView())
    XCTAssertTrue(cover.watched === controller, "the plugin's cover watches the engine's screen")
    XCTAssertEqual(
      NSExpression(forKeyPath: LaunchCover<FlutterViewController>.displaying).keyPath,
      "displayingFlutterUI", "the cover observes the key the engine posts")
    let original = controller.splashScreenView
    let probe = UIView()
    controller.splashScreenView = probe
    XCTAssertTrue(
      LaunchCover<FlutterViewController>.launchScreen(of: controller) === probe,
      "the cover's launch screen is the splash")
    controller.splashScreenView = original
    XCTAssertIdentical(
      controller.splashScreenView, original,
      "the host keeps its own launch screen, for its first frame to remove")
  }

  private func launchScreen(in window: UIWindow) -> UIView {
    let launch = UIView()
    window.addSubview(launch)
    return launch
  }

  private func makeCover(_ screen: FakeScreen) -> LaunchCover<FakeScreen> {
    LaunchCover(screen: { screen }, shows: \.showing, launchScreen: { $0.launch })
  }

  @MainActor
  func testMenuSourceRepliesAsItsCloseStarts() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("Apple's menu is ours on iOS 26+ only") }
    var replies: [Any?] = []
    let host = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let source = MenuSource(id: 7, frame: CGRect(x: 0, y: 0, width: 40, height: 20)) {
      replies.append($0)
    }
    source.menu = UIMenu(children: [UIAction(title: "Rename") { _ in }])
    source.showsMenuAsPrimaryAction = true
    host.addSubview(source)
    let interaction = try XCTUnwrap(source.contextMenuInteraction, "the button has its menu")
    // An animator that never completes: the close's reply must not wait on it.
    let animator = HeldAnimator()
    source.contextMenuInteraction(
      interaction, willEndFor: UIContextMenuConfiguration(), animator: animator)
    XCTAssertTrue(source.ended, "a closing source is gone to every later call")
    let turn = expectation(description: "one main-queue turn")
    DispatchQueue.main.async { turn.fulfill() }
    wait(for: [turn], timeout: 1)
    XCTAssertEqual(replies.count, 1, "the close replies within a turn, not at the animation's end")
    XCTAssertNil(replies.first ?? 0, "a close with no pick replies nil")
    XCTAssertNotNil(source.superview, "the button stays until the close animation has run")
    animator.completions.forEach { $0() }
    XCTAssertNil(source.superview, "the button leaves once the close animation has run")
    source.finish(["index": 0, "version": 0])
    XCTAssertEqual(replies.count, 1, "a present replies once")
  }

  @MainActor
  func testADeclinedPresentRepliesDeclined() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("Apple's menu is ours on iOS 26+ only") }
    var replies: [Any?] = []
    let host = hiddenHost()
    let menus = CloudyXuiPlugin().menuPresenter { host }
    let shown = presentOffscreenOn(menus, host: host) { replies.append($0) }
    XCTAssertNotNil(shown, "the button waits over the anchor for UIKit's answer")
    let turn = expectation(description: "one main-queue turn")
    DispatchQueue.main.async { turn.fulfill() }
    wait(for: [turn], timeout: 1)
    XCTAssertEqual(replies.count, 1, "a present UIKit never displays replies at once")
    XCTAssertEqual(
      (replies.first as? FlutterError)?.code, "declined",
      "it replies declined, never the nil of a close")
    XCTAssertNil(shown?.superview, "and leaves the view")
  }

  @MainActor
  func testACheckboxToggleRedrawsAndReportsOnThePluginChannel() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("Apple's menu is ours on iOS 26+ only") }
    let messenger = RecordingMessenger()
    let plugin = CloudyXuiPlugin()
    plugin.channel = FlutterMethodChannel(name: "cloudy_xui", binaryMessenger: messenger)
    let host = hiddenHost()
    let menus = plugin.menuPresenter { host }
    let source = try XCTUnwrap(presentOffscreenOn(menus, host: host) { _ in })
    XCTAssertEqual(checkState(of: source), .off)
    menus.toggle(0, of: source)
    XCTAssertEqual(checkState(of: source), .on, "native redraws the flipped row itself")
    let calls = messenger.sent.filter { $0.channel == "cloudy_xui" }.compactMap {
      FlutterStandardMethodCodec.sharedInstance().decodeMethodCall($0.message)
    }
    XCTAssertEqual(calls.map(\.method), ["menuToggled"], "the toggle goes out on the plugin's channel")
    let arguments = try XCTUnwrap(calls.first?.arguments as? [String: Any])
    XCTAssertEqual(arguments["id"] as? Int, 7)
    XCTAssertEqual(arguments["index"] as? Int, 0)
    XCTAssertEqual(arguments["version"] as? Int, 0)
    XCTAssertEqual(arguments["checked"] as? Bool, true)
  }

  @MainActor
  func testAClosingSourceIsGoneToALaterDismiss() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("Apple's menu is ours on iOS 26+ only") }
    let host = hiddenHost()
    let menus = CloudyXuiPlugin().menuPresenter { host }
    let source = try XCTUnwrap(presentOffscreenOn(menus, host: host) { _ in })
    let interaction = try XCTUnwrap(source.contextMenuInteraction)
    let animator = HeldAnimator()
    source.contextMenuInteraction(
      interaction, willEndFor: UIContextMenuConfiguration(), animator: animator)
    menus.close(id: 7)
    XCTAssertNotNil(source.superview, "a dismiss never reaches a source that started to close")
  }

  @MainActor
  func testSegmentedRunsInTheDirectionDartSends() throws {
    let messenger = RecordingMessenger()
    func spec(rtl: Bool) -> [String: Any] {
      [
        "kind": "segmented", "segments": ["Day", "Week", "Month"], "value": 0, "enabled": true,
        "rtl": rtl, "tint": 0xFF7C_C5F0, "dark": true, "accessibilityHidden": true,
      ]
    }
    let host = try XCTUnwrap(
      ControlHost(
        viewId: 41, args: spec(rtl: true), messenger: messenger,
        cover: LaunchCover(
          screen: { nil }, shows: LaunchCover<FlutterViewController>.displaying,
          launchScreen: { _ in nil })),
      "a segmented spec carrying rtl builds a control")
    let segmented = try XCTUnwrap(host.view().subviews.first as? UISegmentedControl)
    XCTAssertEqual(segmented.semanticContentAttribute, .forceRightToLeft, "created right to left")

    let handler = try XCTUnwrap(messenger.handlers["cloudy_xui/control/41"])
    // Each update's reply: nil on success, else the error it carries.
    var errors: [FlutterError?] = []
    func update(_ arguments: [String: Any]) {
      let call = FlutterMethodCall(methodName: "update", arguments: arguments)
      handler(FlutterStandardMethodCodec.sharedInstance().encode(call)) { reply in
        errors.append(
          reply.flatMap { FlutterStandardMethodCodec.sharedInstance().decodeEnvelope($0) }
            as? FlutterError)
      }
    }
    update(spec(rtl: false))
    XCTAssertEqual(segmented.semanticContentAttribute, .forceLeftToRight, "an update flips it back")
    XCTAssertEqual(errors.count, 1)
    XCTAssertNil(errors.first ?? nil, "the update succeeds")
    update(spec(rtl: true))
    XCTAssertEqual(segmented.semanticContentAttribute, .forceRightToLeft, "and an update flips it")
    update(spec(rtl: false))

    var missing = spec(rtl: true)
    missing["rtl"] = nil
    update(missing)
    XCTAssertEqual(errors.count, 4)
    XCTAssertEqual(
      errors.last??.code, "bad-control", "a segmented update without rtl is refused")
    XCTAssertEqual(segmented.semanticContentAttribute, .forceLeftToRight, "and changes nothing")
  }

  @MainActor
  func testABusySwitchLooksEnabledAndRefusesAFlipItself() throws {
    let messenger = RecordingMessenger()
    func spec(busy: Bool) -> [String: Any] {
      [
        "kind": "switch", "value": true, "enabled": true, "busy": busy,
        "tint": 0xFF7C_C5F0, "dark": true, "accessibilityHidden": true,
      ]
    }
    let host = try XCTUnwrap(
      ControlHost(
        viewId: 43, args: spec(busy: true), messenger: messenger,
        cover: LaunchCover(
          screen: { nil }, shows: LaunchCover<FlutterViewController>.displaying,
          launchScreen: { _ in nil })),
      "a busy switch spec builds a control")
    let toggle = try XCTUnwrap(host.view().subviews.first as? UISwitch)
    XCTAssertTrue(toggle.isEnabled, "busy keeps the enabled look")
    XCTAssertFalse(toggle.isUserInteractionEnabled, "and takes no new touch")

    let codec = FlutterStandardMethodCodec.sharedInstance()
    func changes() -> [Any?] {
      messenger.sent
        .filter { $0.channel == "cloudy_xui/control/43" }
        .map { codec.decodeMethodCall($0.message) }
        .filter { $0.method == "changed" }
        .map(\.arguments)
    }
    // A flip that reached the switch anyway, as from a touch that began
    // before busy landed.
    toggle.isOn = false
    toggle.sendActions(for: .valueChanged)
    XCTAssertTrue(toggle.isOn, "the switch goes back")
    XCTAssertEqual(changes().count, 0, "and Dart hears nothing")

    let handler = try XCTUnwrap(messenger.handlers["cloudy_xui/control/43"])
    var errors: [FlutterError?] = []
    func update(_ arguments: [String: Any]) {
      let call = FlutterMethodCall(methodName: "update", arguments: arguments)
      handler(codec.encode(call)) { reply in
        errors.append(reply.flatMap { codec.decodeEnvelope($0) } as? FlutterError)
      }
    }
    update(spec(busy: false))
    XCTAssertNil(errors.last ?? nil, "the update succeeds")
    XCTAssertTrue(toggle.isUserInteractionEnabled, "live again")
    toggle.isOn = false
    toggle.sendActions(for: .valueChanged)
    XCTAssertFalse(toggle.isOn, "a live flip stays")
    XCTAssertEqual(changes().count, 1, "and reaches Dart")
    XCTAssertEqual((changes().first ?? nil) as? [String: Bool], ["value": false])

    var missing = spec(busy: true)
    missing["busy"] = nil
    update(missing)
    XCTAssertEqual(errors.last??.code, "bad-control", "a switch update without busy is refused")
    XCTAssertTrue(toggle.isUserInteractionEnabled, "and changes nothing")
  }

  @MainActor
  func testAPlainButtonIsApplesPlainConfigurationInTheTint() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("glass buttons are iOS 26+") }
    let messenger = RecordingMessenger()
    let tint: UInt32 = 0xFF02_5478
    let spec: [String: Any] = [
      "kind": "button", "style": "plain", "size": "small", "title": "Retry",
      "icon": NSNull(), "enabled": true, "loading": false, "tint": Int(tint), "dark": false,
      "accessibilityHidden": true,
    ]
    let host = try XCTUnwrap(
      ControlHost(
        viewId: 42, args: spec, messenger: messenger,
        cover: LaunchCover(
          screen: { nil }, shows: LaunchCover<FlutterViewController>.displaying,
          launchScreen: { _ in nil })),
      "a plain button spec builds a control")
    let button = try XCTUnwrap(host.view().subviews.first as? UIButton)
    let config = try XCTUnwrap(button.configuration)
    XCTAssertEqual(config.title, "Retry")
    XCTAssertEqual(config.buttonSize, .small)
    XCTAssertEqual(
      config.background.backgroundColor?.cgColor.alpha ?? 0, 0, "no background")
    XCTAssertNil(config.background.customView, "no glass")
    XCTAssertNil(config.baseForegroundColor, "the title takes the tint")
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    XCTAssertTrue(button.tintColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
    XCTAssertEqual(Int((red * 255).rounded()), 0x02)
    XCTAssertEqual(Int((green * 255).rounded()), 0x54)
    XCTAssertEqual(Int((blue * 255).rounded()), 0x78)
    button.layoutIfNeeded()
    XCTAssertEqual(button.titleLabel?.font.pointSize, 12, "the small title size")

    let small = try XCTUnwrap(buttonMetrics()["small"] as? [String: Any])
    let plain = try XCTUnwrap(small["plain"] as? [String: Any], "the plain tier is measured")
    let plainGlyph = try XCTUnwrap(plain["glyph"] as? [String: Any])
    let glassGlyph = try XCTUnwrap(small["glyph"] as? [String: Any])
    let plainHeight = try XCTUnwrap(plainGlyph["height"] as? Double)
    let glassHeight = try XCTUnwrap(glassGlyph["height"] as? Double)
    XCTAssertLessThan(plainHeight, glassHeight, "plain draws a glyph in a shorter box than glass")
    NSLog("cloudy_xui plain metrics %@", String(describing: plain))
  }

  /// A button of [title] through the host's own spec path, as Dart sends it.
  @MainActor
  private func hostedButton(title: String, viewId: Int64) throws -> UIButton {
    let spec: [String: Any] = [
      "kind": "button", "style": "primary", "size": "medium", "title": title,
      "icon": NSNull(), "enabled": true, "loading": false,
      "tint": Int(0xFF02_5478), "dark": false, "accessibilityHidden": true,
    ]
    let host = try XCTUnwrap(
      ControlHost(
        viewId: viewId, args: spec, messenger: RecordingMessenger(),
        cover: LaunchCover(
          screen: { nil }, shows: LaunchCover<FlutterViewController>.displaying,
          launchScreen: { _ in nil })),
      "a button spec builds a control")
    return try XCTUnwrap(host.view().subviews.first as? UIButton)
  }

  @MainActor
  func testAButtonTitleTruncatesOnItsOneLine() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("glass buttons are iOS 26+") }
    let button = try hostedButton(title: "Save every change", viewId: 51)
    let config = try XCTUnwrap(button.configuration)
    XCTAssertEqual(
      config.titleLineBreakMode, .byTruncatingTail,
      "a title wider than its slot ends in … on one line, never wrapped")
  }

  @MainActor
  func testALongButtonTitleDrawsOneLine() throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("glass buttons are iOS 26+") }
    let button = try hostedButton(
      title: "Switch to production-eu-west-1", viewId: 52)
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 120))
    button.traitOverrides.preferredContentSizeCategory =
      .accessibilityExtraExtraExtraLarge
    window.addSubview(button)
    button.frame = CGRect(x: 16, y: 16, width: 132, height: 44)
    window.makeKeyAndVisible()
    button.setNeedsUpdateConfiguration()
    button.updateConfiguration()
    button.layoutIfNeeded()
    let renderer = UIGraphicsImageRenderer(bounds: button.bounds)
    let image = renderer.image { _ in
      button.drawHierarchy(in: button.bounds, afterScreenUpdates: true)
    }
    let url = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent("button-title-one-line.png")
    try XCTUnwrap(image.pngData()).write(to: url)
    NSLog("cloudy_xui capture %@", url.path)
    XCTAssertEqual(button.titleLabel?.numberOfLines, 1)
  }

  @MainActor
  func testTheTopBarLeadsWithTheMenuAndShowsNoBack() throws {
    let messenger = RecordingMessenger()
    let channel = "cloudy_xui/navbar/9"
    // A `back` from an older Dart side changes nothing: iOS shows no back.
    func spec(menu: Bool) -> [String: Any] {
      [
        "title": "Library", "subtitle": NSNull(), "back": true,
        "menu": menu ? ["label": "Menu", "enabled": true, "icon": NSNull()] : NSNull(),
        "actions": [Any](), "cta": NSNull(), "accent": 0xFF68_BBEF, "onAccent": 0xFF19_1A24,
        "textDisabled": 0xFF85_889C, "dark": true,
      ]
    }
    let host = NavBarHost(viewId: 9, args: spec(menu: true), messenger: messenger)
    let bar = try XCTUnwrap(host.view().subviews.first as? UINavigationBar)
    let page = try XCTUnwrap(bar.topItem)
    func expectNoBack(_ when: String) {
      XCTAssertEqual(bar.items?.count, 1, "one item, so no back item \(when)")
      XCTAssertNil(bar.backItem, when)
      if #available(iOS 16.0, *) { XCTAssertNil(page.backAction, "no back chevron \(when)") }
    }
    expectNoBack("with a menu")
    XCTAssertEqual(page.leftBarButtonItems?.count, 1, "the menu leads the bar")
    let menu = try XCTUnwrap(page.leftBarButtonItems?.first)
    XCTAssertEqual(menu.accessibilityLabel, "Menu")
    XCTAssertTrue(menu.isEnabled)
    let action = try XCTUnwrap(menu.action)
    UIApplication.shared.sendAction(action, to: menu.target, from: menu, for: nil)
    let calls = messenger.sent.filter { $0.channel == channel }.compactMap {
      FlutterStandardMethodCodec.sharedInstance().decodeMethodCall($0.message)
    }
    XCTAssertEqual(calls.map(\.method), ["menu"], "the press goes to Dart, which opens the drawer")

    let handler = try XCTUnwrap(messenger.handlers[channel])
    func update(menu: Bool) {
      let call = FlutterMethodCall(methodName: "update", arguments: spec(menu: menu))
      handler(FlutterStandardMethodCodec.sharedInstance().encode(call)) { _ in }
    }
    update(menu: false)
    XCTAssertEqual(page.leftBarButtonItems ?? [], [], "no drawer, no menu")
    expectNoBack("without a menu")
    // A drawer added later reaches the same bar and item: no new view.
    update(menu: true)
    XCTAssertTrue(host.view().subviews.first === bar, "the same bar")
    XCTAssertTrue(bar.topItem === page, "the same item")
    XCTAssertEqual(page.leftBarButtonItems?.first?.accessibilityLabel, "Menu", "the menu leads again")
    expectNoBack("with a menu added")
  }

  /// A sheet pushes the page under it up, and the bar goes with the page.
  @MainActor
  func testTheTopBarKeepsItsPlaceInAPageThatIsMovedUp() throws {
    let window = UIWindow(frame: UIScreen.main.bounds)
    window.makeKeyAndVisible()
    let host = NavBarHost(
      viewId: 10, args: ["title": "Library", "inset": 62.0], messenger: RecordingMessenger())
    let container = host.view()
    let bar = try XCTUnwrap(container.subviews.first as? UINavigationBar)
    window.addSubview(container)
    for up in [0.0, 115.0] {
      container.frame = CGRect(x: 0, y: -up, width: window.bounds.width, height: 116)
      container.layoutIfNeeded()
      XCTAssertEqual(bar.frame.minY, 62, "in a page \(up) up")
    }
  }

  private var hosts: [UIWindow] = []

  /// A view in a window that is never shown, kept for the test's length.
  @MainActor
  private func hiddenHost() -> UIView {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let host = UIView(frame: window.bounds)
    window.addSubview(host)
    hosts.append(window)
    return host
  }

  /// Presents one checkbox row over `host`.
  @available(iOS 26.0, *)
  @MainActor
  private func presentOffscreenOn(
    _ menus: MenuPresenter, host: UIView, reply: @escaping FlutterResult
  ) -> MenuSource? {
    menus.present(
      [
        "id": 7,
        "anchor": ["x": 0.0, "y": 0.0, "width": 40.0, "height": 20.0],
        "items": [
          ["label": "live", "destructive": false, "enabled": true, "icon": NSNull(), "checked": false]
        ],
        "dark": true,
      ], result: reply)
    return host.subviews.first as? MenuSource
  }

  @available(iOS 26.0, *)
  @MainActor
  private func checkState(of source: MenuSource) -> UIMenuElement.State? {
    func first(_ element: UIMenuElement) -> UIAction? {
      if let action = element as? UIAction { return action }
      return (element as? UIMenu)?.children.lazy.compactMap(first).first
    }
    return source.menu.flatMap(first)?.state
  }

}

/// A binary messenger that records what is sent on it.
final class RecordingMessenger: NSObject, FlutterBinaryMessenger {
  private(set) var sent: [(channel: String, message: Data)] = []
  private(set) var handlers: [String: FlutterBinaryMessageHandler] = [:]

  func send(onChannel channel: String, message: Data?) {
    sent.append((channel, message ?? Data()))
  }

  func send(
    onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?
  ) {
    sent.append((channel, message ?? Data()))
  }

  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    handlers[channel] = handler
    return 0
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

/// A menu's close animator that completes only when the test runs its
/// completions.
@MainActor
final class HeldAnimator: NSObject, UIContextMenuInteractionAnimating {
  var previewViewController: UIViewController? { nil }
  private(set) var completions: [() -> Void] = []
  func addAnimations(_ animations: @escaping () -> Void) {}
  func addCompletion(_ completion: @escaping () -> Void) { completions.append(completion) }
}

/// Stands in for the FlutterViewController whose `displayingFlutterUI` and
/// launch screen the cover watches.
final class FakeScreen: NSObject {
  @objc dynamic var showing = false
  var launch: UIView?
}
