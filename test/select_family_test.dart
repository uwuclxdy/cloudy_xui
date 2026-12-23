// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect beyond select_test.dart's pins: on the drawn path one select
// open at a time, a press outside, Tab and a lost focus closing it, a pointer
// making a row the active one, the panel at the trigger's width with its rows'
// text under the value, `.select-up` with no room below and the reduced-motion
// fade; on the native path the keys asking Apple's button to open its menu, the
// box sized by the picked title in the launch metrics, the exact danger tint,
// the setting row's slot, the value domain covering the enabled flags and an
// equal rebuild sending nothing.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyMeasuredSelectMetrics;
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/pixel_grid.dart';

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

const _control = 'cloudy_xui/control';
const _panel = ValueKey<String>('cloudySelectMenu');
const _box = ValueKey<String>('cloudySelectTriggerBox');

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({TargetPlatform.macOS});

CloudySelect<_Env> _select({
  ValueChanged<_Env>? onChanged,
  _Env value = _Env.production,
  List<CloudySelectOption<_Env>> options = _options,
  bool invalid = false,
  FocusNode? focusNode,
  bool autofocus = false,
  Key? key,
}) => CloudySelect<_Env>(
  key: key,
  value: value,
  options: options,
  onChanged: onChanged ?? (_) {},
  invalid: invalid,
  focusNode: focusNode,
  autofocus: autofocus,
  semanticLabel: 'Environment',
);

Widget _app(
  Widget child, {
  bool reduce = false,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Scaffold(body: child),
    ),
  ),
);

Finder _row(String label) =>
    find.descendant(of: find.byKey(_panel), matching: find.text(label));

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

bool _expanded(WidgetTester tester, Key key) =>
    tester
        .widget<CloudyPress>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(CloudyPress),
          ),
        )
        .expanded ??
    false;

/// The id of the last `cloudy_xui/control` view created.
int _viewId(GlassNative native) =>
    (native.viewCalls
                .lastWhere(
                  (c) =>
                      c.method == 'create' &&
                      (c.arguments as Map<Object?, Object?>)['viewType'] ==
                          _control,
                )
                .arguments
            as Map<Object?, Object?>)['id']!
        as int;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('drawn', () {
    testWidgets('opening one select closes the other', (tester) async {
      const a = ValueKey('a');
      const b = ValueKey('b');
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _select(key: a),
              const SizedBox(height: 300),
              _select(key: b),
            ],
          ),
        ),
      );
      await tester.tap(
        find.descendant(of: find.byKey(a), matching: find.byKey(_box)),
      );
      await tester.pumpAndSettle();
      expect(_expanded(tester, a), isTrue);
      await tester.tap(
        find.descendant(of: find.byKey(b), matching: find.byKey(_box)),
      );
      await tester.pumpAndSettle();
      expect(_expanded(tester, a), isFalse);
      expect(_expanded(tester, b), isTrue);
      expect(find.byKey(_panel), findsOneWidget);
    }, variant: _drawn);

    testWidgets('a tap on a disabled select focuses nothing', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          Center(
            child: CloudySelect<_Env>(
              value: _Env.production,
              options: _options,
              onChanged: null,
              focusNode: node,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(_box), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(node.hasFocus, isFalse);
      expect(find.byKey(_panel), findsNothing);
    }, variant: _drawn);

    testWidgets(
      'reduced motion: a reopen mid-exit fades on from the opacity on screen',
      (tester) async {
        await tester.pumpWidget(_app(Center(child: _select()), reduce: true));
        await tester.tap(find.byKey(_box));
        await tester.pumpAndSettle();
        double opacity() => tester
            .widget<Opacity>(
              find.ancestor(
                of: find.byKey(_panel),
                matching: find.byType(Opacity),
              ),
            )
            .opacity;
        await tester.tap(find.byKey(_box));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 36));
        final shown = opacity();
        expect(shown, inExclusiveRange(0.05, 0.95));
        await tester.tap(find.byKey(_box));
        await tester.pump();
        expect(opacity(), closeTo(shown, 0.02));
        await tester.pumpAndSettle();
        expect(opacity(), 1);
      },
      variant: _drawn,
    );

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets(
        'after a pointer pick, a ${kind.name} tap on another control lets it '
        'take focus',
        (tester) async {
          final node = FocusNode();
          addTearDown(node.dispose);
          await tester.pumpWidget(
            _app(
              Column(
                children: [
                  _select(focusNode: node),
                  const SizedBox(height: 300),
                  const SizedBox(
                    width: 200,
                    child: CloudyInput(semanticLabel: 'Name'),
                  ),
                ],
              ),
            ),
          );
          await tester.tap(find.byKey(_box), kind: kind);
          await tester.pumpAndSettle();
          await tester.tap(_row('Staging'), kind: kind);
          await tester.pumpAndSettle();
          expect(node.hasFocus, isTrue);
          await tester.tap(find.byType(EditableText), kind: kind);
          await tester.pumpAndSettle();
          expect(node.hasFocus, isFalse);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );
        },
        variant: _drawn,
      );
    }

    testWidgets('a mouse press elsewhere blurs at once, before its release', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: _select(focusNode: node, autofocus: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
      final mouse = await tester.startGesture(
        const Offset(600, 500),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(node.hasFocus, isFalse);
      await mouse.up();
      await tester.pumpAndSettle();
    }, variant: _drawn);

    testWidgets('a press outside closes it with no pick', (tester) async {
      final heard = <_Env>[];
      await tester.pumpWidget(
        _app(Center(child: _select(onChanged: heard.add))),
      );
      await tester.tap(find.byKey(_box));
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsNothing);
      expect(heard, isEmpty);
    }, variant: _drawn);

    testWidgets('Tab closes it and moves focus on; one Tab stop per select', (
      tester,
    ) async {
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _select(focusNode: first, autofocus: true),
              _select(focusNode: second),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.byKey(_panel), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(find.byKey(_panel), findsNothing);
      expect(second.hasPrimaryFocus, isTrue);
    }, variant: _drawn);

    testWidgets('losing focus closes it', (tester) async {
      final node = FocusNode();
      final other = FocusNode();
      addTearDown(node.dispose);
      addTearDown(other.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _select(focusNode: node, autofocus: true),
              Focus(focusNode: other, child: const SizedBox(height: 10)),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.space);
      expect(find.byKey(_panel), findsOneWidget);
      other.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsNothing);
    }, variant: _drawn);

    testWidgets(
      'a pointer over a row makes it the active one: Enter picks it',
      (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        final heard = <_Env>[];
        await tester.pumpWidget(
          _app(
            Center(
              child: _select(
                onChanged: heard.add,
                focusNode: node,
                autofocus: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.enter);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: tester.getCenter(_row('Local')));
        await mouse.moveTo(
          tester.getCenter(_row('Local')) + const Offset(1, 0),
        );
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.enter);
        expect(heard, [_Env.local]);
      },
      variant: _drawn,
    );

    testWidgets(
      'the panel hangs off the seam at the trigger width, its rows under the '
      'value',
      (tester) async {
        await tester.pumpWidget(_app(Center(child: _select())));
        await tester.tap(find.byKey(_box));
        await tester.pumpAndSettle();
        final trigger = tester.getRect(find.byKey(_box));
        final panel = tester.getRect(find.byKey(_panel));
        expect(panel.top, trigger.bottom);
        expect(panel.left, trigger.left);
        expect(panel.width, trigger.width);
        final value = tester.getTopLeft(
          find.descendant(
            of: find.byKey(_box),
            matching: find.text('Production'),
          ),
        );
        expect(tester.getTopLeft(_row('Staging')).dx, value.dx);
      },
      variant: _drawn,
    );

    testWidgets('with no room below it opens upward, fused to the top edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(Align(alignment: Alignment.bottomCenter, child: _select())),
      );
      await tester.tap(find.byKey(_box));
      await tester.pumpAndSettle();
      final trigger = tester.getRect(find.byKey(_box));
      final panel = tester.getRect(find.byKey(_panel));
      expect(panel.bottom, trigger.top);
      final radius =
          (tester.widget<Container>(find.byKey(_box)).decoration!
                      as BoxDecoration)
                  .borderRadius!
              as BorderRadius;
      expect(radius.topLeft.x, 0);
      expect(radius.bottomLeft.x, CloudyRadii.r1);
    }, variant: _drawn);

    testWidgets('reduced motion fades the panel in place', (tester) async {
      await tester.pumpWidget(_app(Center(child: _select()), reduce: true));
      await tester.tap(find.byKey(_box));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final trigger = tester.getRect(find.byKey(_box));
      expect(tester.getRect(find.byKey(_panel)).top, trigger.bottom);
      final fade = tester.widget<Opacity>(
        find.ancestor(of: find.byKey(_panel), matching: find.byType(Opacity)),
      );
      expect(fade.opacity, greaterThan(0));
      expect(fade.opacity, lessThan(1));
      await tester.pumpAndSettle();
    }, variant: _drawn);
  });

  group('native', () {
    testWidgets(
      "Enter, Space and ArrowDown ask Apple's button to open its menu",
      (tester) async {
        final native = GlassNative(tester)..install();
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _app(Center(child: _select(focusNode: node, autofocus: true))),
        );
        await tester.pumpAndSettle();
        final asked = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel('$_control/${_viewId(native)}'),
          (call) async {
            asked.add(call.method);
            return null;
          },
        );
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.space,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.escape,
          LogicalKeyboardKey.arrowUp,
        ]) {
          await _key(tester, key);
        }
        expect(asked, ['primaryAction', 'primaryAction', 'primaryAction']);
        expect(node.hasPrimaryFocus, isTrue);
      },
      variant: _iOS,
    );

    testWidgets(
      'the native box is as wide as the picked title in the launch metrics, '
      'and follows a new pick',
      (tester) async {
        GlassNative(tester).install();
        final title =
            cloudyMeasuredSelectMetrics['title']! as Map<String, Object?>;
        final font = cloudyMeasuredSelectMetrics['font']! as double;
        Widget oracle(String label) => Text(
          label,
          key: ValueKey('oracle:$label'),
          textScaler: TextScaler.noScaling,
          style: CloudyType.base.copyWith(
            fontSize: font,
            fontWeight: CloudyType.w400,
            // UIKit draws the title with no tracking; the theme's own would
            // leak in through the default text style.
            letterSpacing: 0,
          ),
        );
        Widget screen(_Env value) => _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _select(value: value),
              oracle('Production'),
              oracle('Local'),
            ],
          ),
        );
        double width(String label) =>
            tester.getSize(find.byKey(ValueKey('oracle:$label'))).width;
        await tester.pumpWidget(screen(_Env.production));
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(UiKitView)),
          Size(
            onPixelGrid((title['width']! as double) + width('Production')),
            title['height']! as double,
          ),
        );
        await tester.pumpWidget(screen(_Env.local));
        await tester.pump();
        expect(
          tester.getSize(find.byType(UiKitView)).width,
          onPixelGrid((title['width']! as double) + width('Local')),
        );
      },
      variant: _iOS,
    );

    // Apple retitles its button as the user picks, so native reports the
    // pick and the size of the new title, in either order, before Dart's
    // next frame; that report is the last one, as the app taking the pick
    // sends no update (the title wrapped in a box 0.33pt short on the iOS
    // 27.0 simulator).
    for (final sizeFirst in [false, true]) {
      testWidgets(
        "a pick on Apple's menu keeps the size native reported for it "
        '(${sizeFirst ? 'size' : 'pick'} first)',
        (tester) async {
          final native = GlassNative(tester)..install();
          var value = _Env.production;
          await tester.pumpWidget(
            _app(
              Center(
                child: StatefulBuilder(
                  builder: (context, setState) => _select(
                    value: value,
                    onChanged: (picked) => setState(() => value = picked),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          const reported = {'width': 91.333, 'height': 32.0};
          if (sizeFirst) await native.barEvent(_control, 'size', reported);
          await native.barEvent(_control, 'changed', {'value': 1});
          if (!sizeFirst) await native.barEvent(_control, 'size', reported);
          await tester.pumpAndSettle();
          expect(value, _Env.staging);
          expect(native.barUpdates[_control], isNull);
          expect(
            tester.getSize(find.byType(UiKitView)),
            const Size(91.333, 32),
          );
        },
        variant: _iOS,
      );
    }

    // Apple's glass button draws its title in the label colour whatever its
    // tint, so only an invalid select colours it: native sets the danger it
    // gets as the title's foreground. Apple's capsule is a glass surface, so
    // the title takes the glass danger text (the web glass block's re-floor):
    // the plain danger text rendered 4.44:1 on the dark capsule over a
    // settings card (iOS 27.0 simulator).
    for (final (brightness, palette) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      testWidgets("invalid sends Apple's button the glass danger text, valid "
          'leaves its label colour (${brightness.name})', (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(
          _app(Center(child: _select()), brightness: brightness),
        );
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('invalid', false));
        await tester.pumpWidget(
          _app(Center(child: _select(invalid: true)), brightness: brightness),
        );
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('invalid', true));
        expect(
          native.bar(_control)['tint'],
          palette.glassDangerText.toARGB32(),
        );
      }, variant: _iOS);
    }

    testWidgets(
      "in a setting row Apple's button sits at the end of a slot of at least "
      '200px',
      (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(
          _app(
            Center(
              child: SizedBox(
                width: 600,
                child: CloudySettingsCard(
                  rows: [
                    CloudySettingRow(label: 'Environment', control: _select()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Production is narrower than 200 in the measured metrics.
        final slot = tester.getRect(find.byType(CloudySelect<_Env>));
        final view = tester.getRect(find.byType(UiKitView));
        expect(view.width, lessThan(200));
        expect(slot.width, 200);
        expect(view.right, slot.right);
      },
      variant: _iOS,
    );

    testWidgets(
      'a pick while a change of the enabled options is in flight is dropped, '
      'never heard',
      (tester) async {
        final native = GlassNative(tester)..install();
        final heard = <_Env>[];
        await tester.pumpWidget(
          _app(Center(child: _select(onChanged: heard.add))),
        );
        await tester.pumpAndSettle();
        final gate = Completer<void>();
        native.updateGate = gate;
        // The same titles, Staging now disabled: a new domain.
        await tester.pumpWidget(
          _app(
            Center(
              child: _select(
                onChanged: heard.add,
                options: [
                  for (final o in _options)
                    CloudySelectOption(
                      value: o.value,
                      label: o.label,
                      enabled: o.value != _Env.staging && o.enabled,
                    ),
                ],
              ),
            ),
          ),
        );
        await native.barEvent(_control, 'changed', {'value': 1});
        gate.complete();
        native.updateGate = null;
        await tester.pumpAndSettle();
        expect(heard, isEmpty);
      },
      variant: _iOS,
    );

    testWidgets(
      'a pick while a relabel keeping the enabled options is in flight is '
      'dropped, never heard',
      (tester) async {
        final native = GlassNative(tester)..install();
        final heard = <_Env>[];
        await tester.pumpWidget(
          _app(Center(child: _select(onChanged: heard.add))),
        );
        await tester.pumpAndSettle();
        final gate = Completer<void>();
        native.updateGate = gate;
        // Row 1 is enabled before and after, under a new title: the pick
        // named the title the user saw, which the app no longer shows there.
        await tester.pumpWidget(
          _app(
            Center(
              child: _select(
                onChanged: heard.add,
                options: [
                  for (final o in _options)
                    CloudySelectOption(
                      value: o.value,
                      label: o.value == _Env.staging ? 'Preview' : o.label,
                      enabled: o.enabled,
                    ),
                ],
              ),
            ),
          ),
        );
        await native.barEvent(_control, 'changed', {'value': 1});
        gate.complete();
        native.updateGate = null;
        await tester.pumpAndSettle();
        expect(heard, isEmpty);
      },
      variant: _iOS,
    );

    testWidgets('a key before the view exists is left unhandled', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..createGate = Completer<void>()
        ..install();
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(Center(child: _select(focusNode: node, autofocus: true))),
      );
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
      native.createGate!.complete();
      await tester.pumpAndSettle();
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
    }, variant: _iOS);

    testWidgets('an equal rebuild sends no update', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(Center(child: _select())));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(Center(child: _select())));
      await tester.pumpAndSettle();
      expect(native.barUpdates[_control], isNull);
    }, variant: _iOS);

    testWidgets('a malformed size report is reported and sends no update', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(Center(child: _select())));
      await tester.pumpAndSettle();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await native.barEvent(_control, 'size', {'width': -1.0, 'height': 32.0});
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(native.barUpdates[_control], isNull);
    }, variant: _iOS);

    testWidgets(
      'in a phone setting row the native select keeps its own width: beside '
      'the text at its end, bare or wrapped',
      (tester) async {
        GlassNative(tester).install();
        addTearDown(tester.view.reset);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(402, 874);
        await tester.pumpWidget(_app(Center(child: _select())));
        await tester.pumpAndSettle();
        final own = tester.getSize(find.byType(UiKitView)).width;
        Widget card(Widget control) => CloudySettingsCard(
          rows: [CloudySettingRow(label: 'Environment', control: control)],
        );
        await tester.pumpWidget(_app(card(_select())));
        await tester.pumpAndSettle();
        var view = tester.getRect(find.byType(UiKitView));
        final row = tester.getRect(
          find.byKey(const ValueKey('cloudySettingSurface')),
        );
        expect(view.width, own);
        expect(view.right, row.right - 20, reason: 'beside, at the end');
        expect(view.center.dy, closeTo(row.center.dy, 0.5));
        // A wrapped select pairs as the bare one does, as the web's `:has()`
        // rule reads through wrappers.
        await tester.pumpWidget(_app(card(KeyedSubtree(child: _select()))));
        await tester.pumpAndSettle();
        view = tester.getRect(find.byType(UiKitView));
        final wrapped = tester.getRect(
          find.byKey(const ValueKey('cloudySettingSurface')),
        );
        expect(view.width, own);
        expect(view.right, wrapped.right - 20, reason: 'wrapped, at the end');
        expect(wrapped.height, 56);
        expect(view.center.dy, closeTo(wrapped.center.dy, 0.5));
      },
      variant: _iOS,
    );
  });
}
