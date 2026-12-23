// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A gallery page under test: the app-level theme switch, the app theme, the
// toast stack, a fixed view and, where a check needs one, a reading
// direction, with the page as home.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps [page] as home at [size]: [dark] or light, read in [direction].
Future<void> pumpGalleryPage(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(412, 915),
  bool dark = true,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GalleryTheme(
      dark: dark,
      onToggle: () {},
      child: CloudyThemeBuilder(
        brightness: dark ? Brightness.dark : Brightness.light,
        builder: (context, theme) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          builder: (context, child) => CloudyToastStack(
            child: Directionality(textDirection: direction, child: child!),
          ),
          home: page,
        ),
      ),
    ),
  );
  await settleGallery(tester);
}

/// Pumps a fixed window: a page holds a running spinner or a one-time tip
/// that never settles, so `pumpAndSettle` cannot.
Future<void> settleGallery(
  WidgetTester tester, [
  Duration window = const Duration(seconds: 1),
]) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < window; t += step) {
    await tester.pump(step);
  }
}
