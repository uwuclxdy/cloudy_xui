// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The glass plugin core over fake channels: the support probe and its Reduce
// Transparency stream, the pane list a host sends its platform view, the
// native-owned touch re-injected into Flutter's pointer pipeline, the
// re-floor a glass pane's subtree reads, and the tonal fallback with no
// platform view and no channel traffic.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/select.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

/// What one press under test saw.
class _Probe {
  int presses = 0;
  bool pressed = false;
  BuildContext? context;
  final events = <PointerEvent>[];
}

const _hostSize = Size(400, 60);
const _backRect = Rect.fromLTWH(16, 8, 44, 44);
const _actionRect = Rect.fromLTWH(296, 8, 88, 44);

Widget _app(
  _Probe probe, {
  Rect back = _backRect,
  FocusNode? focus,
  bool tonal = false,
  Key? hostKey,
  bool underHost = false,
}) {
  final node = focus ?? FocusNode();
  final surface = SizedBox.fromSize(
    size: _hostSize,
    child: CloudyGlassHost(
      key: hostKey,
      tonal: tonal,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: back,
            child: CloudyGlassPane(
              material: CloudyGlassMaterial.bar,
              shape: const CloudyGlassShape.capsule(),
              tonal: cloudyMocha.surface1,
              tonalRadius: CloudyRadii.pillAll,
              interactive: true,
              child: CloudyPress(
                onPressed: () => probe.presses++,
                focusNode: node,
                semanticLabel: 'Back',
                builder:
                    (
                      context, {
                      required hovered,
                      required pressed,
                      required focused,
                    }) {
                      probe
                        ..pressed = pressed
                        ..context = context;
                      return Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: probe.events.add,
                        onPointerMove: probe.events.add,
                        onPointerUp: probe.events.add,
                        onPointerCancel: probe.events.add,
                        onPointerHover: probe.events.add,
                        child: const SizedBox.expand(),
                      );
                    },
              ),
            ),
          ),
          Positioned.fromRect(
            rect: _actionRect,
            child: CloudyGlassPane(
              material: CloudyGlassMaterial.panel,
              shape: const CloudyGlassShape.radius(14),
              tonal: cloudyMocha.surface1,
              tonalRadius: CloudyRadii.allR2,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  );
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Align(
      alignment: Alignment.topLeft,
      child: underHost ? CloudyGlassHost(child: surface) : surface,
    ),
  );
}

/// An app ancestor that sets its own state when the pointer under it is
/// cancelled: through a raw [Listener], or a tap's cancel.
class _Ancestor extends StatefulWidget {
  /// Constructs the ancestor.
  // ignore: unnecessary_type_name_in_constructor
  const _Ancestor({required this.tap, required this.log, required this.child});

  final bool tap;
  final List<String> log;
  final Widget child;

  @override
  State<_Ancestor> createState() => _AncestorState();
}

class _AncestorState extends State<_Ancestor> {
  int _cancels = 0;

  void _cancelled(String what) {
    widget.log.add(what);
    setState(() => _cancels++);
  }

  @override
  Widget build(BuildContext context) => widget.tap
      ? GestureDetector(
          onTapDown: (_) {},
          onTapCancel: () => _cancelled('tap cancel $_cancels'),
          child: widget.child,
        )
      : Listener(
          onPointerCancel: (_) => _cancelled('cancel $_cancels'),
          child: widget.child,
        );
}

Map<String, Object?> _pane(
  int id,
  Rect r, {
  required String shape,
  required double radius,
  required bool interactive,
}) => {
  'id': id,
  'x': r.left,
  'y': r.top,
  'w': r.width,
  'h': r.height,
  'shape': shape,
  'radius': radius,
  'interactive': interactive,
};

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('support probe', () {
    testWidgets('Android: glass off, no channel call, no platform view', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(native.supportCalls, isEmpty);
      expect(native.viewCalls, isEmpty);
      expect(native.transparency, isNull);
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(AppKitView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('Linux: glass off, no channel call, no platform view', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(native.supportCalls, isEmpty);
      expect(native.viewCalls, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets(
      'iOS 26+ with Reduce Transparency off: glass on, one UiKitView',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
        expect(CloudyGlassSupport.instance.value, isTrue);
        expect(find.byType(UiKitView), findsOneWidget);
        expect(
          native.viewCalls.where((c) => c.method == 'create'),
          hasLength(1),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('macOS: glass off, no channel call, no platform view', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(CloudyGlassSupport.instance.available, isFalse);
      expect(native.supportCalls, isEmpty);
      expect(native.viewCalls, isEmpty);
      expect(find.byType(AppKitView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('an OS under 26 or Reduce Transparency on at launch: tonal', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
      // An OS without glass never subscribes to the flag.
      expect(native.transparency, isNull);

      await CloudyGlassSupport.debugReset();
      native.support = {'available': true, 'reduceTransparency': true};
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a malformed reply is reported and leaves glass off', (
      tester,
    ) async {
      GlassNative(tester)
        ..support = {'available': 'yes'}
        ..install();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
      expect(errors, hasLength(1));
      expect(
        errors.single.context.toString(),
        'while reading the native glass support reply; the glass surfaces '
        'stay tonal',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a malformed control size is reported; glass and Apple's "
        'controls stay on', (tester) async {
      GlassNative(tester)
        ..support = {
          'available': true,
          'reduceTransparency': false,
          'controls': {
            'switch': {'width': 63.0, 'height': 28.0},
            'slider': {'width': null, 'height': '34'},
          },
        }
        ..install();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: CloudyToggle(
              value: true,
              onChanged: (_) {},
              semanticLabel: 'Wi-Fi',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(CloudyGlassSupport.instance.value, isTrue);
      expect(find.byType(UiKitView), findsOneWidget);
      // Nothing seeded: the switch waits for its own report.
      expect(tester.getSize(find.byType(UiKitView)), Size.zero);
      expect(errors, hasLength(1));
      expect(
        errors.single.context.toString(),
        "while reading the native controls' sizes; each control lays out at "
        'its own report',
      );
      expect(
        (errors.single.exception as FormatException).message,
        'glassSupport sent controls '
        '{"switch": {"width": 63.0, "height": 28.0}, '
        '"slider": {"width": null, "height": "34"}}',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an override off iOS reads no glass, as the probe does', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      CloudyGlassSupport.debugOverride(available: true);
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isFalse);
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
      expect(native.viewCalls, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a Reduce Transparency flip swaps every live host in place', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      final pressState = tester.state(find.byType(CloudyPress));

      native.transparency!.success(true);
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
      expect(
        native.viewCalls.where((c) => c.method == 'dispose'),
        hasLength(1),
      );
      // Tonal again: the pane paints its own surface and the subtree reads
      // the plain palette.
      expect(CloudyTokens.of(probe.context!).palette, cloudyMocha);
      // The control kept its state across the swap.
      expect(tester.state(find.byType(CloudyPress)), same(pressState));

      native.transparency!.success(false);
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(native.viewCalls.where((c) => c.method == 'create'), hasLength(2));
      expect(
        CloudyTokens.of(probe.context!).palette.text3,
        cloudyMocha.glassDim,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'an awaited debugReset in a test body, the flag stream live, returns',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        expect(native.transparency, isNotNull);

        await CloudyGlassSupport.debugReset();
        await tester.pump();
        expect(native.transparency, isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'an unawaited debugReset has cancelled the flag stream when it returns',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        expect(native.transparency, isNotNull);

        unawaited(CloudyGlassSupport.debugReset());
        expect(native.transparency, isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('the first frame', () {
    testWidgets(
      'waits for the probe, then for the native view, and shows glass',
      (tester) async {
        final native = GlassNative(tester)
          ..supportGate = Completer<void>()
          ..createGate = Completer<void>()
          ..install();
        tester.binding.resetFirstFrameSent();
        await tester.pumpWidget(_app(_Probe()));
        expect(tester.binding.sendFramesToEngine, isFalse);
        native.supportGate!.complete();
        await tester.pump();
        expect(CloudyGlassSupport.instance.value, isTrue);
        expect(tester.binding.sendFramesToEngine, isFalse);
        native.createGate!.complete();
        await tester.pump();
        expect(tester.binding.sendFramesToEngine, isTrue);
        expect(find.byType(UiKitView), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'a probe that never answers shows the app after 500 ms, tonal',
      (tester) async {
        GlassNative(tester)
          ..supportGate = Completer<void>()
          ..install();
        tester.binding.resetFirstFrameSent();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pump(const Duration(milliseconds: 499));
        expect(tester.binding.sendFramesToEngine, isFalse);
        await tester.pump(const Duration(milliseconds: 1));
        expect(tester.binding.sendFramesToEngine, isTrue);
        expect(find.byType(UiKitView), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('Android never holds it', (tester) async {
      GlassNative(tester).install();
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(_app(_Probe()));
      expect(tester.binding.sendFramesToEngine, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('the pane list', () {
    testWidgets(
      'one send per layout with exact rects, none when nothing moved',
      (tester) async {
        final native = GlassNative(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        final expected = {
          'spacing': 0.0,
          'panes': [
            _pane(
              0,
              _backRect,
              shape: 'capsule',
              radius: 22,
              interactive: true,
            ),
            _pane(
              1,
              _actionRect,
              shape: 'radius',
              radius: 14,
              interactive: false,
            ),
          ],
        };
        expect(native.setPanes, [expected]);

        // A repaint inside a pane re-measures but sends nothing new.
        await native.pointer('down', 0, 38, 30);
        await tester.pump(const Duration(milliseconds: 50));
        await native.pointer('up', 0, 38, 30);
        await tester.pumpAndSettle();
        expect(probe.presses, 1);
        expect(native.setPanes, hasLength(1));

        // The back pane moves 8px right: one re-send with its new rect.
        await tester.pumpWidget(_app(probe, back: _backRect.translate(8, 0)));
        await tester.pumpAndSettle();
        expect(native.setPanes, hasLength(2));
        final panes = native.setPanes.last['panes']! as List<Object?>;
        expect(panes.first, {
          ...(expected['panes']! as List<Map<String, Object?>>).first,
          'x': 24.0,
        });
        await tester.pump(const Duration(seconds: 1));
        expect(native.setPanes, hasLength(2));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('no native tint: Flutter paints it over the glass', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      final panes = native.setPanes.single['panes']! as List<Object?>;
      for (final pane in panes) {
        expect((pane! as Map<Object?, Object?>).containsKey('tint'), isFalse);
      }
      // Each pane paints its tint in the host's content subtree, a later
      // sibling of the platform view: view, content.
      final stack = tester.widget<Stack>(
        find
            .descendant(
              of: find.byType(CloudyGlassHost),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect(stack.children, hasLength(2));
      expect(
        find.descendant(
          of: find.byWidget(stack.children[0]),
          matching: find.byWidgetPredicate((w) => w is UiKitView),
        ),
        findsOneWidget,
      );
      final tints = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(CloudyGlassPane),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((b) => b.decoration)
          .whereType<ShapeDecoration>()
          .toList();
      expect(tints.map((d) => d.color), [
        cloudyMocha.glassBarTint,
        cloudyMocha.glassTint,
      ]);
      expect(tints.first.shape, const StadiumBorder());
      expect(
        tints.last.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('touch', () {
    testWidgets(
      "a native press swells the interactive pane's tint and content, "
      'never its measured rect',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        double scale(int pane) => tester
            .widget<Transform>(
              find
                  .descendant(
                    of: find.byType(CloudyGlassPane).at(pane),
                    matching: find.byType(Transform),
                  )
                  .first,
            )
            .transform
            .storage[0];
        expect(scale(0), 1);
        await native.pointer('down', 0, 38, 30);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // The 44pt back pane grows by the measured 15pt: (44 + 15) / 44.
        expect(scale(0), closeTo(59 / 44, 1e-9));
        // The static action pane does not swell.
        expect(scale(1), 1);
        expect(native.setPanes, hasLength(1));
        await native.pointer('up', 0, 38, 30);
        await tester.pumpAndSettle();
        expect(scale(0), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'a native down/up over an interactive pane presses the control once',
      (tester) async {
        final native = GlassNative(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        await native.pointer('down', 0, 38, 30);
        await tester.pump();
        expect(probe.pressed, isTrue);
        expect(probe.presses, 0);
        await native.pointer('up', 0, 38, 30);
        await tester.pumpAndSettle();
        expect(probe.pressed, isFalse);
        expect(probe.presses, 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('two fingers on one pane are two re-injected pointers', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      await native.pointer('down', 0, 30, 30);
      await native.pointer('down', 0, 46, 30, touch: 2);
      await native.pointer('up', 0, 46, 30, touch: 2);
      await native.pointer('up', 0, 30, 30);
      await tester.pumpAndSettle();
      final downs = probe.events.whereType<PointerDownEvent>().toList();
      final ups = probe.events.whereType<PointerUpEvent>().toList();
      expect(downs.map((e) => e.position), const [
        Offset(30, 30),
        Offset(46, 30),
      ]);
      expect(downs.first.pointer, isNot(downs.last.pointer));
      expect(ups.map((e) => e.pointer), [
        downs.last.pointer,
        downs.first.pointer,
      ]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'a re-injected pointer carries its button only while it is down',
      (tester) async {
        final native = GlassNative(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        await native.pointer('down', 0, 30, 30);
        await native.pointer('move', 0, 32, 30);
        await native.pointer('up', 0, 32, 30);
        await native.pointer('down', 0, 30, 30, touch: 2);
        await native.pointer('cancel', 0, 30, 30, touch: 2);
        await tester.pumpAndSettle();
        expect(
          [
            for (final e in probe.events)
              (e.original!.runtimeType, e.buttons, e.kind),
          ],
          [
            (PointerDownEvent, kPrimaryButton, PointerDeviceKind.touch),
            (PointerMoveEvent, kPrimaryButton, PointerDeviceKind.touch),
            (PointerUpEvent, 0, PointerDeviceKind.touch),
            (PointerDownEvent, kPrimaryButton, PointerDeviceKind.touch),
            (PointerCancelEvent, 0, PointerDeviceKind.touch),
          ],
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('a native cancel lets go without pressing', (tester) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      expect(probe.pressed, isTrue);
      await native.pointer('cancel', 0, 0, 0);
      await tester.pumpAndSettle();
      expect(probe.pressed, isFalse);
      expect(probe.presses, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'a real tap on the pane while glass is on reaches native, not Flutter',
      (tester) async {
        final native = GlassNative(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(38, 30));
        await tester.pumpAndSettle();
        expect(probe.presses, 0);
        expect(probe.pressed, isFalse);
        // The platform view's recognizer took the pointer: native owns it.
        expect(
          native.viewCalls.where((c) => c.method == 'acceptGesture'),
          hasLength(1),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'a real tap off every interactive pane never reaches the platform view',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        // The gap between the capsules, and the non-interactive pane.
        await tester.tapAt(const Offset(200, 30));
        await tester.tapAt(_actionRect.center);
        await tester.pumpAndSettle();
        expect(
          native.viewCalls.where((c) => c.method == 'acceptGesture'),
          isEmpty,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('the same real tap with glass off fires the control', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': true, 'reduceTransparency': true}
        ..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(38, 30));
      await tester.pumpAndSettle();
      expect(probe.presses, 1);
      expect(native.viewCalls, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('re-floor', () {
    test('light glass re-floors the accent, its text and label, and its mixes '
        'from the re-floored accent', () {
      // components.css glass block: `--accent: var(--glass-accent)`,
      // `--accent-text` and `--accent-label: var(--glass-accent-text)`, the
      // quiet and line mixes reading the surface's own --accent. Chrome
      // 157.0.8103.38 paints `color-mix(in oklab, oklch(0.524 0.140 238)
      // 12%, oklch(0.995 0.003 275))` #E0EDF7 and `color-mix(in srgb, ...
      // 34%, ...)` #98CEE5 (the dark bar's #2C3749 re-read as the control).
      const l = cloudyLatte;
      final p = cloudyGlassPalette(l, l.surface1);
      expect(p.accent.toARGB32(), 0xFF0072B0);
      expect(p.accentText.toARGB32(), 0xFF00558D);
      expect(CloudyMix.accentLabel(p).toARGB32(), 0xFF00558D);
      expect(p.text2, l.text2);
      expect(p.chartSeries, l.chartSeries);
      expect(p.accentQuiet.toARGB32(), 0xFFE0EDF7);
      expect(p.accentLine.toARGB32(), 0xFF98CEE5);
      // Off glass the label keeps the shared light remix.
      expect(CloudyMix.accentLabel(l), isNot(l.accentText));
    });

    test('a seed hue re-floors its accent on the worst glass plates', () {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      for (final brightness in Brightness.values) {
        for (var hue = 30.0; hue <= 300; hue += 15) {
          final why = '${brightness.name} hue $hue';
          final p = buildCloudyTheme(
            brightness: brightness,
            hue: hue,
          ).extension<CloudyTokens>()!.palette;
          // The bar and panel tints over pure white and pure black, as the
          // 8-bit pixel a screen paints (contrast_test's plates).
          final plates = [
            for (final tint in [p.glassTint, p.glassBarTint])
              for (final under in const [Color(0xFFFFFFFF), Color(0xFF000000)])
                Color(Color.alphaBlend(tint, under).toARGB32()),
          ];
          final g = cloudyGlassPalette(p, p.surface1);
          for (final plate in plates) {
            expect(
              contrast(g.accentText, plate),
              greaterThanOrEqualTo(4.5),
              reason: '$why accent text on $plate',
            );
            expect(
              contrast(g.accent, plate),
              greaterThanOrEqualTo(3),
              reason: '$why accent on $plate',
            );
          }
          if (brightness == Brightness.light) {
            // The label the 70/30 remix painted on glass before the re-floor:
            // the page accent mixed with the text, on the page accent's quiet.
            final before = CloudyMix.tagText(p.accent, p);
            final beforeQuiet = CloudyMix.glassQuiet(p, p.surface1);
            final label = CloudyMix.accentLabel(g);
            final black = Color(
              Color.alphaBlend(p.glassTint, const Color(0xFF000000)).toARGB32(),
            );
            expect(
              contrast(label, black),
              greaterThanOrEqualTo(contrast(before, black)),
              reason: '$why label on the black panel plate',
            );
            expect(
              contrast(label, g.accentQuiet),
              greaterThanOrEqualTo(contrast(before, beforeQuiet)),
              reason: '$why label on its quiet fill',
            );
          }
        }
      }
    });

    testWidgets(
      "glass: the pane's subtree reads the web glass block's tokens",
      (tester) async {
        GlassNative(tester).install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        final theme = Theme.of(probe.context!);
        final p = CloudyTokens.of(probe.context!).palette;
        const m = cloudyMocha;
        expect(p.text3, m.glassDim);
        expect(p.text4, m.glassDim);
        expect(p.textPlaceholder, m.glassDim);
        expect(p.textDisabled, m.glassDisabled);
        expect(p.danger, m.glassDanger);
        expect(p.dangerText, m.glassDangerText);
        expect(p.text2, m.glassText2);
        expect(p.accentText, m.glassAccentText);
        expect(p.chartSeries, [...m.glassSeries, ...m.chartSeries.skip(2)]);
        // Dark --glass-accent is the page's own --accent.
        expect(p.accent, m.glassAccent);
        expect(p.accent, m.accent);
        // The bar's ground is the page tone: the mixes from tokens_test.
        expect(p.accentQuiet.toARGB32(), 0xFF2C3749);
        expect(p.accentLine.toARGB32(), 0xFF3C5C77);
        expect(p.iconDim, 0.9);
        expect(p.tintGround, m.bg);
        expect(p.glassGround, m.bg);
        // Untouched tokens stay.
        expect(p.text, m.text);
        // Material's own reads follow: onSurfaceVariant, error, the small
        // text and icon tiers.
        expect(theme.colorScheme.onSurfaceVariant, m.glassDim);
        expect(theme.colorScheme.error, m.glassDanger);
        expect(theme.colorScheme.primaryContainer.toARGB32(), 0xFF2C3749);
        expect(theme.textTheme.bodySmall!.color, m.glassDim);
        expect(theme.iconTheme.color, m.glassDim);
        expect(theme.inputDecorationTheme.hintStyle!.color, m.glassDim);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'tonal: each pane paints its opaque surface and re-floors nothing',
      (tester) async {
        GlassNative(tester).install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        expect(CloudyTokens.of(probe.context!).palette, cloudyMocha);
        expect(
          Theme.of(probe.context!).colorScheme.onSurfaceVariant,
          cloudyMocha.text3,
        );
        final panes = find.byType(CloudyGlassPane);
        expect(
          tester.renderObject(panes.first),
          paints..rrect(
            rrect: RRect.fromRectAndRadius(
              Offset.zero & _backRect.size,
              const Radius.circular(CloudyRadii.pill),
            ),
            color: cloudyMocha.surface1,
          ),
        );
        // The three elev-float coats, then the surface.
        expect(
          tester.renderObject(panes.last),
          paints
            ..rrect()
            ..rrect()
            ..rrect()
            ..rrect(
              rrect: RRect.fromRectAndRadius(
                Offset.zero & _actionRect.size,
                const Radius.circular(CloudyRadii.r2),
              ),
              color: cloudyMocha.surface1,
            ),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'a tonal panel floats on elev-float, a bar and native glass carry none',
      (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        // On glass the pane paints its tint (a ShapeDecoration), off glass
        // its tonal surface (a BoxDecoration).
        List<BoxShadow>? shadow(Finder pane) => switch (tester
            .widget<DecoratedBox>(
              find
                  .descendant(of: pane, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration) {
          final BoxDecoration d => d.boxShadow,
          final ShapeDecoration d => d.shadows,
          final other => throw StateError('pane decoration $other'),
        };
        final panes = find.byType(CloudyGlassPane);
        final glass = platform == TargetPlatform.iOS;
        expect(shadow(panes.first), isNull);
        expect(shadow(panes.last), glass ? isNull : cloudyMocha.elevFloat);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  group('every converted tint site, on glass', () {
    // Expected mixes: Chrome's paint of `color-mix(in srgb, var(--c) p%,
    // var(--bg))` dark, success 22% #354944 and accent-2 14% #3C3035 (Chrome
    // 155 screenshot pixels); glass-danger (red 319 of 255 declared, #FFC5CF
    // painted) 22% #5F4652, 14% #483945, 30% #76535E (Chrome 156.0.8078.79
    // canvas readback, success 22% re-read at #354944 as its control). A mix
    // of the painted hexes lands under on the red. Inside an opaque ground the
    // tint ground is transparent, so the same tint lays translucent at its
    // share as alpha (share x 255, rounded): 14% 0x24, 22% 0x38, 80% 0xCC.
    Widget onGlass(Widget child) => MaterialApp(
      theme: buildCloudyTheme(),
      home: Align(
        alignment: Alignment.topLeft,
        child: CloudyGlassHost(
          child: CloudyGlassPane(
            material: CloudyGlassMaterial.bar,
            shape: const CloudyGlassShape.radius(14),
            tonal: cloudyMocha.surface1,
            tonalRadius: CloudyRadii.allR2,
            child: Padding(padding: const EdgeInsets.all(8), child: child),
          ),
        ),
      ),
    );

    int boxColor(WidgetTester tester, String key, {Finder? within}) {
      final finder = find.byKey(ValueKey(key));
      final box = tester.widget<Container>(
        within == null ? finder : find.descendant(of: within, matching: finder),
      );
      return (box.decoration! as BoxDecoration).color!.toARGB32();
    }

    // Each tint once on the tone and once in a card on it: the card resets
    // the tint ground, so a site reading the wrong ground (the glass ground,
    // which no opaque ground resets) reds on one of the two.
    for (final inCard in [false, true]) {
      final where = inCard ? 'in a card on the tone' : 'on the tone';
      Widget placed(Widget child) =>
          onGlass(inCard ? CloudyCard(child: child) : child);

      testWidgets('the diff marks mix $where', (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(
          placed(
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KeyedSubtree(
                  key: ValueKey('add'),
                  child: CloudyDiffMark(
                    text: 'a',
                    variant: CloudyDiffVariant.add,
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('remove'),
                  child: CloudyDiffMark(
                    text: 'b',
                    variant: CloudyDiffVariant.remove,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final (variant, expected) in [
          ('add', inCard ? 0x387CD591 : 0xFF354944),
          ('remove', inCard ? 0x38FFC5CF : 0xFF5F4652),
        ]) {
          expect(
            boxColor(
              tester,
              'cloudyDiffMarkBody',
              within: find.byKey(ValueKey(variant)),
            ),
            expected,
            reason: variant,
          );
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets(
      "Material's containers mix onto the tone, and lay translucent in a card",
      (tester) async {
        GlassNative(tester).install();
        late BuildContext onTone;
        late BuildContext onCard;
        await tester.pumpWidget(
          onGlass(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Builder(
                  builder: (context) {
                    onTone = context;
                    return const SizedBox(width: 8, height: 8);
                  },
                ),
                CloudyCard(
                  child: Builder(
                    builder: (context) {
                      onCard = context;
                      return const SizedBox(width: 8, height: 8);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final tone = Theme.of(onTone).colorScheme;
        expect(tone.errorContainer.toARGB32(), 0xFF483945);
        expect(tone.secondaryContainer.toARGB32(), 0xFF3C3035);
        expect(
          Theme.of(onCard).colorScheme.errorContainer.toARGB32(),
          0x24FFC5CF,
        );
        expect(
          Theme.of(onCard).colorScheme.secondaryContainer.toARGB32(),
          0x24E88761,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "an invalid select's ring in a card on glass mixes onto the glass tone",
      (tester) async {
        GlassNative(tester).install();
        final node = FocusNode();
        addTearDown(node.dispose);
        final press = FocusNode(skipTraversal: true);
        addTearDown(press.dispose);
        final fold = AnimationController(vsync: const TestVSync(), value: 1);
        addTearDown(fold.dispose);
        late CloudyPalette inCard;
        await tester.pumpWidget(
          onGlass(
            SizedBox(
              width: 240,
              child: CloudyCard(
                child: Builder(
                  builder: (context) {
                    inCard = CloudyTokens.of(context).palette;
                    // The drawn trigger itself: a CloudySelect is Apple's
                    // wherever glass is on.
                    return CloudySelectTrigger(
                      value: 'Region',
                      onPressed: () {},
                      invalid: true,
                      fold: fold,
                      pressNode: press,
                      focusNode: node,
                      onKeyEvent: (_, _) => KeyEventResult.ignored,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        node.requestFocus();
        await tester.pumpAndSettle();
        final box = tester.widget<Container>(
          find.byKey(const ValueKey('cloudySelectTriggerBox')),
        );
        expect(
          (box.decoration! as BoxDecoration).boxShadow!.single.color.toARGB32(),
          0xFF76535E,
        );
        // The static costume's closed ring, on the same palette.
        expect(
          cloudySelectTriggerColors(
            inCard,
            expanded: false,
            focused: true,
            hovered: false,
            invalid: true,
            disabled: false,
          ).halo!.toARGB32(),
          0xFF76535E,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('the code copy hover lays translucent on its own well', (
      tester,
    ) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        onGlass(
          SizedBox(
            width: 320,
            child: CloudyCodeBlock(code: 'flutter test', onCopy: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final copy = find.byKey(const ValueKey('cloudyCodeCopy'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(copy));
      await tester.pumpAndSettle();
      expect(boxColor(tester, 'cloudyCodeCopy'), 0xCC363847);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('every opaque ground resets the tint ground for its subtree', (
      tester,
    ) async {
      GlassNative(tester).install();
      final seen = <String, Color>{};
      Widget probe(String where) => Builder(
        builder: (context) {
          seen[where] = CloudyTokens.of(context).palette.tintGround;
          return const SizedBox(width: 8, height: 8);
        },
      );
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        onGlass(
          SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                probe('tone'),
                CloudyCard(child: probe('card')),
                CloudySettingsCard(
                  rows: [
                    CloudySettingRow(label: 'Row', control: probe('settings')),
                  ],
                ),
                CloudyCallout(
                  title: 'Saved',
                  body: 'Changes are live.',
                  actions: [probe('callout')],
                ),
                CloudyDataTable(
                  columns: const [CloudyTableColumn(label: 'Cell')],
                  rows: [
                    CloudyTableRow(key: 'r', cells: [probe('table')]),
                  ],
                ),
                SizedBox(
                  height: 40,
                  child: CloudySky(controller: scroll, child: probe('sky')),
                ),
                CloudyInput(leading: probe('input'), onChanged: (_) {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen['tone'], cloudyMocha.bg);
      for (final where in [
        'card',
        'settings',
        'callout',
        'table',
        'sky',
        'input',
      ]) {
        expect(seen[where], const Color(0x00000000), reason: where);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('tints on glass', () {
    // A bar pane (tint ground: mocha bg #20222E) holding a success tag, and
    // the same tag inside a card on that pane. On iOS 26+ every button,
    // a pager's pages included, is Apple's own, so no drawn button costume
    // sits on glass; the tag does. By hand, `color-mix(in srgb, c p%,
    // ground)`: success #7CD591 14% -> #2D3B3C, and inside the card, where
    // the ground resets, translucent at 0x24.
    Widget tinted(Key key) => KeyedSubtree(
      key: key,
      child: const CloudyTag('live', variant: CloudyTagVariant.success),
    );

    Widget app() => MaterialApp(
      theme: buildCloudyTheme(),
      home: Align(
        alignment: Alignment.topLeft,
        child: CloudyGlassHost(
          child: CloudyGlassPane(
            material: CloudyGlassMaterial.bar,
            shape: const CloudyGlassShape.radius(14),
            tonal: cloudyMocha.surface1,
            tonalRadius: CloudyRadii.allR2,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 24,
                children: [
                  tinted(const ValueKey('onGlass')),
                  CloudyCard(child: tinted(const ValueKey('onCard'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    BoxDecoration body(WidgetTester tester, String where, String key) =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: find.byKey(ValueKey(where)),
                    matching: find.byKey(ValueKey(key)),
                  ),
                )
                .decoration!
            as BoxDecoration;

    testWidgets(
      'a tag mixes opaque on the glass tone, and lays translucent over a card '
      'on it',
      (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        expect(CloudyGlassSupport.instance.value, isTrue);
        for (final (where, tag) in [
          ('onGlass', 0xFF2D3B3C),
          ('onCard', 0x247CD591),
        ]) {
          expect(
            (body(tester, where, 'cloudyTagBody').color!).toARGB32(),
            tag,
            reason: '$where tag',
          );
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('the glass ground', () {
    testWidgets(
      "an invalid field's ring in a card on glass mixes onto the glass tone",
      (tester) async {
        GlassNative(tester).install();
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: CloudyGlassHost(
                child: CloudyGlassPane(
                  material: CloudyGlassMaterial.bar,
                  shape: const CloudyGlassShape.radius(14),
                  tonal: cloudyMocha.surface1,
                  tonalRadius: CloudyRadii.allR2,
                  child: SizedBox(
                    width: 240,
                    child: CloudyCard(
                      child: CloudyInput(
                        focusNode: node,
                        invalid: true,
                        onChanged: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        node.requestFocus();
        await tester.pumpAndSettle();
        final box = tester.widget<AnimatedContainer>(
          find.byKey(const ValueKey('cloudyInputBox')),
        );
        // The ring lands outside the field, on what surrounds it, so it mixes
        // onto the glass ground the card does not reset: glass-danger 30% on
        // mocha bg, which Chrome 156 paints #76535E.
        expect(
          (box.decoration! as BoxDecoration).boxShadow!.single.color.toARGB32(),
          0xFF76535E,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  testWidgets('a pane with no host names the fix', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyGlassPane(
          material: CloudyGlassMaterial.panel,
          shape: const CloudyGlassShape.radius(14),
          tonal: cloudyMocha.surface1,
          tonalRadius: CloudyRadii.allR2,
          child: const SizedBox(),
        ),
      ),
    );
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      error.toString(),
      'CloudyGlassPane has no CloudyGlassHost above it.\n'
      'Wrap the surface holding the pane in a CloudyGlassHost: the host owns '
      'the one native view every pane below it joins.',
    );
  });

  testWidgets('a host inside a host names the fix', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: const CloudyGlassHost(child: CloudyGlassHost(child: SizedBox())),
      ),
    );
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      error.toString(),
      'CloudyGlassHost inside another CloudyGlassHost.\n'
      'Glass never nests: place the inner surface beside the outer host, '
      'or make it a pane of it.',
    );
  });

  testWidgets('a mounted tonal host turned glass inside a host names the fix', (
    tester,
  ) async {
    Future<void> pump({required bool tonal}) => tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyGlassHost(
          child: CloudyGlassHost(tonal: tonal, child: const SizedBox()),
        ),
      ),
    );
    await pump(tonal: true);
    expect(tester.takeException(), isNull);
    await pump(tonal: false);
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      error.toString(),
      'CloudyGlassHost inside another CloudyGlassHost.\n'
      'Glass never nests: place the inner surface beside the outer host, '
      'or make it a pane of it.',
    );
  });

  testWidgets('a mounted host moved under a host names the fix', (
    tester,
  ) async {
    final inner = GlobalKey();
    Future<void> pump({required bool wrapped}) {
      final host = CloudyGlassHost(key: inner, child: const SizedBox());
      return tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: wrapped ? CloudyGlassHost(child: host) : host,
        ),
      );
    }

    await pump(wrapped: false);
    expect(tester.takeException(), isNull);
    final state = inner.currentState;
    await pump(wrapped: true);
    // Moved, not rebuilt: the same state now sits under the outer host.
    expect(inner.currentState, same(state));
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      error.toString(),
      'CloudyGlassHost inside another CloudyGlassHost.\n'
      'Glass never nests: place the inner surface beside the outer host, '
      'or make it a pane of it.',
    );
  });

  testWidgets('the nesting check stops at the first host: elements above it '
      'cost nothing', (tester) async {
    Widget wrap(int depth, Widget child) =>
        depth == 0 ? child : KeyedSubtree(child: wrap(depth - 1, child));
    Future<int> visited(int above) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: wrap(
            above,
            const CloudyGlassHost(child: CloudyPopover(child: SizedBox())),
          ),
        ),
      );
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(
        error.toString(),
        'CloudyPopover inside another glass surface.\n'
        'A floating panel never nests in glass: mount it through an '
        'OverlayPortal, so it floats in the Overlay beside the surface '
        'that opens it. Until then it paints its tonal surface.',
      );
      return debugCloudyGlassNestedVisited;
    }

    final shallow = await visited(0);
    final deep = await visited(40);
    expect(shallow, greaterThan(0));
    expect(deep, shallow);
  });

  for (final location in OverlayChildLocation.values) {
    testWidgets('a popover lifted out of a host (${location.name}) stops '
        'walking where no host lies above', (tester) async {
      Widget wrap(int depth, Widget child) =>
          depth == 0 ? child : KeyedSubtree(child: wrap(depth - 1, child));
      Future<int> visited(int above) async {
        final portal = OverlayPortalController()..show();
        debugCloudyGlassNestedVisited = -1;
        await tester.pumpWidget(
          wrap(
            above,
            MaterialApp(
              theme: buildCloudyTheme(),
              home: CloudyGlassHost(
                child: OverlayPortal(
                  overlayLocation: location,
                  controller: portal,
                  overlayChildBuilder: (_) => const Positioned(
                    left: 0,
                    top: 0,
                    width: 100,
                    height: 100,
                    child: CloudyPopover(child: SizedBox()),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        return debugCloudyGlassNestedVisited;
      }

      final shallow = await visited(0);
      final deep = await visited(40);
      expect(shallow, greaterThan(0));
      expect(deep, shallow);
    });
  }

  testWidgets('a popover with no host above walks nothing', (tester) async {
    Widget wrap(int depth, Widget child) =>
        depth == 0 ? child : KeyedSubtree(child: wrap(depth - 1, child));
    for (final above in [0, 40]) {
      debugCloudyGlassNestedVisited = -1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: wrap(above, const CloudyPopover(child: SizedBox())),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(debugCloudyGlassNestedVisited, 0);
    }
  });

  const hostNested =
      'CloudyGlassHost inside another CloudyGlassHost.\n'
      'Glass never nests: place the inner surface beside the outer host, '
      'or make it a pane of it.';

  // Pumps [build] and returns each error reported meanwhile, in order.
  Future<List<String>> reported(
    WidgetTester tester,
    Future<void> Function() build,
  ) async {
    final errors = <String>[];
    final prior = FlutterError.onError;
    FlutterError.onError = (details) =>
        errors.add(details.exception.toString());
    try {
      await build();
    } finally {
      FlutterError.onError = prior;
    }
    return errors;
  }

  testWidgets('a host moved under a host and back out reports once per '
      'nesting and keeps working', (tester) async {
    final inner = GlobalKey();
    // 0: alone; 1: under a host; 2: moved deeper under a host, still nested.
    Future<void> pump(int place) {
      final host = CloudyGlassHost(key: inner, child: const SizedBox());
      return tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: switch (place) {
            0 => host,
            1 => CloudyGlassHost(child: host),
            _ => CloudyGlassHost(
              child: Padding(padding: EdgeInsets.zero, child: host),
            ),
          },
        ),
      );
    }

    await pump(0);
    final state = inner.currentState;
    for (final (place, expected) in [
      (1, [hostNested]),
      (1, <String>[]),
      (2, <String>[]),
      (0, <String>[]),
      (1, [hostNested]),
      (0, <String>[]),
    ]) {
      expect(
        await reported(tester, () => pump(place)),
        expected,
        reason: 'place: $place',
      );
      expect(inner.currentState, same(state));
      expect(
        find.byType(CloudyGlassHost),
        place > 0 ? findsNWidgets(2) : findsOneWidget,
      );
    }
    expect(await reported(tester, tester.pump), isEmpty);
  });

  testWidgets('a keyed host mounted under a host reports, then keeps '
      'working as it moves out and back', (tester) async {
    final inner = GlobalKey();
    Future<void> pump({required bool wrapped}) {
      final host = CloudyGlassHost(key: inner, child: const SizedBox());
      return tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: wrapped ? CloudyGlassHost(child: host) : host,
        ),
      );
    }

    for (final (wrapped, expected) in [
      (true, [hostNested]),
      (false, <String>[]),
      (true, [hostNested]),
      (false, <String>[]),
    ]) {
      expect(
        await reported(tester, () => pump(wrapped: wrapped)),
        expected,
        reason: 'wrapped: $wrapped',
      );
      expect(
        find.byType(CloudyGlassHost),
        wrapped ? findsNWidgets(2) : findsOneWidget,
      );
    }
  });

  testWidgets(
    'a host moved under a glass host paints its panes tonal, no native view, '
    'and turns glass again once moved out',
    (tester) async {
      GlassNative(tester).install();
      final inner = GlobalKey();
      final pane = CloudyGlassPane(
        material: CloudyGlassMaterial.panel,
        shape: const CloudyGlassShape.radius(14),
        tonal: cloudyMocha.surface1,
        tonalRadius: CloudyRadii.allR2,
        child: const SizedBox(width: 40, height: 40),
      );
      Future<void> pump({required bool wrapped}) {
        final host = CloudyGlassHost(key: inner, child: pane);
        return tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Center(
              child: wrapped
                  ? CloudyGlassHost(child: SizedBox(width: 80, child: host))
                  : SizedBox(width: 80, child: host),
            ),
          ),
        );
      }

      Decoration paneDecoration() => tester
          .widget<DecoratedBox>(
            find
                .descendant(
                  of: find.byType(CloudyGlassPane),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .decoration;

      await pump(wrapped: false);
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(paneDecoration(), isA<ShapeDecoration>());

      expect(await reported(tester, () => pump(wrapped: true)), [hostNested]);
      await tester.pumpAndSettle();
      // Only the outer host's view; the inner one holds its pane tonal.
      expect(find.byType(UiKitView), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(inner),
          matching: find.byType(UiKitView),
        ),
        findsNothing,
      );
      final tonal = paneDecoration();
      expect(tonal, isA<BoxDecoration>());
      expect((tonal as BoxDecoration).color, cloudyMocha.surface1);

      expect(await reported(tester, () => pump(wrapped: false)), isEmpty);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(inner),
          matching: find.byType(UiKitView),
        ),
        findsOneWidget,
      );
      expect(paneDecoration(), isA<ShapeDecoration>());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a pane list native refuses is reported, naming the step', (
    tester,
  ) async {
    GlassNative(tester)
      ..setPanesError = PlatformException(code: 'bad-pane')
      ..install();
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    await tester.pumpWidget(_app(_Probe()));
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(errors, hasLength(1));
    expect(errors.single.exception, isA<PlatformException>());
    expect(
      errors.single.context.toString(),
      'while sending the glass panes to their native view',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'glass turning off mid-press lets the control go without pressing',
    (tester) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      expect(probe.pressed, isTrue);
      native.transparency!.success(true);
      await tester.pumpAndSettle();
      expect(probe.pressed, isFalse);
      expect(probe.presses, 0);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a host turned tonal mid-press drops its view and lets the control go',
    (tester) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      await tester.pumpWidget(_app(probe));
      await tester.pumpAndSettle();
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      expect(probe.pressed, isTrue);
      await tester.pumpWidget(_app(probe, tonal: true));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(probe.pressed, isFalse);
      expect(probe.presses, 0);
      // The pane paints its own surface and the subtree reads the plain
      // palette, though glass itself is still on.
      expect(CloudyGlassSupport.instance.value, isTrue);
      expect(CloudyTokens.of(probe.context!).palette, cloudyMocha);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a host moved under a host mid-press lets the control go, drops its '
    'view, and presses again once moved out',
    (tester) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      final inner = GlobalKey();
      final node = FocusNode();
      addTearDown(node.dispose);
      Future<void> pump({required bool wrapped}) => tester.pumpWidget(
        _app(probe, focus: node, hostKey: inner, underHost: wrapped),
      );

      Finder innerViews() => find.descendant(
        of: find.byKey(inner),
        matching: find.byType(UiKitView),
      );

      await pump(wrapped: false);
      await tester.pumpAndSettle();
      final first = native.viewId;
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      expect(probe.pressed, isTrue);

      expect(await reported(tester, () => pump(wrapped: true)), [hostNested]);
      await tester.pumpAndSettle();
      expect(innerViews(), findsNothing);
      expect(probe.events.last, isA<PointerCancelEvent>());
      expect(probe.pressed, isFalse);
      // The disposed view's channel is closed: a late touch on it reaches
      // nothing.
      final seen = probe.events.length;
      for (final phase in ['up', 'down', 'up']) {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'cloudy_xui/glass/$first',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('pointer', {
              'phase': phase,
              'id': 0,
              'touch': 1,
              'x': 38.0,
              'y': 30.0,
            }),
          ),
          (_) {},
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(probe.events, hasLength(seen));
      expect(probe.presses, 0);

      expect(await reported(tester, () => pump(wrapped: false)), isEmpty);
      await tester.pumpAndSettle();
      expect(innerViews(), findsOneWidget);
      expect(native.viewId, isNot(first));
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      await native.pointer('up', 0, 38, 30);
      await tester.pumpAndSettle();
      expect(probe.presses, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a host moved mid-press, still glass, keeps the touch: its up presses',
    (tester) async {
      final native = GlassNative(tester)..install();
      final probe = _Probe();
      final host = GlobalKey();
      final node = FocusNode();
      addTearDown(node.dispose);
      Future<void> pump({required bool padded}) {
        final app = _app(probe, focus: node, hostKey: host);
        return tester.pumpWidget(
          padded ? Padding(padding: EdgeInsets.zero, child: app) : app,
        );
      }

      await pump(padded: false);
      await tester.pumpAndSettle();
      await native.pointer('down', 0, 38, 30);
      await tester.pump();
      expect(probe.pressed, isTrue);
      final state = host.currentState;
      await pump(padded: true);
      await tester.pumpAndSettle();
      expect(host.currentState, same(state));
      expect(tester.takeException(), isNull);
      expect(probe.events.whereType<PointerCancelEvent>(), isEmpty);
      await native.pointer('up', 0, 38, 30);
      await tester.pumpAndSettle();
      expect(probe.presses, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a host moved under a host as it turns tonal reports nothing', (
    tester,
  ) async {
    final inner = GlobalKey();
    Future<void> pump({required bool wrapped}) {
      final host = CloudyGlassHost(
        key: inner,
        tonal: wrapped,
        child: const SizedBox(),
      );
      return tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: wrapped ? CloudyGlassHost(child: host) : host,
        ),
      );
    }

    await pump(wrapped: false);
    final state = inner.currentState;
    expect(await reported(tester, () => pump(wrapped: true)), isEmpty);
    // Moved, then updated tonal in the same frame.
    expect(inner.currentState, same(state));
  });

  testWidgets('a host disposed mid-press cancels the held pointer', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final probe = _Probe();
    await tester.pumpWidget(_app(probe));
    await tester.pumpAndSettle();
    await native.pointer('down', 0, 38, 30);
    await tester.pump();
    expect(probe.pressed, isTrue);
    final pointer = probe.events.single.pointer;
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    expect(probe.events.last, isA<PointerCancelEvent>());
    expect(probe.events.last.pointer, pointer);
    expect(probe.presses, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final tap in [false, true]) {
    for (final path in ['disposed', 'moved under a host', 'turned tonal']) {
      testWidgets(
        'a host $path mid-press cancels the pointer for an ancestor that '
        'sets state on it (${tap ? 'tap' : 'listener'})',
        (tester) async {
          final native = GlassNative(tester)..install();
          final probe = _Probe();
          final log = <String>[];
          final host = GlobalKey();
          final node = FocusNode();
          addTearDown(node.dispose);
          Future<void> pump(Widget app) =>
              tester.pumpWidget(_Ancestor(tap: tap, log: log, child: app));

          await pump(_app(probe, focus: node, hostKey: host));
          await tester.pumpAndSettle();
          await native.pointer('down', 0, 38, 30);
          // Past the tap's down deadline, so a cancel reaches onTapCancel.
          await tester.pump(const Duration(milliseconds: 150));
          final errors = await reported(tester, () async {
            await pump(switch (path) {
              'disposed' => const SizedBox(),
              'moved under a host' => _app(
                probe,
                focus: node,
                hostKey: host,
                underHost: true,
              ),
              _ => _app(probe, focus: node, hostKey: host, tonal: true),
            });
            await tester.pump();
          });
          expect(errors, [if (path == 'moved under a host') hostNested]);
          expect(log, [if (tap) 'tap cancel 0' else 'cancel 0']);
          expect(probe.events.last, isA<PointerCancelEvent>());
          expect(probe.presses, 0);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  }

  testWidgets('a nested host gone before its first frame ends reports '
      'nothing', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final binding = tester.binding;
    final owner = binding.buildOwner!;
    final errors = await reported(tester, () async {
      // Mounted and removed between frames: the report's post-frame callback
      // finds a host that is gone.
      binding.attachRootWidget(
        binding.wrapWithDefaultView(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: const CloudyGlassHost(
              child: CloudyGlassHost(child: SizedBox()),
            ),
          ),
        ),
      );
      owner.buildScope(binding.rootElement!);
      expect(find.byType(CloudyGlassHost), findsNWidgets(2));
      binding.attachRootWidget(binding.wrapWithDefaultView(const SizedBox()));
      owner
        ..buildScope(binding.rootElement!)
        ..finalizeTree();
      await tester.pump();
    });
    expect(errors, isEmpty);
  });

  testWidgets(
    "an app's onError that throws on the nesting report leaves a working "
    'tree',
    (tester) async {
      GlassNative(tester).install();
      final inner = GlobalKey();
      Future<void> pump({required bool wrapped}) {
        final host = CloudyGlassHost(key: inner, child: const SizedBox());
        return tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Center(child: wrapped ? CloudyGlassHost(child: host) : host),
          ),
        );
      }

      await pump(wrapped: false);
      await tester.pumpAndSettle();
      final seen = <String>[];
      final prior = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.exception.toString();
        seen.add(text);
        if (text == hostNested) throw StateError('the app rethrows');
      };
      try {
        await pump(wrapped: true);
      } finally {
        FlutterError.onError = prior;
      }
      expect(seen.first, hostNested);
      expect(find.byType(CloudyGlassHost), findsNWidgets(2));
      for (final (wrapped, expected) in [
        (false, <String>[]),
        (true, [hostNested]),
        (false, <String>[]),
      ]) {
        expect(
          await reported(tester, () async {
            await pump(wrapped: wrapped);
            await tester.pumpAndSettle();
          }),
          expected,
          reason: 'wrapped: $wrapped',
        );
        expect(
          find.byType(CloudyGlassHost),
          wrapped ? findsNWidgets(2) : findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: find.byKey(inner),
          matching: find.byType(UiKitView),
        ),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  test('the glass core is not public: only the support state is exported', () {
    final exports = File('lib/cloudy_xui.dart').readAsLinesSync();
    expect(exports.where((line) => line.contains('glass')), [
      "export 'src/glass.dart' show CloudyGlassSupport;",
    ]);
  });

  test('no BackdropFilter or blur anywhere in lib', () {
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final src = file.readAsStringSync();
      for (final banned in ['BackdropFilter', 'ImageFilter.blur']) {
        expect(src, isNot(contains(banned)), reason: '$banned in ${file.path}');
      }
    }
  });
}
