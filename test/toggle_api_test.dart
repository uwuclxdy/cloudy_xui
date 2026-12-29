// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToggle is the bare switch: no visible label of its own (a labelled
// switch is a CloudySettingRow), a required semanticLabel naming it. The
// source is read for the two facts only: a constructor that gains another
// parameter still passes.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The parameters of the `const CloudyToggle({...})` constructor in [source],
/// each as written (`required this.value`, `super.key`).
List<String> _params(String source) {
  final start = source.indexOf('const CloudyToggle({');
  if (start < 0) return const [];
  final open = source.indexOf('{', start);
  final close = source.indexOf('})', open);
  return source
      .substring(open + 1, close)
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
}

void main() {
  test('the reader sees a label parameter and a required semanticLabel', () {
    const labelled = '''
  const CloudyToggle({
    required this.value,
    required this.onChanged,
    super.key,
    this.label,
    this.semanticLabel,
  });''';
    expect(_params(labelled), contains('this.label'));
    expect(_params(labelled), isNot(contains('required this.semanticLabel')));
    const bare = '''
  const CloudyToggle({
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    super.key,
  });''';
    expect(_params(bare), contains('required this.semanticLabel'));
    expect(_params(bare), isNot(contains('this.label')));
  });

  test('CloudyToggle takes no label and requires its semanticLabel', () {
    final params = _params(File('lib/src/toggle.dart').readAsStringSync());
    expect(params, contains('required this.semanticLabel'));
    expect(params, isNot(contains('this.label')));
  });

  testWidgets('a toggle builds alone, named by its semanticLabel, and draws '
      'no text', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: CloudyToggle(
            value: false,
            onChanged: changes.add,
            semanticLabel: 'Wi-Fi',
          ),
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
    expect(find.bySemanticsLabel('Wi-Fi'), findsOneWidget);
    await tester.tap(find.byType(CloudyToggle));
    expect(changes, [true]);
    handle.dispose();
  });
}
