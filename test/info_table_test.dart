// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The facts of one thing: a value is whole wherever the table stands, a tap
// copies it and says how that went, and a screen reader hears a name with its
// value.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/text_lines.dart';

Widget _page(
  Widget child, {
  double width = 377,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: direction,
        child: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a value is whole at any width, text size and page style', (
    tester,
  ) async {
    const folder = '/srv/checkout/releases/2026-12-03/packages/api/src';
    const access = 'Reads every service and restarts the ones it owns';
    for (final layout in CloudyInfoLayout.values) {
      for (final (width, scale) in [(377.0, 1.0), (344.0, 1.3), (180.0, 2.0)]) {
        await tester.pumpWidget(
          _page(
            DefaultTextStyle(
              style: const TextStyle(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: CloudyInfoTable(
                layout: layout,
                rows: const [
                  CloudyInfoRow(key: 'Folder', value: folder),
                  CloudyInfoRow.text(key: 'Access', text: access),
                ],
              ),
            ),
            width: width,
            scale: scale,
          ),
        );
        String drawn(String text) =>
            drawnLines(tester, find.text(text)).join().replaceAll(' ', '');
        final where = '${layout.name} $width at $scale';
        expect(drawn(folder), folder, reason: where);
        expect(drawn(access), access.replaceAll(' ', ''), reason: where);
      }
    }
  });

  testWidgets('a machine value reads from left to right on a page that does '
      'not', (tester) async {
    const address = '[2001:db8::1]:8443';
    await tester.pumpWidget(
      _page(
        const CloudyInfoTable(
          rows: [CloudyInfoRow(key: 'Address', value: address)],
        ),
        direction: TextDirection.rtl,
      ),
    );
    expect(drawnLines(tester, find.text(address)), [address]);
  });

  testWidgets('a tap on the row copies once and says how it went', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var writes = 0;
    var fails = false;
    await tester.pumpWidget(
      _page(
        CloudyInfoTable(
          rows: [
            CloudyInfoRow(
              key: 'Commit',
              value: '3f8a2c1',
              onCopy: () async {
                writes++;
                if (fails) throw StateError('no clipboard');
              },
            ),
          ],
        ),
      ),
    );
    Future<void> copies(String said) async {
      await tester.tap(find.text('Commit'));
      await tester.pump();
      expect(
        tester.getSemantics(find.bySemanticsLabel(said)),
        isSemantics(label: said, value: '3f8a2c1', isButton: true),
      );
      await tester.pump(CloudyMotion.copied);
      expect(find.bySemanticsLabel('Copy Commit'), findsOneWidget);
    }

    await copies('Copied');
    expect(writes, 1);
    fails = true;
    await copies("Couldn't copy");
    expect(writes, 2);
    handle.dispose();
  });

  testWidgets('a screen reader hears each fact as one, its sign in the words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _page(
        CloudyInfoTable(
          rows: [
            const CloudyInfoRow.text(
              key: 'State',
              text: 'Not reached',
              mark: CloudyStateMark(CloudyMarkState.stopped),
            ),
            CloudyInfoRow.child(
              key: 'Owner',
              child: CloudyButton(label: 'Ask Mira', onPressed: () {}),
            ),
          ],
        ),
      ),
    );
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty) node.label,
      ],
      ['State, Not reached', 'Owner', 'Ask Mira'],
    );
    handle.dispose();
  });
}
