# cloudy_xui

A design language for Flutter, one identity on every platform: on iOS 26+ Apple's own controls and Liquid Glass chrome, an opaque tonal surface everywhere else.

- Only the chrome material, the native controls on iOS 26+, the motion curves and the haptics change per platform.
- An app learns whether glass is drawn from `CloudyGlassSupport.instance`, a `ValueListenable<bool>`: `value` is glass now, `available` whether the device can. Off iOS both always read false; on iOS both read false until the probe answers and `value` can settle a moment later, so listen rather than read once at launch.
- No license yet: all rights reserved.

## Quickstart

The package is not on pub.dev, so an app takes it as a git dependency pinned to a commit: `url` is the repo (its absolute path on disk while it has no remote), `ref` the sha, and `pubspec.lock` records the resolved sha. It needs Flutter 3.47 or newer (Dart 3.13).

Add to the app's `dependencies:`:

```yaml
  cloudy_xui:
    git:
      url: /absolute/path/to/cloudy_xui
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

- `CloudyHitAreaRouter` gives Android controls their 48dp target for every pointer but a mouse and a trackpad, which keep the control's own box, `CloudyPointerTrail` draws the comet and halo behind a mouse, and `CloudyToastStack` holds what `CloudyToast.show` adds.
- `CloudyThemeBuilder` builds one brightness (plus the opt-in Android wallpaper hue, `useDynamicColor`) and installs the router and the trail itself: an app that wraps its `MaterialApp` in it keeps only the `CloudyToastStack` line.
- The body fills the screen behind the bars, and the bars' heights reach `MediaQuery.paddingOf` only under the scaffold, so the scroll view reads it through a `Builder` and takes it as its padding.

Widget tests that run under an iOS platform answer the glass probe themselves, so no native probe is left waiting:

```dart
setUp(() => CloudyGlassSupport.debugOverride(available: false));
tearDown(CloudyGlassSupport.debugReset);
```

Under that override every control draws the package's own widget: `showCloudyAlert` opens the package's modal and `CloudySelect` its own trigger and panel, which a test drives like any widget. Under `debugOverride(available: true)` the alert is Apple's and gets no answer in an app's widget test: the call stays pending under pumps and reports a `MissingPluginException` inside `runAsync`, resolving null.

An integration test on an iOS device calls `CloudyGlassSupport.debugReset()` before the app's first pump, so the probe the app's first widget starts reaches the test's fake; the launch probe went out before `main`.
