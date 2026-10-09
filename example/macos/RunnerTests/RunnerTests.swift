import Cocoa
import FlutterMacOS
import XCTest

// If your plugin has been explicitly set to "type: .dynamic" in the Package.swift,
// you will need to add your plugin as a dependency of RunnerTests within Xcode.

@testable import cloudy_xui

// This demonstrates a simple unit test of the Swift portion of this plugin's implementation.
//
// See https://developer.apple.com/documentation/xctest for more information about using XCTest.

class RunnerTests: XCTestCase {

  func testGetPlatformVersion() {
    let plugin = CloudyXuiPlugin()

    let call = FlutterMethodCall(methodName: "getPlatformVersion", arguments: [])

    let resultExpectation = expectation(description: "result block must be called.")
    plugin.handle(call) { result in
      XCTAssertEqual(result as! String,
                     "macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
      resultExpectation.fulfill()
    }
    waitForExpectations(timeout: 1)
  }

  func testParsePanesRejectsNonFiniteGeometry() {
    let pane: [String: Any] = [
      "id": 0, "x": 16.0, "y": 8.0, "w": 44.0, "h": 44.0, "shape": "capsule", "radius": 22.0,
      "tint": NSNull(), "interactive": true,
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

}
