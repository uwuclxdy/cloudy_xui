// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native button's Flutter side: on iOS with Liquid Glass,
// CloudyButton is Apple's UIButton in a `cloudy_xui/control` platform view, fed
// as data, each tier a distinct glass style, at Apple's own size with no 44
// floor; everywhere else it stays the package's own.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Center(child: child),
  );
}

/// Every `cloudy_xui/control` view Dart asked the platform to create.
int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets("iOS with Liquid Glass: Apple's button, fed the button as data, "
      "the label on the view's own node", (tester) async {
    final semantics = tester.ensureSemantics();
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Save',
          variant: CloudyButtonVariant.fill,
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_created(native), 1);
    final params = native.bar(_control);
    expect(params, containsPair('kind', 'button'));
    expect(params, containsPair('style', 'fill'));
    expect(params, containsPair('size', 'medium'));
    expect(params, containsPair('title', 'Save'));
    expect(find.semantics.byLabel('Save'), findsOne);
    expect(params, containsPair('enabled', true));
    expect(params, containsPair('loading', false));
    expect(params, containsPair('tint', cloudyLatte.accentHover.toARGB32()));
    expect(params, containsPair('dark', true));
    semantics.dispose();
  }, variant: _iOS);

  testWidgets(
    "the fill takes the light theme's deeper sapphire in both themes, the "
    'other tiers their theme accent',
    (tester) async {
      final native = GlassNative(tester)..install();
      Widget buttons(Brightness brightness) => _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in CloudyButtonVariant.values)
              CloudyButton(
                label: variant.name,
                variant: variant,
                onPressed: () {},
              ),
          ],
        ),
        brightness: brightness,
      );
      // Each button's latest description: its creation params, then every
      // update it sent, newest last.
      Map<Object?, Object?> tints() => {
        for (final p in [
          ...native.barCreated[_control]!,
          ...?native.barUpdates[_control],
        ])
          p['title']: p['tint'],
      };
      await tester.pumpWidget(buttons(Brightness.dark));
      await tester.pumpAndSettle();
      expect(tints(), {
        'fill': cloudyLatte.accentHover.toARGB32(),
        'primary': cloudyMocha.accent.toARGB32(),
        'secondary': cloudyMocha.accent.toARGB32(),
        'danger': cloudyMocha.accent.toARGB32(),
      });
      await tester.pumpWidget(buttons(Brightness.light));
      await tester.pumpAndSettle();
      expect(tints(), {
        'fill': cloudyLatte.accentHover.toARGB32(),
        'primary': cloudyLatte.accent.toARGB32(),
        'secondary': cloudyLatte.accent.toARGB32(),
        'danger': cloudyLatte.accent.toARGB32(),
      });
    },
    variant: _iOS,
  );

  testWidgets('each tier reaches native as its own style', (tester) async {
    final native = GlassNative(tester)..install();
    const styles = {
      CloudyButtonVariant.fill: 'fill',
      CloudyButtonVariant.primary: 'primary',
      CloudyButtonVariant.secondary: 'secondary',
      CloudyButtonVariant.danger: 'danger',
    };
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in styles.keys)
              CloudyButton(
                label: variant.name,
                variant: variant,
                onPressed: () {},
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_created(native), 4);
    final created = native.barCreated[_control]!;
    expect(
      {for (final p in created) p['title']: p['style']},
      {for (final MapEntry(:key, :value) in styles.entries) key.name: value},
    );
  }, variant: _iOS);

  testWidgets("each size reaches native as Apple's size", (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final size in CloudyButtonSize.values)
              CloudyButton(label: size.name, size: size, onPressed: () {}),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final created = native.barCreated[_control]!;
    expect(
      {for (final p in created) p['title']: p['size']},
      {'sm': 'small', 'md': 'medium', 'lg': 'large'},
    );
  }, variant: _iOS);

  testWidgets(
    'the box is the size native reports, under the 44 floor included',
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          CloudyButton(
            label: 'Next',
            size: CloudyButtonSize.sm,
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 71.0, 'height': 28.0});
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(CloudyButton)), const Size(71, 28));
    },
    variant: _iOS,
  );

  testWidgets("a tap on Apple's button calls onPressed once", (tester) async {
    final native = GlassNative(tester)..install();
    var pressed = 0;
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () => pressed++)),
    );
    await tester.pumpAndSettle();
    await native.barEvent(_control, 'pressed');
    await tester.pump();
    expect(pressed, 1);
  }, variant: _iOS);

  testWidgets('onPressed null disables the native button', (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(_app(const CloudyButton(label: 'Save')));
    await tester.pumpAndSettle();
    expect(_created(native), 1);
    expect(native.bar(_control), containsPair('enabled', false));
  }, variant: _iOS);

  testWidgets('a loading button shows it and swallows a press', (tester) async {
    final native = GlassNative(tester)..install();
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        CloudyButton(label: 'Save', loading: true, onPressed: () => pressed++),
      ),
    );
    await tester.pumpAndSettle();
    expect(native.bar(_control), containsPair('loading', true));
    expect(native.bar(_control), containsPair('enabled', true));
    await native.barEvent(_control, 'pressed');
    await tester.pump();
    expect(pressed, 0);
  }, variant: _iOS);

  testWidgets('Enter on the focused native button calls onPressed once', (
    tester,
  ) async {
    GlassNative(tester).install();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Save',
          autofocus: true,
          onPressed: () => pressed++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(pressed, 1);
  }, variant: _iOS);

  testWidgets(
    'a new label and a theme switch reach the live view, never a new one',
    (tester) async {
      final native = GlassNative(tester)..install();
      Widget button(String label, Brightness brightness) => _app(
        CloudyButton(label: label, onPressed: () {}),
        brightness: brightness,
      );
      await tester.pumpWidget(button('Save', Brightness.dark));
      await tester.pumpAndSettle();
      await tester.pumpWidget(button('Saved', Brightness.dark));
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('title', 'Saved'));
      await tester.pumpWidget(button('Saved', Brightness.light));
      await tester.pumpAndSettle();
      expect(
        native.bar(_control),
        containsPair('tint', cloudyLatte.accent.toARGB32()),
      );
      expect(native.bar(_control), containsPair('dark', false));
      expect(_created(native), 1);
    },
    variant: _iOS,
  );

  testWidgets('a malformed press report is reported, never heard', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    var pressed = 0;
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () => pressed++)),
    );
    await tester.pumpAndSettle();
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    await native.barEvent(_control, 'changed', {'value': true});
    await tester.pump();
    FlutterError.onError = previous;
    expect(pressed, 0);
    expect(reported, hasLength(1));
    expect(reported.single.library, 'cloudy_xui');
  }, variant: _iOS);

  testWidgets('iOS without Liquid Glass keeps the drawn button', (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..support = {'available': false, 'reduceTransparency': false}
      ..install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    expect(_created(native), 0);
    expect(find.text('Save'), findsOneWidget);
  }, variant: _iOS);

  testWidgets('Reduce Transparency on keeps the native button', (tester) async {
    final native = GlassNative(tester)
      ..support = {'available': true, 'reduceTransparency': true}
      ..install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    expect(_created(native), 1);
  }, variant: _iOS);

  testWidgets('every other platform keeps the drawn button', (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    expect(_created(native), 0);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.text('Save'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
