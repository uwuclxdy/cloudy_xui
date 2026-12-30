// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The CloudySelect trigger's keys, semantics and touch ring.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Finder _box() => find.byKey(const ValueKey('cloudySelectTriggerBox'));

final Finder _select = find.byType(CloudySelect<String>);

const _panel = ValueKey<String>('cloudySelectMenu');

const List<CloudySelectOption<String>> _options = [
  CloudySelectOption(value: 'Production', label: 'Production'),
  CloudySelectOption(value: 'Staging', label: 'Staging'),
  CloudySelectOption(value: 'A', label: 'A'),
];

void _noPick(String value) {}

/// A select over [_options] picking [value].
CloudySelect<String> _sel({
  String value = 'Production',
  ValueChanged<String>? onChanged = _noPick,
  bool invalid = false,
  FocusNode? focusNode,
  bool autofocus = false,
  String? semanticLabel = 'Environment',
}) => CloudySelect<String>(
  value: value,
  options: _options,
  onChanged: onChanged,
  error: invalid ? 'Pick another.' : null,
  focusNode: focusNode,
  autofocus: autofocus,
  semanticLabel: semanticLabel,
);

/// Opens the select with a tap and settles the fold.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(_box());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the trigger carries button and expanded semantics, squash off', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sel()));
    await _open(tester);
    final press = tester.widget<CloudyPress>(find.byType(CloudyPress).first);
    expect(press.squash, isFalse);
    expect(press.button, isTrue);
    expect(press.expanded, isTrue);
    expect(press.semanticLabel, 'Environment');
  });

  testWidgets('Enter and Space activate the trigger', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_sel(focusNode: node, autofocus: true)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
  });

  testWidgets('the ring takes a tap under the router: 48 on Android, 44 on '
      'iOS', (tester) async {
    await expectPhoneRings(
      tester,
      build: () => SizedBox(width: 240, child: _sel()),
      box: _select,
      width: 240,
      height: CloudyControls.button,
      // A tap that lands opens the panel.
      count: () => find.byKey(_panel).evaluate().length,
    );
  });
}
