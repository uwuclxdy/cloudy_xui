// The iOS 26+ native control host beyond its channel protocol: the size
// Apple's control reports, an app refusing a change, one screen-reader
// element per control, the keyboard reaching the native control, one haptic
// per flip, and the probe's gate.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';

const _control = 'cloudy_xui/control';

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));

final TargetPlatformVariant _iOS = TargetPlatformVariant.only(
  TargetPlatform.iOS,
);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

/// The probe's reply on an iOS that measured each kind at launch.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
  },
};

/// Native view [id] reporting its control's size.
Future<void> _size(GlassNative native, int id, double? width, double height) =>
    native.tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      '$_control/$id',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('size', {'width': width, 'height': height}),
      ),
      (_) {},
    );

/// The ids of the native control views created so far, oldest first.
List<int> _ids(GlassNative native) => [
  for (final call in native.viewCalls)
    if (call.method == 'create' &&
        (call.arguments as Map<Object?, Object?>)['viewType'] == _control)
      (call.arguments as Map<Object?, Object?>)['id']! as int,
];

/// The first frame of a screen whose controls mount after the app's first
/// frame went out, the probe already answered (a scaffold or a bar starts it
/// at launch).
Future<void> _later(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(_app(const Text('home')));
  final support = CloudyGlassSupport.instance;
  await tester.pumpAndSettle();
  expect(support.available, isTrue);
  await tester.pumpWidget(_app(screen));
}

/// A launch screen holding a toggle and a slider.
Widget _both() => _app(
  Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi'),
      SizedBox(width: 300, child: CloudySlider(value: 30, onChanged: (_) {})),
    ],
  ),
);

int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

/// Every semantics node in the tree. A platform view's node carries no
/// flag, so the simulated traversal skips it.
List<SemanticsNode> _walk(WidgetTester tester) {
  var root = tester.getSemantics(find.byType(Center));
  for (var up = root.parent; up != null; up = up.parent) {
    root = up;
  }
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return nodes;
}

/// A toggle whose app keeps whatever the user picks.
class _Owned extends StatefulWidget {
  /// Constructs the owning app.
  // ignore: unnecessary_type_name_in_constructor
  const _Owned({required this.heard});

  final List<bool> heard;

  @override
  State<_Owned> createState() => _OwnedState();
}

class _OwnedState extends State<_Owned> {
  bool _on = true;

  @override
  Widget build(BuildContext context) => CloudyToggle(
    value: _on,
    label: 'Wi-Fi',
    onChanged: (v) {
      widget.heard.add(v);
      setState(() => _on = v);
    },
  );
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('size', () {
    testWidgets("the switch takes the size Apple's control reports", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      await native.barEvent(_control, 'size', {'width': 63.0, 'height': 28.0});
      await tester.pump();
      expect(tester.getSize(find.byType(UiKitView)), const Size(63, 28));
      // A changed report re-sizes the live view.
      await native.barEvent(_control, 'size', {'width': 51.0, 'height': 31.0});
      await tester.pump();
      expect(tester.getSize(find.byType(UiKitView)), const Size(51, 31));
      expect(_created(native), 1);
    }, variant: _iOS);

    testWidgets('a later switch lays out at the reported size from its first '
        'frame', (tester) async {
      final native = GlassNative(tester)..install();
      Widget toggles(int count) => _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              CloudyToggle(
                value: true,
                onChanged: (_) {},
                semanticLabel: 'Wi-Fi $i',
              ),
          ],
        ),
      );
      await tester.pumpWidget(toggles(1));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 63.0, 'height': 28.0});
      await tester.pump();
      await tester.pumpWidget(toggles(2));
      expect(tester.getSize(find.byType(UiKitView).at(1)), const Size(63, 28));
    }, variant: _iOS);

    testWidgets("the first switch after launch lays out at Apple's size on its "
        'first frame', (tester) async {
      GlassNative(tester)
        ..support = _measured
        ..install();
      await _later(
        tester,
        CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
      );
      expect(tester.getSize(find.byType(UiKitView)), const Size(63, 28));
    }, variant: _iOS);

    testWidgets("the first slider after launch lays out at Apple's height on "
        'its first frame, as wide as its slot', (tester) async {
      GlassNative(tester)
        ..support = _measured
        ..install();
      await _later(
        tester,
        SizedBox(width: 300, child: CloudySlider(value: 30, onChanged: (_) {})),
      );
      expect(tester.getSize(find.byType(UiKitView)), const Size(300, 34));
    }, variant: _iOS);

    testWidgets('the labelled native toggle keeps the 44px row floor', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: heard.add, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 63.0, 'height': 28.0});
      await tester.pump();
      expect(tester.getSize(find.byType(CloudyToggle)).height, 44);
      expect(tester.getSize(find.byType(UiKitView)), const Size(63, 28));
      // Inside the floor, just above the label's own box.
      final label = tester.getRect(find.text('Wi-Fi'));
      await tester.tapAt(Offset(label.center.dx, label.top - 2));
      await tester.pump();
      expect(heard, [false]);
    }, variant: _iOS);

    testWidgets("the slider fills its width at Apple's reported height", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: CloudySlider(value: 30, onChanged: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      await native.barEvent(_control, 'size', {'width': null, 'height': 34.0});
      await tester.pump();
      expect(tester.getSize(find.byType(UiKitView)), const Size(300, 34));
    }, variant: _iOS);
  });

  group('state', () {
    testWidgets('an app refusing the flip snaps the native switch back', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pumpAndSettle();
      expect(native.barUpdates[_control], isNotNull);
      expect(native.bar(_control), containsPair('value', true));
    }, variant: _iOS);

    // An app callback that throws is the app's error, never a malformed
    // report: native reads no reply, so it is reported once, as a gesture
    // recognizer reports a throwing onTap, native gets a success reply, and
    // the control still snaps back to the value the app holds.
    testWidgets('a flip whose onChanged throws is reported once, naming the '
        'event, and the native switch snaps back', (tester) async {
      final native = GlassNative(tester)..install();
      final error = StateError('flip failed');
      await tester.pumpWidget(
        _app(
          CloudyToggle(
            value: true,
            onChanged: (_) => throw error,
            label: 'Wi-Fi',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      final reply = await native.barEvent(_control, 'changed', {
        'value': false,
      });
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.exception, same(error));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while handling the native switch's changed event",
      );
      expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
      expect(native.bar(_control), containsPair('value', true));
    }, variant: _iOS);

    testWidgets('a press whose onPressed throws is reported once, naming the '
        'event', (tester) async {
      final native = GlassNative(tester)..install();
      final error = StateError('press failed');
      await tester.pumpWidget(
        _app(CloudyButton(label: 'Save', onPressed: () => throw error)),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      final reply = await native.barEvent(_control, 'pressed');
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.exception, same(error));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while handling the native button's pressed event",
      );
      expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
    }, variant: _iOS);

    testWidgets('an update native refuses is reported once, naming the '
        'control', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final refusal = PlatformException(
        code: 'refused',
        message: 'no such view',
      );
      native.updateError = refusal;
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      // The app refuses the flip, so the host sends native its value back.
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(native.barUpdates[_control], hasLength(1));
      expect(reported, hasLength(1));
      // The refusal crosses the codec, so Dart reads an equal copy.
      expect(
        reported.single.exception,
        isA<PlatformException>()
            .having((e) => e.code, 'code', refusal.code)
            .having((e) => e.message, 'message', refusal.message),
      );
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        'while updating the native switch',
      );
    }, variant: _iOS);

    testWidgets('an app keeping the flip sends native nothing back', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(_app(_Owned(heard: heard)));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pumpAndSettle();
      expect(heard, [false]);
      expect(native.barUpdates[_control], isNull);
    }, variant: _iOS);

    testWidgets('the slider snaps to the value the app rebuilds with', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      var value = 30.0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _app(
            SizedBox(
              width: 300,
              child: CloudySlider(
                value: value,
                // The app keeps whole numbers only.
                onChanged: (v) => setState(() => value = v.roundToDouble()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      await native.barEvent(_control, 'changed', {'value': 41.6});
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('value', 42.0));
    }, variant: _iOS);
  });

  group('crossing messages', () {
    testWidgets(
      "a change crossing an update in flight leaves native on the app's value",
      (tester) async {
        final native = GlassNative(tester)..install();
        var value = 30.0;
        late StateSetter rebuild;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return _app(
                SizedBox(
                  width: 300,
                  child: CloudySlider(
                    value: value,
                    onChanged: (v) => setState(() => value = v),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(_created(native), 1);
        // The app moves the slider; native holds its reply to that update
        // while the user's drag reports a value of its own.
        final gate = native.updateGate = Completer<void>();
        rebuild(() => value = 70);
        await tester.pump();
        expect(native.bar(_control), containsPair('value', 70.0));
        await native.barEvent(_control, 'changed', {'value': 41.5});
        await tester.pump();
        native.updateGate = null;
        gate.complete();
        await tester.pumpAndSettle();
        expect(value, 41.5);
        expect(native.bar(_control), containsPair('value', 41.5));
      },
      variant: _iOS,
    );
  });

  group('malformed reports', () {
    testWidgets('a NaN change is reported, never heard', (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <double>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: CloudySlider(value: 30, onChanged: heard.add),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      final before = native.barUpdates[_control]?.length ?? 0;
      await native.barEvent(_control, 'changed', {'value': double.nan});
      await tester.pump();
      FlutterError.onError = previous;
      expect(heard, isEmpty);
      expect(reported, hasLength(1));
      expect(reported.single.library, 'cloudy_xui');
      // The refused report sends native back to the app's value.
      expect(native.barUpdates[_control], hasLength(before + 1));
      expect(native.bar(_control)['value'], 30.0);
      expect(
        reported.single.context.toString(),
        "while reading the native slider's changed report {\"value\": NaN}",
      );
    }, variant: _iOS);

    testWidgets("a report's text is quoted in the error, never spliced in", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: heard.add, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      final before = native.barUpdates[_control]?.length ?? 0;
      await native.barEvent(_control, 'changed', {
        'value': 'on, "enabled": true',
        'at': [1, 'x'],
      });
      await tester.pump();
      FlutterError.onError = previous;
      expect(heard, isEmpty);
      expect(reported, hasLength(1));
      // The refused report sends native back to the app's value.
      expect(native.barUpdates[_control], hasLength(before + 1));
      expect(native.bar(_control)['value'], isTrue);
      expect(
        reported.single.context.toString(),
        "while reading the native switch's changed report "
        r'{"value": "on, \"enabled\": true", "at": [1, "x"]}',
      );
    }, variant: _iOS);
  });

  group('the first frame', () {
    testWidgets('waits until every kind on the launch screen reported', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(_both());
      await tester.pump();
      final ids = _ids(native);
      expect(ids, hasLength(2));
      expect(tester.binding.sendFramesToEngine, isFalse);
      await _size(native, ids[0], 63, 28);
      await tester.pump();
      expect(tester.binding.sendFramesToEngine, isFalse);
      await _size(native, ids[1], null, 34);
      await tester.pump();
      expect(tester.binding.sendFramesToEngine, isTrue);
    }, variant: _iOS);

    testWidgets('a control that never reports shows the app after 500 ms', (
      tester,
    ) async {
      GlassNative(tester).install();
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(_both());
      await tester.pump();
      expect(tester.binding.sendFramesToEngine, isFalse);
      await tester.pump(const Duration(milliseconds: 499));
      expect(tester.binding.sendFramesToEngine, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.binding.sendFramesToEngine, isTrue);
    }, variant: _iOS);

    testWidgets('kinds native measured at launch never hold it', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = _measured
        ..install();
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(_both());
      await tester.pump();
      expect(_ids(native), hasLength(2));
      expect(tester.binding.sendFramesToEngine, isTrue);
      expect(tester.getSize(find.byType(UiKitView).first), const Size(63, 28));
    }, variant: _iOS);
  });

  group('one screen-reader element per control', () {
    testWidgets("the toggle's node is its own Flutter one over Apple's switch, "
        "UIKit's element hidden", (tester) async {
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      // A zero-size view is no screen-reader element: the control's report
      // sizes it.
      await native.barEvent(_control, 'size', {'width': 51.0, 'height': 31.0});
      await tester.pump();
      final nodes = _walk(tester);
      final toggles = nodes.where(
        (n) =>
            n.label.contains('Wi-Fi') ||
            n.getSemanticsData().flagsCollection.isToggled != Tristate.none,
      );
      expect(toggles, hasLength(1), reason: 'one node reads the switch');
      expect(toggles.single.label, 'Wi-Fi');
      expect(
        toggles.single.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );
      expect(
        nodes.where((n) => n.platformViewId != null),
        isEmpty,
        reason: "the view gives no node: UIKit's element is hidden",
      );
      expect(
        native.barCreated[_control]!.single,
        containsPair('accessibilityHidden', true),
        reason: "UIKit's own element is no second stop",
      );
      handle.dispose();
    }, variant: _iOS);

    testWidgets("the slider is one Flutter node over Apple's, UIKit's element "
        'hidden', (tester) async {
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: CloudySlider(value: 30, onChanged: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      await native.barEvent(_control, 'size', {'width': null, 'height': 34.0});
      await tester.pump();
      final nodes = _walk(tester);
      expect(nodes.where((n) => n.platformViewId != null), isEmpty);
      expect(
        nodes.where((n) => n.getSemanticsData().flagsCollection.isSlider),
        hasLength(1),
      );
      expect(
        native.barCreated[_control]!.single,
        containsPair('accessibilityHidden', true),
      );
      handle.dispose();
    }, variant: _iOS);

    testWidgets("the setting row stays one switch element over Apple's", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 480,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Notifications',
                  value: true,
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      // Sized, Apple's switch would be a screen-reader element of its own if
      // the row let its node through.
      await native.barEvent(_control, 'size', {'width': 63.0, 'height': 28.0});
      await tester.pump();
      expect(tester.getSize(find.byType(UiKitView)), const Size(63, 28));
      final nodes = _walk(tester);
      expect(nodes.where((n) => n.platformViewId != null), isEmpty);
      final row = nodes.where((n) => n.label.contains('Notifications'));
      expect(row, hasLength(1));
      expect(
        row.single.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );
      handle.dispose();
    }, variant: _iOS);
  });

  group('keyboard', () {
    testWidgets('Tab reaches the native toggle in order; Space flips it', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      final before = FocusNode();
      final toggle = FocusNode();
      addTearDown(before.dispose);
      addTearDown(toggle.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(
                focusNode: before,
                child: const SizedBox(width: 10, height: 10),
              ),
              CloudyToggle(
                value: true,
                onChanged: heard.add,
                label: 'Wi-Fi',
                focusNode: toggle,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(toggle.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(heard, [false]);
    }, variant: _iOS);

    testWidgets('one Tab stop per native control, as the drawn ones', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final nodes = [for (var i = 0; i < 4; i++) FocusNode()];
      for (final node in nodes) {
        addTearDown(node.dispose);
      }
      Widget stop(FocusNode node) =>
          Focus(focusNode: node, child: const SizedBox(width: 10, height: 10));
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              stop(nodes[0]),
              CloudyToggle(
                value: true,
                onChanged: (_) {},
                label: 'Wi-Fi',
                focusNode: nodes[1],
              ),
              SizedBox(
                width: 300,
                child: CloudySlider(
                  value: 30,
                  onChanged: (_) {},
                  focusNode: nodes[2],
                ),
              ),
              stop(nodes[3]),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 2);
      nodes[0].requestFocus();
      await tester.pump();
      for (final next in nodes.skip(1)) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus,
          next,
          reason: 'stop ${nodes.indexOf(next)}',
        );
      }
    }, variant: _iOS);

    testWidgets("a touch on Apple's slider focuses it, as the drawn one", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <double>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: CloudySlider(
              value: 30,
              onChanged: heard.add,
              focusNode: node,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': null, 'height': 34.0});
      await tester.pump();
      final touch = await tester.startGesture(
        tester.getCenter(find.byType(UiKitView)),
      );
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await touch.up();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(heard, [31.0]);
    }, variant: _iOS);

    testWidgets("the arrows step Apple's slider through onChanged", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <double>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: CloudySlider(
              value: 30,
              onChanged: heard.add,
              focusNode: node,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(heard, [31.0, 20.0, 100.0]);
    }, variant: _iOS);
  });

  group('haptics', () {
    testWidgets("a flip on Apple's switch plays no Dart tick: Apple plays its "
        'own', (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: heard.add, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      final played = recordHaptics(tester);
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pump();
      expect(heard, [false]);
      expect(played, isEmpty);
    }, variant: _iOS);

    testWidgets('a keyboard flip of the native toggle ticks once', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          CloudyToggle(
            value: true,
            onChanged: heard.add,
            label: 'Wi-Fi',
            focusNode: node,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final played = recordHaptics(tester);
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(heard, [false]);
      expect(played, [tick]);
    }, variant: _iOS);

    testWidgets("a tap on the native toggle's label flips it, one tick", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: heard.add, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final played = recordHaptics(tester);
      await tester.tap(find.text('Wi-Fi'));
      await tester.pump();
      expect(heard, [false]);
      expect(played, [tick]);
    }, variant: _iOS);

    testWidgets('a tap on a native setting row ticks once', (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 480,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Notifications',
                  value: true,
                  onChanged: heard.add,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final played = recordHaptics(tester);
      await tester.tap(find.byType(UiKitView));
      await tester.pump();
      expect(heard, [false]);
      expect(played, [tick]);
    }, variant: _iOS);
  });

  group('gate', () {
    testWidgets("ours until the probe answers, then Apple's", (tester) async {
      final gate = Completer<void>();
      final native = GlassNative(tester)
        ..supportGate = gate
        ..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pump();
      expect(_track, findsOneWidget);
      expect(_created(native), 0);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_track, findsNothing);
      expect(_created(native), 1);
    }, variant: _iOS);

    testWidgets('a probe that fails keeps ours', (tester) async {
      final native = GlassNative(tester)
        ..support = {'unexpected': true}
        ..install();
      await tester.pumpWidget(
        _app(CloudyToggle(value: true, onChanged: (_) {}, label: 'Wi-Fi')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isFormatException);
      expect(_track, findsOneWidget);
      expect(_created(native), 0);
    }, variant: _iOS);
  });
}
