// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The bar tests' shared frame: a phone-sized window with fixed OS insets, the
// cloudy theme, and a body that records the MediaQuery it was handed.
import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The OS insets every bar test pins: an iPhone's status bar and home
/// indicator.
const double osTop = 47;

/// The home indicator's inset.
const double osBottom = 34;

/// Sizes the test window to [width] x [height] logical pixels at ratio 1,
/// with [top] and [bottom] as both the padding and the view padding.
void sizeWindow(
  WidgetTester tester, {
  double width = 390,
  double height = 844,
  double top = osTop,
  double bottom = osBottom,
}) {
  tester.view
    ..physicalSize = Size(width, height)
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: top, bottom: bottom)
    ..viewPadding = FakeViewPadding(top: top, bottom: bottom);
  addTearDown(tester.view.reset);
}

/// What the body was handed.
class BodyProbe {
  /// The padding the page last gave its body.
  EdgeInsets? padding;
}

/// The body every bar test mounts: fills what it gets.
const Widget probeBody = SizedBox.expand(key: ValueKey('probeBody'));

/// A page of [topBar], [body] and [tabBar], beside a side menu of [menu] when
/// there is one. [probe] records the padding the body gets.
Widget barPage({
  CloudyTopBar? topBar,
  CloudyTabBar? tabBar,
  Widget body = probeBody,
  BodyProbe? probe,
  Widget? menu,
  CloudySideMenuController? controller,
  String label = 'Menu',
}) {
  final page = CloudyScreen(
    head: topBar,
    foot: tabBar,
    body: (context, padding) {
      probe?.padding = padding;
      return body;
    },
  );
  if (menu == null) return page;
  return CloudySideMenu(
    menu: menu,
    controller: controller,
    label: label,
    child: page,
  );
}

/// [home] in the cloudy theme for [brightness], on [platform]. A [scaler]
/// overrides the OS's text scale; null leaves the platform's own (the route
/// `SystemTextScaler` reads, as a real device's setting reaches it).
Widget barApp(
  Widget home, {
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
  TextScaler? scaler = TextScaler.noScaling,
}) {
  final theme = buildCloudyTheme(brightness: brightness);
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    builder: scaler == null
        ? null
        : (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: child!,
          ),
    home: home,
  );
}

/// What a top bar's controls were pressed, in order.
class BarTaps {
  /// The taps, by name.
  final taps = <String>[];
}

/// A top bar wearing every slot: an onBack (drawn as back on desktop
/// only), a title and subtitle, two icon actions (the second disabled when
/// [alertsEnabled] is false) and the CTA, each tap recorded in [taps].
CloudyTopBar fullTopBar({
  BarTaps? taps,
  bool alertsEnabled = true,
  bool back = true,
  String? subtitle = 'Synced',
  CloudyBarItem? cta,
}) => CloudyTopBar(
  title: 'Library',
  subtitle: subtitle,
  onBack: back ? () => taps?.taps.add('back') : null,
  actions: [
    CloudyBarItem(
      icon: CloudyIcons.search,
      label: 'Search',
      onPressed: () => taps?.taps.add('search'),
    ),
    CloudyBarItem(
      icon: CloudyIcons.bell,
      label: 'Alerts',
      onPressed: alertsEnabled ? () => taps?.taps.add('alerts') : null,
    ),
  ],
  cta:
      cta ??
      CloudyBarItem(label: 'Save', onPressed: () => taps?.taps.add('save')),
);

/// The buttons of a drawn top bar that show [icon].
Finder barIcon(CloudyIcons icon) => find.ancestor(
  of: find.byWidgetPredicate((w) => w is CloudyIcon && w.icon == icon),
  matching: find.byType(CloudyPressable),
);

/// The four items every tab bar test mounts, one with a count chip.
const List<CloudyTabBarItem> tabItems = [
  CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
  CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
  CloudyTabBarItem(icon: CloudyIcons.folder, label: 'Files'),
  CloudyTabBarItem(icon: CloudyIcons.user, label: 'You'),
];

/// A page whose tab bar keeps its own selection, the way an app wires it,
/// recording every index the bar reported.
Widget livePage({
  List<CloudyTabBarItem> items = tabItems,
  int initial = 0,
  List<int>? picked,
  BodyProbe? probe,
}) {
  var selected = initial;
  return StatefulBuilder(
    builder: (context, setState) => barPage(
      tabBar: CloudyTabBar(
        items: items,
        selectedIndex: selected,
        onSelected: (i) {
          picked?.add(i);
          setState(() => selected = i);
        },
      ),
      probe: probe,
    ),
  );
}
