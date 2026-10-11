// CloudyScaffold pins: the body fills the screen behind the bars and reads
// their heights through MediaQuery.padding, the OS insets staying in
// viewPadding, and the scaffold never pads the body itself. Every expected
// number is the OS inset plus the web's bar height (`--topbar-h` 52 at 768px
// and under, `--navbar-h` 56 over it), worked by hand.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';

final Finder _body = find.byKey(const ValueKey('probeBody'));

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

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
    expect((scaffold.drawer! as SizedBox).key, const ValueKey('drawer'));
    expect((scaffold.endDrawer! as SizedBox).key, const ValueKey('endDrawer'));
    expect((scaffold.bottomSheet! as SizedBox).key, const ValueKey('sheet'));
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
