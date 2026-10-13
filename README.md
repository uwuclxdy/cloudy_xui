# cloudy_xui

A design language for Flutter, one identity on every platform: on iOS 26+ Apple's own controls and Liquid Glass chrome, an opaque tonal surface everywhere else.

- Only the chrome material, the native controls on iOS 26+, the motion curves and the haptics change per platform.
- Widget tests that run under an iOS platform call `CloudyGlassSupport.debugOverride(available: false)` in `setUp` (and `CloudyGlassSupport.debugReset` in `tearDown`), so no native probe is left waiting.
- Consumed as a git dependency; not published to pub.dev.
- No license yet: all rights reserved.
