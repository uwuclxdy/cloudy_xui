// The glass plugin core over fake channels: the support probe and its Reduce
// Transparency stream, the pane list a host sends its platform view, the
// native-owned touch re-injected into Flutter's pointer pipeline, the
// re-floor a glass pane's subtree reads, and the tonal fallback with no
// platform view and no channel traffic.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _support = MethodChannel('cloudy_xui');
const _transparency = EventChannel('cloudy_xui/reduce_transparency');
const _codec = StandardMethodCodec();

/// Every fake native channel one test drives, with what each one heard.
class _Native {
  /// Constructs the fakes for one test.
  // ignore: unnecessary_type_name_in_constructor
  _Native(this.tester);

  final WidgetTester tester;
  Map<String, Object?> support = {
    'available': true,
    'reduceTransparency': false,
  };
  final supportCalls = <MethodCall>[];
  final viewCalls = <MethodCall>[];
  final setPanes = <Map<Object?, Object?>>[];
  final glassChannels = <String>{};
  PlatformException? setPanesError;
  Completer<void>? supportGate;
  Completer<void>? createGate;
  MockStreamHandlerEventSink? transparency;

  TestDefaultBinaryMessenger get _messenger =>
      tester.binding.defaultBinaryMessenger;

  void install() {
    _messenger.setMockMethodCallHandler(_support, (call) async {
      supportCalls.add(call);
      if (supportGate case final gate?) await gate.future;
      return call.method == 'glassSupport' ? support : null;
    });
    _messenger.setMockStreamHandler(
      _transparency,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          transparency = sink;
        },
        onCancel: (arguments) {
          transparency = null;
        },
      ),
    );
    _messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      viewCalls.add(call);
      if (call.method == 'create') {
        if (createGate case final gate?) await gate.future;
        final id = (call.arguments as Map<Object?, Object?>)['id']! as int;
        final name = 'cloudy_xui/glass/$id';
        glassChannels.add(name);
        _messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
          if (call.method == 'setPanes') {
            setPanes.add(call.arguments as Map<Object?, Object?>);
            if (setPanesError case final error?) throw error;
          }
          return null;
        });
      }
      return null;
    });
    addTearDown(() {
      _messenger
        ..setMockMethodCallHandler(_support, null)
        ..setMockStreamHandler(_transparency, null)
        ..setMockMethodCallHandler(SystemChannels.platform_views, null);
      for (final name in glassChannels) {
        _messenger.setMockMethodCallHandler(MethodChannel(name), null);
      }
    });
  }

  int get viewId {
    final create = viewCalls.lastWhere((c) => c.method == 'create');
    return (create.arguments as Map<Object?, Object?>)['id']! as int;
  }

  /// Native reporting one [phase] of [touch] on pane [id] at host-local
  /// [x], [y].
  Future<void> pointer(
    String phase,
    int id,
    double x,
    double y, {
    int touch = 1,
  }) async {
    await _messenger.handlePlatformMessage(
      'cloudy_xui/glass/$viewId',
      _codec.encodeMethodCall(
        MethodCall('pointer', {
          'phase': phase,
          'id': id,
          'touch': touch,
          'x': x,
          'y': y,
        }),
      ),
      (_) {},
    );
  }
}

/// What one press under test saw.
class _Probe {
  int presses = 0;
  bool pressed = false;
  bool hovered = false;
  BuildContext? context;
  final events = <PointerEvent>[];
}

const _hostSize = Size(400, 60);
const _backRect = Rect.fromLTWH(16, 8, 44, 44);
const _actionRect = Rect.fromLTWH(296, 8, 88, 44);

Widget _app(_Probe probe, {Rect back = _backRect, FocusNode? focus}) {
  final node = focus ?? FocusNode();
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: _hostSize,
        child: CloudyGlassHost(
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
                            ..hovered = hovered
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
      ),
    ),
  );
}

Map<String, Object?> _pane(
  int id,
  Rect r, {
  required String shape,
  required double radius,
  required int? tint,
  required bool interactive,
}) => {
  'id': id,
  'x': r.left,
  'y': r.top,
  'w': r.width,
  'h': r.height,
  'shape': shape,
  'radius': radius,
  'tint': tint,
  'interactive': interactive,
};

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('support probe', () {
    testWidgets('Android: glass off, no channel call, no platform view', (
      tester,
    ) async {
      final native = _Native(tester)..install();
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
      final native = _Native(tester)..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(native.supportCalls, isEmpty);
      expect(native.viewCalls, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets(
      'iOS 26+ with Reduce Transparency off: glass on, one UiKitView',
      (tester) async {
        final native = _Native(tester)..install();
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

    testWidgets('macOS 26+: glass on, one AppKitView', (tester) async {
      _Native(tester).install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isTrue);
      expect(find.byType(AppKitView), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('an OS under 26 or Reduce Transparency on at launch: tonal', (
      tester,
    ) async {
      final native = _Native(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(_app(_Probe()));
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(find.byType(UiKitView), findsNothing);
      // An OS without glass never subscribes to the flag.
      expect(native.transparency, isNull);

      CloudyGlassSupport.debugReset();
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
      _Native(tester)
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

    testWidgets('a Reduce Transparency flip swaps every live host in place', (
      tester,
    ) async {
      final native = _Native(tester)..install();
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
  });

  group('the first frame', () {
    testWidgets(
      'waits for the probe, then for the native view, and shows glass',
      (tester) async {
        final native = _Native(tester)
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
        _Native(tester)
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
      _Native(tester).install();
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(_app(_Probe()));
      expect(tester.binding.sendFramesToEngine, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('the pane list', () {
    testWidgets(
      'one send per layout with exact rects, none when nothing moved',
      (tester) async {
        final native = _Native(tester)..install();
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
              tint: 0xE620222E,
              interactive: true,
            ),
            _pane(
              1,
              _actionRect,
              shape: 'radius',
              radius: 14,
              tint: 0xDB2B2D3A,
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

    testWidgets(
      'macOS sends no native tint: Flutter paints it over the glass',
      (tester) async {
        final native = _Native(tester)..install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        final panes = native.setPanes.single['panes']! as List<Object?>;
        expect(panes.map((p) => (p! as Map<Object?, Object?>)['tint']), [
          null,
          null,
        ]);
        // The tint paints in a later sibling of the platform view, inside
        // the same Stack: view, tint, content.
        final stack = tester.widget<Stack>(
          find
              .descendant(
                of: find.byType(CloudyGlassHost),
                matching: find.byType(Stack),
              )
              .first,
        );
        expect(stack.children, hasLength(3));
        final view = stack.children[0] as Positioned;
        final tint = stack.children[1] as Positioned;
        expect(
          find.descendant(
            of: find.byWidget(view),
            matching: find.byType(AppKitView),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byWidget(tint),
            matching: find.byType(CustomPaint),
          ),
          findsOneWidget,
        );
        final painter = find.descendant(
          of: find.byWidget(tint),
          matching: find.byType(CustomPaint),
        );
        expect(
          tester.renderObject(painter),
          paints
            ..rrect(
              rrect: RRect.fromRectAndRadius(
                _backRect,
                const Radius.circular(22),
              ),
              color: cloudyMocha.glassBarTint,
            )
            ..rrect(
              rrect: RRect.fromRectAndRadius(
                _actionRect,
                const Radius.circular(14),
              ),
              color: cloudyMocha.glassTint,
            ),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  group('touch', () {
    testWidgets(
      'a native down/up over an interactive pane presses the control once',
      (tester) async {
        final native = _Native(tester)..install();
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
      final native = _Native(tester)..install();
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
        final native = _Native(tester)..install();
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
          [for (final e in probe.events) (e.original!.runtimeType, e.buttons)],
          [
            (PointerDownEvent, kPrimaryButton),
            (PointerMoveEvent, kPrimaryButton),
            (PointerUpEvent, 0),
            (PointerDownEvent, kPrimaryButton),
            (PointerCancelEvent, 0),
          ],
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('a native cancel lets go without pressing', (tester) async {
      final native = _Native(tester)..install();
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
        final native = _Native(tester)..install();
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
        final native = _Native(tester)..install();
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
      final native = _Native(tester)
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

    testWidgets(
      'macOS: a real click on an interactive pane reaches the control',
      (tester) async {
        final native = _Native(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(38, 30), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(probe.presses, 1);
        expect(native.setPanes, hasLength(1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'macOS: a native click presses, native hover holds across frames',
      (tester) async {
        final native = _Native(tester)..install();
        final probe = _Probe();
        await tester.pumpWidget(_app(probe));
        await tester.pumpAndSettle();
        await native.pointer('hover', 0, 30, 30);
        await tester.pump();
        expect(probe.hovered, isTrue);
        // The mouse tracker re-hit-tests every device after each frame.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(probe.hovered, isTrue);
        await native.pointer('hover', 0, 38, 30);
        await tester.pump(const Duration(milliseconds: 16));
        expect(probe.hovered, isTrue);
        await native.pointer('down', 0, 38, 30);
        await tester.pump();
        expect(probe.pressed, isTrue);
        await native.pointer('up', 0, 38, 30);
        await tester.pumpAndSettle();
        expect(probe.presses, 1);
        expect(probe.hovered, isTrue);
        await native.pointer('exit', 0, 70, 30);
        await tester.pumpAndSettle();
        expect(probe.hovered, isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  group('re-floor', () {
    testWidgets(
      "glass: the pane's subtree reads the web glass block's tokens",
      (tester) async {
        _Native(tester).install();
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
        // The bar's ground is the page tone: the mixes from tokens_test.
        expect(p.accentQuiet.toARGB32(), 0xFF2C3849);
        expect(p.accentLine.toARGB32(), 0xFF3B5C77);
        expect(p.iconDim, 0.9);
        expect(p.tintGround, m.bg);
        // Untouched tokens stay.
        expect(p.text, m.text);
        expect(p.text2, m.text2);
        expect(p.accent, m.accent);
        // Material's own reads follow: onSurfaceVariant, error, the small
        // text and icon tiers.
        expect(theme.colorScheme.onSurfaceVariant, m.glassDim);
        expect(theme.colorScheme.error, m.glassDanger);
        expect(theme.colorScheme.primaryContainer.toARGB32(), 0xFF2C3849);
        expect(theme.textTheme.bodySmall!.color, m.glassDim);
        expect(theme.iconTheme.color, m.glassDim);
        expect(theme.inputDecorationTheme.hintStyle!.color, m.glassDim);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'tonal: each pane paints its opaque surface and re-floors nothing',
      (tester) async {
        _Native(tester).install();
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
        _Native(tester).install();
        await tester.pumpWidget(_app(_Probe()));
        await tester.pumpAndSettle();
        BoxDecoration decoration(Finder pane) =>
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: pane,
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        final panes = find.byType(CloudyGlassPane);
        final glass = platform == TargetPlatform.iOS;
        expect(decoration(panes.first).boxShadow, isNull);
        expect(
          decoration(panes.last).boxShadow,
          glass ? isNull : cloudyMocha.elevFloat,
        );
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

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

  testWidgets('a pane list native refuses is reported, naming the step', (
    tester,
  ) async {
    _Native(tester)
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
      final native = _Native(tester)..install();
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

  test('the glass core is not public: nothing exports it', () {
    final exports = File('lib/cloudy_xui.dart').readAsStringSync();
    expect(exports, isNot(contains('glass')));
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
