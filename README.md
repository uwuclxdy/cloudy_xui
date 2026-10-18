# cloudy_xui

A design language for Flutter, one identity on every platform: on iOS 26+ Apple's own controls and Liquid Glass chrome, an opaque tonal surface everywhere else.

- Only the chrome material, the native controls on iOS 26+, the motion curves and the haptics change per platform.
- An app learns whether glass is drawn from `CloudyGlassSupport.instance`, a `ValueListenable<bool>`: `value` is glass now, `available` whether the device can. Off iOS both always read false; on iOS both read false until the probe answers and `value` can settle a moment later, so listen rather than read once at launch.
- Widget tests that run under an iOS platform call `CloudyGlassSupport.debugOverride(available: false)` in `setUp` (and `CloudyGlassSupport.debugReset` in `tearDown`), so no native probe is left waiting and every family draws the package's own widgets: `showCloudyAlert` opens the package's modal and `CloudySelect` its own trigger and panel, which a test drives like any widget. Under `debugOverride(available: true)` the alert is Apple's and gets no answer in an app's widget test: the call stays pending under pumps and reports a `MissingPluginException` inside `runAsync`, resolving null.
- An integration test on an iOS device calls `CloudyGlassSupport.debugReset()` before the app's first pump, so the probe the app's first widget starts reaches the test's fake; the launch probe went out before `main`.
- Consumed as a git dependency; not published to pub.dev.
- No license yet: all rights reserved.
