// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What moves in the permission card, against the rule for Allow: a thing on its
// way in has not been seen, whether it is drawn already or not.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/ask_motion.dart' show CloudyAskFold;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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

  testWidgets('the second half of a double tap answers nothing, whether the '
      'app refuses at once or asks the next thing', (tester) async {
    for (final (button, next) in [
      ('Allow', false),
      ('Deny', false),
      ('Deny', true),
    ]) {
      final heard = <(int, String)>[];
      var id = 1;
      var state = CloudyAskState.open;
      late StateSetter change;
      void hear(String answer) => change(() {
        heard.add((id, answer));
        next ? id++ : state = CloudyAskState.refused;
      });
      await _pump(
        tester,
        StatefulBuilder(
          key: UniqueKey(),
          builder: (context, setState) {
            change = setState;
            return CloudyPermissionCard(
              id: id,
              title: 'Run a command',
              body: const CloudyExactText('npm test'),
              state: state,
              onAllow: ({required always}) => hear('Allow'),
              onDeny: () => hear('Deny'),
            );
          },
        ),
      );
      await _run(tester, 800);
      await tester.tap(find.text(button));
      await _run(tester, 100);
      await tester.tap(find.text(button));
      expect(heard, [(1, button)], reason: 'the double tap, next: $next');
      await _run(tester, 800);
      await tester.tap(find.text(button));
      expect(heard, [(1, button), (next ? 2 : 1, button)]);
    }
  });
}
