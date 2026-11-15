// CloudyScaffold pins: the body fills the screen behind the bars and reads
// their heights through MediaQuery.padding, the OS insets staying in
// viewPadding, and the scaffold never pads the body itself. Every expected
// number is the OS inset plus the web's bar height (`--topbar-h` 52 at 768px
// and under, `--navbar-h` 56 over it), worked by hand.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

final Finder _body = find.byKey(const ValueKey('probeBody'));

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('the system bars', () {
    // What the OS receives once a frame composites the page: the status and
    // navigation bar icons against the theme, the bars themselves clear, the
    // OS's own contrast scrims left to it.
    testWidgets('android: dark icons on a light page, light on a dark one', (
      tester,
    ) async {
      sizeWindow(tester);
      for (final (theme, icons) in [
        (Brightness.light, Brightness.dark),
        (Brightness.dark, Brightness.light),
      ]) {
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(body: probeBody(BodyProbe())),
            brightness: theme,
          ),
        );
        await tester.pumpAndSettle();
        final style = SystemChrome.latestStyle;
        final reason = '${theme.name} theme';
        expect(style, isNotNull, reason: reason);
        expect(style!.statusBarIconBrightness, icons, reason: reason);
        expect(style.systemNavigationBarIconBrightness, icons, reason: reason);
        expect(style.statusBarColor, const Color(0x00000000), reason: reason);
        expect(
          style.systemNavigationBarColor,
          const Color(0x00000000),
          reason: reason,
        );
        expect(style.systemNavigationBarContrastEnforced, isNull);
        expect(style.systemStatusBarContrastEnforced, isNull);
      }
    });

    testWidgets('iOS: the status bar reads the theme', (tester) async {
      sizeWindow(tester);
      // iOS names the bar's ground, not its glyphs: a light ground takes dark
      // text.
      for (final theme in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(body: probeBody(BodyProbe())),
            brightness: theme,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          SystemChrome.latestStyle?.statusBarBrightness,
          theme,
          reason: '${theme.name} theme',
        );
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  testWidgets('no bar: the body reads the OS insets unchanged', (tester) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(barApp(CloudyScaffold(body: probeBody(probe))));
    expect(probe.data!.padding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
  });

  testWidgets('a top bar at 768px: padding top 47 + 52, the body full screen', (
    tester,
  ) async {
    sizeWindow(tester, width: 768);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(CloudyScaffold(topBar: fullTopBar(), body: probeBody(probe))),
    );
    expect(probe.data!.padding, const EdgeInsets.only(top: 99, bottom: 34));
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 768, 844));
    expect(
      tester.getRect(find.byType(CloudyTopBar)),
      const Rect.fromLTWH(0, 0, 768, 99),
    );
  });

  testWidgets('a top bar at 769px: padding top 47 + 56', (tester) async {
    sizeWindow(tester, width: 769);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(CloudyScaffold(topBar: fullTopBar(), body: probeBody(probe))),
    );
    expect(probe.data!.padding, const EdgeInsets.only(top: 103, bottom: 34));
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 769, 844));
    expect(
      tester.getRect(find.byType(CloudyTopBar)),
      const Rect.fromLTWH(0, 0, 769, 103),
    );
  });

  testWidgets('no OS inset: the bar alone, 52 and 56', (tester) async {
    sizeWindow(tester, width: 768, top: 0, bottom: 0);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(CloudyScaffold(topBar: fullTopBar(), body: probeBody(probe))),
    );
    expect(probe.data!.padding, const EdgeInsets.only(top: 52));
    expect(tester.getSize(find.byType(CloudyTopBar)).height, 52);
    sizeWindow(tester, width: 769, top: 0, bottom: 0);
    await tester.pumpWidget(
      barApp(CloudyScaffold(topBar: fullTopBar(), body: probeBody(probe))),
    );
    expect(probe.data!.padding, const EdgeInsets.only(top: 56));
    expect(tester.getSize(find.byType(CloudyTopBar)).height, 56);
  });

  testWidgets('the floating action button rides 16px above the tab bar', (
    tester,
  ) async {
    sizeWindow(tester);
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          floatingActionButton: const SizedBox.square(
            key: ValueKey('fab'),
            dimension: 56,
          ),
          body: probeBody(BodyProbe()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fab = tester.getRect(find.byKey(const ValueKey('fab')));
    // The capsule's top: 844 - 34 inset - 8 gap - 56.4 capsule = 745.6; the
    // FAB keeps Material's 16px margin above it, 16px in from the edge.
    expect(fab.bottom, closeTo(745.6 - 16, 1e-9));
    expect(fab.right, 390 - 16);
  });

  testWidgets("iOS 26+: both paddings and the FAB's lift are the native "
      "bars' reported extents", (tester) async {
    sizeWindow(tester);
    final native = GlassNative(tester)..install();
    final probe = BodyProbe();
    await tester.runAsync(
      () => cloudyBarGlyphs([
        CloudyIcons.search,
        CloudyIcons.bell,
        ...tabItems.map((item) => item.icon),
      ]),
    );
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          topBar: fullTopBar(),
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          floatingActionButton: const SizedBox.square(
            key: ValueKey('fab'),
            dimension: 56,
          ),
          body: probeBody(probe),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await native.barEvent('cloudy_xui/navbar', 'extent', {'extent': 116.0});
    await native.barEvent('cloudy_xui/tabbar', 'extent', {'extent': 83.0});
    await tester.pumpAndSettle();
    expect(probe.data!.padding, const EdgeInsets.only(top: 116, bottom: 83));
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
    // Material's 16px margin above the native bar's top edge, 844 - 83.
    final fab = tester.getRect(find.byKey(const ValueKey('fab')));
    expect(fab.bottom, 844 - 83 - 16);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the bar paints over the body, the passthroughs reach Scaffold', (
    tester,
  ) async {
    sizeWindow(tester);
    final scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          key: scaffoldKey,
          topBar: fullTopBar(),
          body: probeBody(BodyProbe()),
          backgroundColor: const Color(0xFF123456),
          floatingActionButton: const SizedBox(key: ValueKey('fab')),
          drawer: const SizedBox(key: ValueKey('drawer')),
          endDrawer: const SizedBox(key: ValueKey('endDrawer')),
          bottomSheet: const SizedBox(key: ValueKey('sheet')),
        ),
      ),
    );
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.appBar, isNull);
    expect(scaffold.bottomNavigationBar, isNull);
    expect(scaffold.backgroundColor, const Color(0xFF123456));
    expect(
      (scaffold.floatingActionButton! as SizedBox).key,
      const ValueKey('fab'),
    );
    expect((scaffold.endDrawer! as SizedBox).key, const ValueKey('endDrawer'));
    expect((scaffold.bottomSheet! as SizedBox).key, const ValueKey('sheet'));
    // The start drawer reaches Material inside the scaffold's own close
    // watch, which Material mounts with the app's drawer on each open.
    expect(scaffold.drawer, isNotNull);
    expect(find.byKey(const ValueKey('drawer')), findsNothing);
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('drawer')), findsOneWidget);
    tester.state<ScaffoldState>(find.byType(Scaffold)).closeDrawer();
    await tester.pumpAndSettle();
    // A tap on the bar lands on the bar, never on the body under it.
    final bar = tester.getRect(find.byType(CloudyTopBar));
    final hits = tester.hitTestOnBinding(bar.center).path.map((e) => e.target);
    expect(
      hits.whereType<RenderBox>().any(
        (box) => box == tester.renderObject(_body),
      ),
      isFalse,
    );
  });
}
