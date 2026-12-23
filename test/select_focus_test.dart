// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect: a pointer open or pick focuses the select as the web's click
// does; the panel keeps the side it opened on; the picked value reaches
// a screen reader beside the field label on both paths; Apple's button keeps
// its own width in a setting row; a pick racing a reorder of the options is
// dropped.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

enum _Env { production, staging, development, local }

const List<CloudySelectOption<_Env>> _options = [
  CloudySelectOption(value: _Env.production, label: 'Production'),
  CloudySelectOption(value: _Env.staging, label: 'Staging'),
  CloudySelectOption(
    value: _Env.development,
    label: 'Development',
    enabled: false,
  ),
  CloudySelectOption(value: _Env.local, label: 'Local'),
];

const List<CloudySelectOption<String>> _long = [
  CloudySelectOption(value: 'a', label: 'Asia Pacific (Mumbai) ap-south-1'),
  CloudySelectOption(value: 'b', label: 'B'),
];

const _panel = ValueKey<String>('cloudySelectMenu');
const _box = ValueKey<String>('cloudySelectTriggerBox');
const _control = 'cloudy_xui/control';
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({TargetPlatform.macOS});

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: child),
);

Finder _row(String label) =>
    find.descendant(of: find.byKey(_panel), matching: find.text(label));

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// A wheel scroll: no pointer down, so no outside tap closes the panel.
Future<void> _wheel(WidgetTester tester, Offset at, double dy) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.scroll(Offset(0, dy)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a pointer open leaves the keys working', (tester) async {
    final heard = <_Env>[];
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<_Env>(
            value: _Env.production,
            options: _options,
            onChanged: heard.add,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(heard, [_Env.staging]);
  }, variant: _drawn);

  testWidgets('a pointer pick leaves focus on the select', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<_Env>(
            value: _Env.production,
            options: _options,
            onChanged: (_) {},
            focusNode: node,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    await tester.tap(_row('Staging'));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
  }, variant: _drawn);

  testWidgets('a scroll while open keeps the side the panel opened on', (
    tester,
  ) async {
    final scroll = ScrollController(initialScrollOffset: 250);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 700),
            Align(
              alignment: Alignment.centerLeft,
              child: CloudySelect<_Env>(
                value: _Env.production,
                options: _options,
                onChanged: (_) {},
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(_panel)).bottom,
      tester.getRect(find.byKey(_box)).top,
      reason: 'opens up',
    );
    await _wheel(tester, const Offset(700, 300), 400);
    expect(find.byKey(_panel), findsOneWidget, reason: 'still open');
    expect(
      tester.getRect(find.byKey(_panel)).bottom,
      tester.getRect(find.byKey(_box)).top,
      reason: 'keeps its side',
    );
  }, variant: _drawn);

  testWidgets('the drawn trigger tells the picked value beside its label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<_Env>(
            value: _Env.staging,
            options: _options,
            onChanged: (_) {},
            semanticLabel: 'Environment',
          ),
        ),
      ),
    );
    final data = tester.getSemantics(find.byKey(_box)).getSemanticsData();
    expect(data.label, 'Environment');
    expect(data.value, 'Staging');
    semantics.dispose();
  }, variant: _drawn);

  testWidgets("with no semanticLabel the native select's node reads the "
      'title once, as its label', (tester) async {
    final semantics = tester.ensureSemantics();
    GlassNative(tester).install();
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<_Env>(
            value: _Env.staging,
            options: _options,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = find.semantics.byLabel('Staging').evaluate().single;
    expect(node.value, isEmpty);
    semantics.dispose();
  }, variant: _iOS);

  testWidgets("in a setting row Apple's button keeps its own width", (
    tester,
  ) async {
    GlassNative(tester).install();
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<String>(
            value: 'a',
            options: _long,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final alone = tester.getSize(find.byType(UiKitView)).width;
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 900,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Region',
                  control: CloudySelect<String>(
                    value: 'a',
                    options: _long,
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(alone, greaterThan(200));
    expect(tester.getSize(find.byType(UiKitView)).width, alone);
  }, variant: _iOS);

  for (final variant in [
    const TargetPlatformVariant({TargetPlatform.android}),
    _drawn,
  ]) {
    testWidgets('a tap elsewhere after a pointer pick drops the focus halo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CloudySelect<_Env>(
              value: _Env.production,
              options: _options,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(_box));
      await tester.pumpAndSettle();
      await tester.tap(_row('Staging'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(600, 500));
      await tester.pumpAndSettle();
      final box = tester.widget<Container>(find.byKey(_box));
      expect((box.decoration! as BoxDecoration).boxShadow, isNull);
    }, variant: variant);
  }

  testWidgets('a pick whose onChanged moves focus on leaves it there', (
    tester,
  ) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            CloudySelect<_Env>(
              value: _Env.production,
              options: _options,
              onChanged: (_) => next.requestFocus(),
            ),
            const SizedBox(height: 300),
            Focus(
              focusNode: next,
              child: const SizedBox(width: 10, height: 10),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    await tester.tap(_row('Staging'));
    await tester.pumpAndSettle();
    expect(next.hasPrimaryFocus, isTrue);
  }, variant: _drawn);

  testWidgets('an app node that refuses focus is not focused by a pointer '
      'open', (tester) async {
    final node = FocusNode(canRequestFocus: false);
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        Center(
          child: CloudySelect<_Env>(
            value: _Env.production,
            options: _options,
            onChanged: (_) {},
            focusNode: node,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
  }, variant: _drawn);

  testWidgets('an app node kept across a remount stays focusable after the '
      'select it served was disabled', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget screen(Key key, {required bool enabled}) => _app(
      Center(
        child: CloudySelect<_Env>(
          key: key,
          value: _Env.production,
          options: _options,
          focusNode: node,
          onChanged: enabled ? (_) {} : null,
        ),
      ),
    );
    await tester.pumpWidget(screen(const ValueKey(1), enabled: false));
    await tester.pumpWidget(screen(const ValueKey(2), enabled: true));
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    expect(node.hasFocus, isTrue);
  }, variant: _drawn);

  testWidgets('a touch scroll after a pick keeps the focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: CloudySelect<_Env>(
                value: _Env.production,
                options: _options,
                onChanged: (_) {},
                focusNode: node,
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    await tester.tap(_row('Staging'));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(600, 500), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  Future<FocusNode> pickByTouch(WidgetTester tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: CloudySelect<_Env>(
            value: _Env.production,
            options: _options,
            onChanged: (_) {},
            focusNode: node,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    await tester.tap(_row('Staging'));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    return node;
  }

  testWidgets('a long press elsewhere after a touch pick keeps the focus', (
    tester,
  ) async {
    final node = await pickByTouch(tester);
    await tester.longPressAt(const Offset(600, 500));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('a tap elsewhere blurs even while a second finger scrolls', (
    tester,
  ) async {
    final node = await pickByTouch(tester);
    final tap = await tester.startGesture(const Offset(500, 400));
    final scroll = await tester.startGesture(const Offset(600, 500));
    await scroll.moveBy(const Offset(0, -100));
    await scroll.up();
    await tap.up();
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('a tap on a second select moves focus and the panel to it', (
    tester,
  ) async {
    final a = FocusNode();
    final b = FocusNode();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    Widget select(String key, FocusNode node) => CloudySelect<_Env>(
      key: ValueKey(key),
      value: _Env.production,
      options: _options,
      onChanged: (_) {},
      focusNode: node,
    );
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            select('a', a),
            const SizedBox(height: 300),
            select('b', b),
          ],
        ),
      ),
    );
    Finder box(String key) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byKey(_box),
    );
    await tester.tap(box('a'));
    await tester.pumpAndSettle();
    await tester.tap(box('b'));
    await tester.pumpAndSettle();
    expect(b.hasPrimaryFocus, isTrue);
    expect(a.hasFocus, isFalse);
    expect(find.byKey(_panel), findsOneWidget);
  }, variant: _drawn);

  testWidgets('an app turning its node away from focus after mount is '
      'honoured', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget screen(_Env value) => _app(
      Center(
        child: CloudySelect<_Env>(
          value: value,
          options: _options,
          onChanged: (_) {},
          focusNode: node,
        ),
      ),
    );
    await tester.pumpWidget(screen(_Env.production));
    node.canRequestFocus = false;
    await tester.pumpWidget(screen(_Env.staging));
    await tester.tap(find.byKey(_box));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
  }, variant: _drawn);

  testWidgets('a pick racing a reorder of the options is dropped', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final heard = <_Env>[];
    Widget screen(List<CloudySelectOption<_Env>> options) => _app(
      Center(
        child: CloudySelect<_Env>(
          value: _Env.production,
          options: options,
          onChanged: heard.add,
        ),
      ),
    );
    await tester.pumpWidget(screen(_options));
    await tester.pumpAndSettle();
    final gate = native.updateGate = Completer<void>();
    await tester.pumpWidget(screen(_options.reversed.toList()));
    // Native picked row 0 of the list it still showed: Production.
    await native.barEvent(_control, 'changed', {'value': 0});
    gate.complete();
    native.updateGate = null;
    await tester.pumpAndSettle();
    expect(heard, isEmpty);
  }, variant: _iOS);
}
