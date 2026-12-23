// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack clears the page's tab bar: while a CloudyScaffold with a
// tab bar is the current route's page, toasts sit 24 above the bar's reach
// (the bottom padding the scaffold hands its body); with no tab bar, or with
// the bar's page covered by a route without one, the stack keeps its own
// offset from the OS inset.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';

/// `sizeWindow`'s default window height.
const double _height = 844;

Widget _app(Widget home) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: home,
);

/// A scaffold body that records the bottom reach the scaffold hands it and
/// the context to show a toast from.
class _Probe {
  double reach = -1;
  BuildContext? context;

  Widget body() => Builder(
    builder: (context) {
      reach = MediaQuery.paddingOf(context).bottom;
      this.context = context;
      return const SizedBox.expand();
    },
  );
}

Future<VoidCallback> _show(WidgetTester tester, BuildContext context) async {
  final dismiss = CloudyToast.show(
    context,
    title: 'Busy',
    message: 'Switching account.',
  );
  await tester.pumpAndSettle();
  return dismiss;
}

double _toastBottom(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyToast)).bottom;

void main() {
  testWidgets('a toast sits 24 above the tab bar', (tester) async {
    sizeWindow(tester);
    final probe = _Probe();
    await tester.pumpWidget(
      _app(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: probe.body(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(probe.reach, greaterThan(osBottom), reason: 'the bar has a reach');
    final dismiss = await _show(tester, probe.context!);
    expect(_toastBottom(tester), _height - probe.reach - CloudySpace.s6);
    dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets('with no tab bar the toast keeps its own offset', (tester) async {
    sizeWindow(tester);
    final probe = _Probe();
    await tester.pumpWidget(_app(CloudyScaffold(body: probe.body())));
    await tester.pumpAndSettle();
    final dismiss = await _show(tester, probe.context!);
    expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
    dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets(
    "a route covering the tab bar's page puts the toast back on its own "
    'offset, and popping it brings the bar offset back',
    (tester) async {
      sizeWindow(tester);
      final probe = _Probe();
      await tester.pumpWidget(
        _app(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: probe.body(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final barReach = probe.reach;
      BuildContext? covering;
      Navigator.of(probe.context!).push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => Builder(
            builder: (context) {
              covering = context;
              return const ColoredBox(color: Color(0xFF000000));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final dismiss = await _show(tester, covering!);
      expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
      Navigator.of(covering!).pop();
      await tester.pumpAndSettle();
      expect(_toastBottom(tester), _height - barReach - CloudySpace.s6);
      dismiss();
      await tester.pumpAndSettle();
    },
  );
}
