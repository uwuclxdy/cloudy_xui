// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What moves in the permission card, against the rule for Allow: a thing on its
// way in has not been seen, whether it is drawn already or not.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/ask_motion.dart' show CloudyAskFold;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);

Future<void> _run(WidgetTester tester, int ms) async {
  for (var at = 0; at < ms; at += 16) {
    await tester.pump(_frame);
  }
}

Future<void> _pump(WidgetTester tester, Widget child) {
  tester.view
    ..physicalSize = const Size(393, 852)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Material(child: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('what only runs past on its way in has not been seen', (
    tester,
  ) async {
    var allowed = 0;
    // The end of it stands under the screen's edge, but comes by as it opens.
    Widget page({required bool open}) => CloudySeenScope(
      child: Column(
        children: [
          CloudySeenGate(
            onPressed: () => allowed++,
            builder: (context, _, press) => CloudyPressable(
              onPressed: press,
              semanticLabel: 'Allow',
              child: const SizedBox(width: 200, height: 52),
            ),
          ),
          CloudyAskFold(
            open: open,
            child: const CloudySeenTarget(
              child: SizedBox(width: 300, height: 900),
            ),
          ),
        ],
      ),
    );
    await _pump(tester, page(open: false));
    await _pump(tester, page(open: true));
    await _run(tester, 1600);
    await tester.tap(find.byType(CloudyPressable));
    expect(allowed, 0);
    // The press has brought the rest into sight.
    await _run(tester, 1600);
    await tester.drag(find.byType(CloudySeenTarget), const Offset(0, 600));
    await _run(tester, 1600);
    await tester.tap(find.byType(CloudyPressable));
    expect(allowed, 1);
  });

  testWidgets('a tap in the very frame in which the switch comes to cover more '
      'does not allow', (tester) async {
    final allowed = <bool>[];
    Widget card(String covers) => CloudyPermissionCard(
      id: 1,
      title: 'Run a command',
      body: const CloudyExactText('npm test'),
      always: covers,
      onAllow: ({required always}) => allowed.add(always),
      onDeny: () {},
    );
    await _pump(tester, card('npm test ...'));
    await _run(tester, 800);
    await _pump(tester, card('npm ...'));
    await tester.tapAt(tester.getCenter(find.text('Allow')));
    expect(allowed, isEmpty);
    await _run(tester, 1600);
    await tester.tapAt(tester.getCenter(find.text('Allow')));
    expect(allowed, [false]);
  });
}
