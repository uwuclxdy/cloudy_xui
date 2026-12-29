// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The disclosure's heading: it tells the app and the screen reader what it
// did, and focus never stays in what it folded away. How the room itself moves
// is fold_test.dart's.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the heading tells of every change, says what it counts and '
      'whether it is open, and takes the focus out of what it shuts', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = <bool>[];
    final heading = FocusNode();
    addTearDown(heading.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: CloudyDisclosure(
            title: 'Advanced',
            value: '4',
            initiallyOpen: false,
            onChanged: heard.add,
            focusNode: heading,
            child: const TextField(),
          ),
        ),
      ),
    );
    Matcher says({required bool open}) => isSemantics(
      label: 'Advanced, 4',
      isButton: true,
      isExpanded: open,
      hasTapAction: true,
    );
    final node = find.bySemanticsLabel('Advanced, 4');
    expect(tester.getSemantics(node), says(open: false));

    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(heard, [true]);
    expect(tester.getSemantics(node), says(open: true));

    await tester.enterText(find.byType(TextField), 'x');
    expect(heading.hasPrimaryFocus, isFalse);
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(heard, [true, false]);
    expect(tester.getSemantics(node), says(open: false));
    expect(heading.hasPrimaryFocus, isTrue);
    handle.dispose();
  });
}
