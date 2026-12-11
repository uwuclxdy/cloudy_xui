# cloudy_xui

A design language for Flutter, one identity on every platform: on iOS 26+ Apple's own controls and Liquid Glass chrome, an opaque tonal surface everywhere else.

- Only the chrome material, the native controls on iOS 26+, the motion curves and the haptics change per platform.
- An app learns whether glass is drawn from `CloudyGlassSupport.instance`, a `ValueListenable<bool>`: `value` is glass now, `available` whether the device can. Off iOS both always read false; on iOS both read false until the probe answers and `value` can settle a moment later, so listen rather than read once at launch.
- Licensed under [Apache-2.0](LICENSE). The bundled fonts keep the SIL Open Font License, and two icons keep Lucide's ISC licence: see [third_party/NOTICES](third_party/NOTICES).

## Quickstart

The package is not on pub.dev, so an app takes it as a git dependency pinned to a commit: `ref` is the sha, and `pubspec.lock` records the resolved one. It needs Flutter 3.47 or newer (Dart 3.13).

Add to the app's `dependencies:`:

```yaml
  cloudy_xui:
    git:
      url: https://github.com/uwuclxdy/cloudy_xui
      ref: <sha>
  material_ui: ^1.5.0
```

The theme is `material_ui`'s `ThemeData`, so the app imports `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`:

```dart
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme(brightness: Brightness.light),
    darkTheme: buildCloudyTheme(),
    builder: (context, child) => CloudyHitAreaRouter(
      child: CloudyPointerTrail(child: CloudyToastStack(child: child!)),
    ),
    home: const HomeScreen(),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => CloudyScaffold(
    topBar: const CloudyTopBar(title: 'Library'),
    body: Builder(
      builder: (context) => ListView(
        padding: MediaQuery.paddingOf(context),
        children: const [Text('Hello')],
      ),
    ),
  );
}
```

- `CloudyHitAreaRouter` makes every control's touch ring real — 48dp on Android, and 44pt on iOS for the small controls (the filter chip, the drawn segmented control, the breadcrumb, the chart's legend toggle); every pointer but a mouse and a trackpad reaches a control through its ring, a mouse or a trackpad clicks it on its own box, and a ring tap yields to a neighbouring tappable's own pixels (another control's box, a platform view, a semantics tap, an inline link) while plain ground and a tappable around the control (a card, a list row) stay under the ring. Three surfaces sit outside that rule: a slider track that handles its own pointer (Material's `Slider`, `RangeSlider`, `CupertinoSlider`) still gives the ring's tap to the control whose ring holds it, a raw `Listener` surface that takes pointer-down (a reorderable item, a Material `Tooltip`'s label, a static Material `Chip`, a `SelectableText` or a `SelectionArea` beside the control) stops the ring so the tap reaches nothing, and a span whose recognizer takes no quick tap (a long-press or drag recognizer, or a disabled link) takes the ring's yield and fires nothing. `CloudyPointerTrail` draws the comet and halo behind a mouse, and `CloudyToastStack` holds what `CloudyToast.show` adds.
- `CloudyThemeBuilder` builds one brightness (plus the opt-in Android wallpaper hue, `useDynamicColor`) and installs the router and the trail itself: an app that wraps its `MaterialApp` in it keeps only the `CloudyToastStack` line.
- The body fills the screen behind the bars, and the bars' heights reach `MediaQuery.paddingOf` only under the scaffold, so the scroll view reads it through a `Builder` and takes it as its padding.
- With a `drawer`, the scaffold puts a menu button at the top bar's start (named by `drawerLabel`, default `Menu`) that opens it and takes focus back when it closes. `CloudyTopBar.onBack` draws `< Back` after it on macOS, Windows and Linux; Android and iOS draw no top-bar back and never call `onBack`: the system back and the iOS edge swipe pop the route, so work beyond the pop goes in a `PopScope`.

Widget tests that run under an iOS platform answer the glass probe themselves, so no native probe is left waiting:

```dart
setUp(() => CloudyGlassSupport.debugOverride(available: false));
tearDown(CloudyGlassSupport.debugReset);
```

Under that override every control draws the package's own widget: `showCloudyAlert` opens the package's modal and `CloudySelect` its own trigger and panel, which a test drives like any widget. Under `debugOverride(available: true)` the alert is Apple's and gets no answer in an app's widget test: the call stays pending under pumps and reports a `MissingPluginException` inside `runAsync`, resolving null.

An integration test on an iOS device calls `CloudyGlassSupport.debugReset()` before the app's first pump, so the probe the app's first widget starts reaches the test's fake; the launch probe went out before `main`.
