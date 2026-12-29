// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A strip seated as a CloudyDataTable's failure: the table's alert speaks the
// strip's body, then its detail, as the strip itself reads them; a strip
// with a blank body and no failureLabel reports the strip's rule (a strip
// refuses a title, so the text it lacks is a body), never the plain
// callout's hint to give it a title.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Region'),
];

const _body = 'Could not load services';
const _detail = 'eu-west-1 did not answer in time. Try again.';

Widget _app(Widget failure) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 760,
      child: SingleChildScrollView(
        child: CloudyDataTable(
          columns: _columns,
          rows: const [
            CloudyTableRow(key: 'a', cells: [Text('alpha'), Text('us')]),
          ],
          failure: failure,
        ),
      ),
    ),
  ),
);

List<SemanticsNode> _alerts(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    if (n.role == SemanticsRole.alert) out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

void main() {
  testWidgets('#14 #23 the alert speaks the body, then the detail', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCallout(
          strip: true,
          variant: CloudyCalloutVariant.danger,
          body: _body,
          detail: _detail,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final alert = _alerts(tester).single;
    var live = alert;
    alert.visitChildren((c) {
      live = c;
      return false;
    });
    expect(live.flagsCollection.isLiveRegion, isTrue);
    expect(live.label, startsWith('$_body\n$_detail'));
    semantics.dispose();
  });

  testWidgets('#23 a blank-bodied strip reports the strip rule, never the '
      'title hint', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await tester.pumpWidget(
        _app(
          const CloudyCallout(
            strip: true,
            variant: CloudyCalloutVariant.danger,
            body: '  ',
            detail: _detail,
          ),
        ),
      );
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = previous;
    }
    expect(errors, hasLength(1));
    final message = errors.single.exception.toString();
    expect(message, contains('failureLabel'));
    expect(message, contains('strip'));
    expect(message, contains('body'));
    expect(message, isNot(contains('give the callout a title')));
  });
}
