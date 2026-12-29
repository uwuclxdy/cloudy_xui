// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProgress pins: what a screen reader hears.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the progress announces its label and value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyProgress(value: 0.64, semanticLabel: 'Uploading')),
    );
    final data = tester.getSemantics(find.byType(CloudyProgress));
    expect(data.label, 'Uploading');
    expect(data.value, '64%');
    await tester.pumpWidget(
      _app(const CloudyProgress.indeterminate(semanticLabel: 'Uploading')),
    );
    final unknown = tester.getSemantics(find.byType(CloudyProgress));
    expect(unknown.label, 'Uploading');
    expect(unknown.value, isEmpty);
    await tester.pumpWidget(
      _app(const CloudyProgress(value: 1, semanticLabel: 'Uploading')),
    );
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.byType(CloudyProgress)).value, '100%');
    handle.dispose();
  });
}
