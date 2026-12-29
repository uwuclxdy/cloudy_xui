// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyChoices: which value it hands the app, that it shows only what the app
// holds, and what a screen reader hears of it.
import 'dart:ui' show CheckedState, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('it hands over the tapped value and nothing for one that is off, '
      'and stays on what the app holds', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: CloudyChoices<String>(
            value: 'ask',
            onChanged: picked.add,
            semanticLabel: 'Mode',
            options: const [
              CloudySelectOption(
                value: 'ask',
                label: 'Ask first',
                note: 'You approve every edit',
              ),
              CloudySelectOption(value: 'all', label: 'Allow all'),
              CloudySelectOption(value: 'plan', label: 'Plan', enabled: false),
            ],
          ),
        ),
      ),
    );
    for (final label in ['Allow all', 'Plan', 'Ask first']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(picked, ['all', 'ask']);

    SemanticsData heard(String label) =>
        tester.getSemantics(find.text(label)).getSemanticsData();
    final ask = heard('Ask first');
    expect(ask.label, 'Ask first, You approve every edit');
    expect(ask.flagsCollection.isChecked, CheckedState.isTrue);
    expect(ask.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(heard('Allow all').flagsCollection.isChecked, CheckedState.isFalse);
    expect(heard('Plan').flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });
}
