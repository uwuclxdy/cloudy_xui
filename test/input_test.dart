// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput behaviour pins: the text styles, the five states (rest, hover,
// focus, invalid, disabled), the leading icon, the height ladder and the
// semantics. The exact colours live in input_colors_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Scaffold(body: Center(child: child)),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Scaffold(body: Center(child: child)),
  );
}

Finder _box() => find.byKey(const ValueKey('cloudyInputBox'));

BoxDecoration _decoration(WidgetTester tester) {
  return tester.widget<AnimatedContainer>(_box()).decoration! as BoxDecoration;
}

Border _border(WidgetTester tester) {
  final inner = tester.widget<AnimatedContainer>(
    find.byKey(const ValueKey('cloudyInputBorder')),
  );
  return (inner.foregroundDecoration! as BoxDecoration).border! as Border;
}

void main() {
  testWidgets('the border follows the rounded corners of its box', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const SizedBox(width: 240, child: CloudyInput())),
    );
    final inner = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudyInputBorder')),
    );
    final border = inner.foregroundDecoration! as BoxDecoration;
    expect(border.borderRadius, CloudyRadii.all);
    expect(_decoration(tester).borderRadius, CloudyRadii.all);
  });

  testWidgets('text renders 14px 400 at 1.4 in the text colour', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'my-project');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(CloudyInput(controller: controller, onChanged: (_) {})),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style!.fontSize, 14);
    expect(field.style!.fontWeight, CloudyType.w400);
    expect(field.style!.height, 1.4);
    expect(field.style!.fontFamily, CloudyType.sansFamily);
    expect(field.style!.color, cloudyMocha.text);
  });

  testWidgets('number renders mono with tabular figures', (tester) async {
    await tester.pumpWidget(
      _app(CloudyInput(variant: CloudyInputVariant.number, onChanged: (_) {})),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style!.fontFamily, CloudyType.monoFamily);
    expect(field.style!.fontFeatures, CloudyType.tnum);
  });

  testWidgets('multiline renders 1.55 and an 80px minimum', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyInput(variant: CloudyInputVariant.multiline, onChanged: (_) {}),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style!.height, 1.55);
    expect(field.maxLines, isNull);
    expect(tester.getSize(_box()).height, greaterThanOrEqualTo(80));
  });

  testWidgets('the placeholder renders in textPlaceholder', (tester) async {
    await tester.pumpWidget(
      _app(CloudyInput(placeholder: 'my-project', onChanged: (_) {})),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, 'my-project');
    expect(field.decoration!.hintStyle!.color, cloudyMocha.textPlaceholder);
  });

  testWidgets('disabled dims the value and placeholder only', (tester) async {
    final controller = TextEditingController(text: 'my-project');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        CloudyInput(
          controller: controller,
          placeholder: 'hint',
          enabled: false,
          onChanged: (_) {},
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style!.color, cloudyMocha.textDisabled);
    expect(field.decoration!.hintStyle!.color, cloudyMocha.textDisabled);
    final decoration = _decoration(tester);
    expect(decoration.color, cloudyMocha.well);
    expect(_border(tester).top.color, cloudyMocha.line);
    expect(decoration.boxShadow, isNull);
  });

  testWidgets('focus paints a 1px accent border and a 3px accent-line halo', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(CloudyInput(focusNode: node, onChanged: (_) {})),
    );
    node.requestFocus();
    await tester.pump();
    final decoration = _decoration(tester);
    expect(_border(tester).top.width, 1);
    expect(_border(tester).top.color, cloudyMocha.accent);
    final shadow = decoration.boxShadow!.single;
    expect(shadow.color, cloudyMocha.accentLine);
    expect(shadow.spreadRadius, 3);
    expect(shadow.blurRadius, 0);
  });

  testWidgets('invalid keeps danger on focus with a danger halo', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(CloudyInput(focusNode: node, invalid: true, onChanged: (_) {})),
    );
    expect(_border(tester).top.color, cloudyMocha.danger);
    expect(_decoration(tester).boxShadow, isNull);
    node.requestFocus();
    await tester.pump();
    final decoration = _decoration(tester);
    expect(_border(tester).top.color, cloudyMocha.danger);
    expect(
      decoration.boxShadow!.single.color,
      cloudyMocha.danger.withValues(alpha: 0.30),
    );
  });

  testWidgets(
    'hover steps the border to surface3 when not focused or invalid',
    (tester) async {
      await tester.pumpWidget(_app(CloudyInput(onChanged: (_) {})));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      await gesture.moveTo(tester.getCenter(find.byType(CloudyInput)));
      await tester.pump();
      expect(_border(tester).top.color, cloudyMocha.surface3);
      await gesture.removePointer();
      await tester.pump();
    },
  );

  testWidgets('the leading icon is 14px text4 and shifts the text 32px', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(CloudyInput(leading: const Icon(Icons.search), onChanged: (_) {})),
    );
    // The icon theme nearest the glyph: the input's own opaque ground
    // re-provides the ambient one above it.
    final theme = tester.widget<IconTheme>(
      find
          .ancestor(
            of: find.byIcon(Icons.search),
            matching: find.byType(IconTheme),
          )
          .first,
    );
    expect(theme.data.color, cloudyMocha.text4);
    expect(theme.data.size, 14);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(
      field.decoration!.contentPadding!.resolve(TextDirection.ltr).left,
      CloudySpace.s8,
    );
  });

  testWidgets('the height ladder is 36 fine and 36 on iOS and Android, the '
      'ring the target', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _appPlatform(TargetPlatform.macOS, CloudyInput(onChanged: (_) {})),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_box()).height, 36.0);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      // Under the router an app holds, the 36 box's ring is its target; the
      // swap lands the router and the phone's ring on the node in one pump.
      await tester.pumpWidget(
        routedApp(
          platform,
          SizedBox(width: 240, child: CloudyInput(onChanged: (_) {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_box()).height, 36.0, reason: platform.name);
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    handle.dispose();
  });

  testWidgets('the inner field paints no border or fill of its own', (
    tester,
  ) async {
    await tester.pumpWidget(_app(CloudyInput(onChanged: (_) {})));
    final decorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    final d = decorator.decoration;
    expect(d.filled, isFalse);
    expect(d.border, InputBorder.none);
    expect(d.enabledBorder, InputBorder.none);
    expect(d.focusedBorder, InputBorder.none);
    expect(d.disabledBorder, InputBorder.none);
    expect(d.errorBorder, InputBorder.none);
    expect(d.focusedErrorBorder, InputBorder.none);
  });

  testWidgets('the single-line value centres in the box at 1.0x and 1.3x', (
    tester,
  ) async {
    for (final scaler in [TextScaler.noScaling, const TextScaler.linear(1.3)]) {
      final controller = TextEditingController(text: 'my-project');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaler),
              child: CloudyInput(controller: controller, onChanged: (_) {}),
            ),
          ),
        ),
      );
      final box = tester.getCenter(_box());
      final text = tester.getCenter(find.text('my-project'));
      expect(
        (text.dy - box.dy).abs(),
        lessThanOrEqualTo(0.5),
        reason: '$scaler',
      );
    }
  });

  testWidgets('number uses the numeric keyboard and a mono placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyInput(
          variant: CloudyInputVariant.number,
          placeholder: '0',
          onChanged: (_) {},
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.number);
    expect(field.decoration!.hintStyle!.fontFamily, CloudyType.monoFamily);
  });

  testWidgets('swapping to an external focus node adopts it', (tester) async {
    final external = FocusNode();
    addTearDown(external.dispose);
    await tester.pumpWidget(_app(CloudyInput(onChanged: (_) {})));
    final internal = tester
        .widget<TextField>(find.byType(TextField))
        .focusNode!;
    expect(internal, isNot(same(external)));
    await tester.pumpWidget(
      _app(CloudyInput(focusNode: external, onChanged: (_) {})),
    );
    final now = tester.widget<TextField>(find.byType(TextField)).focusNode!;
    expect(now, same(external));
  });

  testWidgets('semantics carries the label and the text field role', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyInput(semanticLabel: 'Project name', onChanged: (_) {})),
    );
    expect(find.bySemanticsLabel('Project name'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TextField)).flagsCollection.isTextField,
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('the ring focuses the field under the router: 48 on Android, 44 '
      'on iOS', (tester) async {
    var gains = 0;
    // A fresh node per field, so each landed tap is one focus gain.
    Widget field() {
      final node = FocusNode();
      addTearDown(node.dispose);
      node.addListener(() {
        if (node.hasFocus) gains++;
      });
      return SizedBox(
        width: 240,
        child: CloudyInput(focusNode: node, onChanged: (_) {}),
      );
    }

    await expectPhoneRings(
      tester,
      build: field,
      box: find.byType(CloudyInput),
      width: 240,
      count: () => gains,
    );
    expect(tester.getSize(_box()).height, 36);
  });
}
