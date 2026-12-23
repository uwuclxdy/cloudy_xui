// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField behaviour and colour pins: the label is sentence case 12px 500
// at 1.2 in text3, the hint 12px text4, the error 12px danger with a 14px
// danger glyph, and an error replaces the hint.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _control() => const SizedBox(width: 120, height: 36);

void main() {
  testWidgets('the label is sentence case 12px 500 at 1.2 in text3', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyField(label: 'Project name', child: SizedBox(width: 120)),
      ),
    );
    final text = tester.widget<Text>(find.text('Project name'));
    expect(text.style!.fontSize, 12);
    expect(text.style!.fontWeight, CloudyType.w500);
    expect(text.style!.height, 1.2);
    expect(text.style!.color, cloudyMocha.text3);
    expect(text.style!.fontFamily, CloudyType.sansFamily);
    expect(find.text('PROJECT NAME'), findsNothing);
  });

  testWidgets('the label drops when unset', (tester) async {
    await tester.pumpWidget(_app(CloudyField(child: _control())));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('the hint is 12px text4 at the web 1.55 line height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyField(hint: 'my-project', child: SizedBox(width: 120))),
    );
    final text = tester.widget<Text>(find.text('my-project'));
    expect(text.style!.fontSize, 12);
    expect(text.style!.fontWeight, CloudyType.w400);
    expect(text.style!.height, 1.55);
    expect(text.style!.color, cloudyMocha.text4);
  });

  testWidgets('the error is 12px danger and replaces the hint', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyField(
          hint: 'my-project',
          error: 'Enter a valid email',
          child: SizedBox(width: 120),
        ),
      ),
    );
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('my-project'), findsNothing);
    final text = tester.widget<Text>(find.text('Enter a valid email'));
    expect(text.style!.fontSize, 12);
    expect(text.style!.height, 1.55);
    expect(text.style!.color, cloudyMocha.danger);
  });

  testWidgets('the field stacks label, control and hint on the 8px gap', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'L',
          hint: 'H',
          child: SizedBox(key: ValueKey('control'), width: 120, height: 36),
        ),
      ),
    );
    final label = tester.getRect(find.text('L'));
    final control = tester.getRect(find.byKey(const ValueKey('control')));
    final hint = tester.getRect(find.text('H'));
    expect(control.top - label.bottom, CloudySpace.s2);
    expect(hint.top - control.bottom, CloudySpace.s2);
  });

  testWidgets('the label names the control and the error describes it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Project name',
          error: 'Too short',
          child: SizedBox(width: 120, height: 36),
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyField));
    expect(data.label, contains('Project name'));
    expect(data.label, contains('Too short'));
    handle.dispose();
  });

  testWidgets('the error glyph is 14px in danger', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyField(
          error: 'Too short',
          errorIcon: const Icon(Icons.error_outline),
          child: _control(),
        ),
      ),
    );
    final theme = tester.widget<IconTheme>(
      find.descendant(
        of: find.byType(CloudyField),
        matching: find.byType(IconTheme),
      ),
    );
    expect(theme.data.color, cloudyMocha.danger);
    expect(theme.data.size, 14);
  });

  testWidgets('the light theme paints the latte label colour', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(brightness: Brightness.light),
        home: const Center(
          child: CloudyField(
            label: 'Project name',
            child: SizedBox(width: 120),
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('Project name'));
    expect(text.style!.color, cloudyLatte.text3);
  });
}
