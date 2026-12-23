// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The glass probe starts with the app: Flutter's plugin registrant calls
// CloudyXuiPlugin.registerWith before main on iOS, so a native control on a
// screen pushed after a plain first screen is Apple's from its first frame.
import 'dart:async';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

const ValueKey<String> _button = ValueKey('button');

Widget _saveButton() =>
    CloudyButton(key: _button, label: 'Save', onPressed: () {});

int _controlViews() => find
    .byWidgetPredicate(
      (w) => w is UiKitView && w.viewType == 'cloudy_xui/control',
    )
    .evaluate()
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlassBinding = null;
    debugCloudyEngineSend = null;
    await CloudyGlassSupport.debugReset();
  });

  testWidgets('registerWith sends the probe before any widget mounts', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    CloudyXuiPlugin.registerWith();
    await tester.pump();
    expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
  }, variant: _iOS);

  testWidgets(
    'a button pushed after a plain first screen is native from its first '
    'frame',
    (tester) async {
      final native = GlassNative(tester)..install();
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(_app(const Text('splash')));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_app(_saveButton()));
      final first = (
        views: _controlViews(),
        size: tester.getSize(find.byKey(_button)),
      );
      await tester.pumpAndSettle();
      final settled = (
        views: _controlViews(),
        size: tester.getSize(find.byKey(_button)),
      );

      expect(settled.views, 1);
      expect(first, settled);
      expect(native.supportCalls, hasLength(1));
    },
    variant: _iOS,
  );

  testWidgets('a plain first screen is not held while the probe is pending', (
    tester,
  ) async {
    final gate = Completer<void>();
    GlassNative(tester)
      ..supportGate = gate
      ..install();
    CloudyXuiPlugin.registerWith();
    await tester.pumpWidget(_app(const Text('splash')));
    expect(tester.binding.sendFramesToEngine, isTrue);
    gate.complete();
    await tester.pumpAndSettle();
  }, variant: _iOS);

  testWidgets(
    'a native control on the first screen still holds the first frame until '
    'the probe answers',
    (tester) async {
      final gate = Completer<void>();
      GlassNative(tester)
        ..supportGate = gate
        ..install();
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(_app(_saveButton()));
      expect(tester.binding.sendFramesToEngine, isFalse);
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.binding.sendFramesToEngine, isTrue);
      expect(_controlViews(), 1);
    },
    variant: _iOS,
  );

  for (final (name, page) in <(String, Widget)>[
    (
      'a top bar',
      const CloudyScaffold(
        topBar: CloudyTopBar(title: 'Library'),
        body: SizedBox.expand(),
      ),
    ),
    (
      'a tab bar',
      CloudyScaffold(
        tabBar: CloudyTabBar(
          items: const [
            CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
            CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
          ],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
        body: const SizedBox.expand(),
      ),
    ),
  ]) {
    testWidgets('$name on the first screen holds the first frame', (
      tester,
    ) async {
      final gate = Completer<void>();
      GlassNative(tester)
        ..supportGate = gate
        ..install();
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(
        MaterialApp(theme: buildCloudyTheme(), home: page),
      );
      final held = tester.binding.sendFramesToEngine;
      gate.complete();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      expect(held, isFalse);
    }, variant: _iOS);
  }

  testWidgets(
    'a glass host mounted after Reduce Transparency turned on never builds '
    'on glass',
    (tester) async {
      final native = GlassNative(tester)..install();
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(_app(const Text('splash')));
      await tester.pumpAndSettle();
      // The user turns Reduce Transparency on: native's change notification
      // reaches whatever subscription the package holds by now.
      native.transparency!.success(true);
      await tester.pump();
      final seen = <bool>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 200,
            height: 60,
            child: CloudyGlassHost(
              child: Builder(
                builder: (context) {
                  seen.add(CloudyGlassSupport.instance.value);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect(seen.first, isFalse);
    },
    variant: _iOS,
  );

  test(
    'the registrant in a background isolate reports no glass error',
    () async {
      final reported = await Isolate.run(() async {
        final errors = <String>[];
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        FlutterError.onError = (details) =>
            errors.add('${details.exception} | ${details.context}');
        // The app's registrant runs here through
        // BackgroundIsolateBinaryMessenger.ensureInitialized; its iOS branch
        // is this call.
        CloudyXuiPlugin.registerWith();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        return errors;
      });
      expect(reported, isEmpty);
    },
  );

  group('an answer before the binding', () {
    // What native replies on iOS 26+, as an engine envelope.
    ByteData glassReply() => const StandardMethodCodec().encodeSuccessEnvelope({
      'available': true,
      'reduceTransparency': false,
      'metrics': {
        'button': cloudyMeasuredButtonMetrics,
        'segmented': cloudyMeasuredSegmentedMetrics,
        'select': cloudyMeasuredSelectMetrics,
      },
    });

    testWidgets(
      'with the view-focus hook unset, as before main, the probe goes to the '
      'engine',
      (tester) async {
        final native = GlassNative(tester)..install();
        final sent = <String>[];
        debugCloudyEngineSend = (name, data, reply) => sent.add(name);
        // flutter_test's dispatcher installs the hook; before main on a
        // device it is unset.
        final hook = ui.PlatformDispatcher.instance.onViewFocusChange;
        ui.PlatformDispatcher.instance.onViewFocusChange = null;
        try {
          CloudyXuiPlugin.registerWith();
        } finally {
          ui.PlatformDispatcher.instance.onViewFocusChange = hook;
        }
        await tester.pump();
        expect(sent, ['cloudy_xui']);
        expect(native.supportCalls, isEmpty);
      },
      variant: _iOS,
    );

    testWidgets('a listener added before the binding wires nothing', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final replies = <void Function(ByteData?)?>[];
      debugCloudyGlassBinding = () => false;
      debugCloudyEngineSend = (name, data, reply) => replies.add(reply);
      CloudyXuiPlugin.registerWith();
      replies.single!(glassReply());
      await tester.pump();
      CloudyGlassSupport.instance.addListener(() {});
      await tester.pump();
      expect(native.transparency, isNull);
    }, variant: _iOS);

    testWidgets(
      'a glass host after Reduce Transparency turned on never builds on glass',
      (tester) async {
        GlassNative(tester).install();
        // Native's stream sends the current flag on listen.
        var reduce = false;
        tester.binding.defaultBinaryMessenger.setMockStreamHandler(
          const EventChannel('cloudy_xui/reduce_transparency'),
          MockStreamHandler.inline(
            onListen: (_, events) => events.success(reduce),
          ),
        );
        final replies = <void Function(ByteData?)?>[];
        debugCloudyGlassBinding = () => false;
        debugCloudyEngineSend = (name, data, reply) => replies.add(reply);
        CloudyXuiPlugin.registerWith();
        replies.single!(glassReply());
        await tester.pump();
        debugCloudyGlassBinding = null;
        reduce = true;
        final seen = <bool>[];
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 200,
              height: 60,
              child: CloudyGlassHost(
                child: Builder(
                  builder: (context) {
                    seen.add(CloudyGlassSupport.instance.value);
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        expect(seen, everyElement(isFalse));
      },
      variant: _iOS,
    );

    // Native's stream fails or sends no bool while the flag is pending: the
    // flag it would have carried is unknown, so the glass surfaces settle
    // tonal (as the probe's own error path keeps them) and the first frame
    // goes before the cap.
    for (final (name, send, error)
        in <(String, void Function(MockStreamHandlerEventSink), Matcher)>[
          (
            'a stream error',
            (events) => events.error(code: 'gone', message: 'no flag'),
            isA<PlatformException>(),
          ),
          (
            'a malformed flag',
            (events) => events.success('on'),
            isA<FormatException>(),
          ),
        ]) {
      testWidgets(
        '$name while the flag is pending reports, settles tonal and lets the '
        'first frame go',
        (tester) async {
          GlassNative(tester).install();
          tester.binding.defaultBinaryMessenger.setMockStreamHandler(
            const EventChannel('cloudy_xui/reduce_transparency'),
            MockStreamHandler.inline(onListen: (_, events) => send(events)),
          );
          final replies = <void Function(ByteData?)?>[];
          debugCloudyGlassBinding = () => false;
          debugCloudyEngineSend = (name, data, reply) => replies.add(reply);
          CloudyXuiPlugin.registerWith();
          replies.single!(glassReply());
          await tester.idle();
          debugCloudyGlassBinding = null;
          await tester.pumpWidget(
            _app(
              const SizedBox(
                width: 200,
                height: 60,
                child: CloudyGlassHost(child: SizedBox.expand()),
              ),
            ),
          );
          await tester.pump();
          final reported = tester.takeException();
          final sent = tester.binding.sendFramesToEngine;
          final glass = CloudyGlassSupport.instance.value;
          await tester.pumpWidget(const SizedBox());
          expect(reported, error);
          expect(sent, isTrue);
          expect(glass, isFalse);
        },
        variant: _iOS,
      );

      testWidgets('$name after the flag is known reports and keeps glass', (
        tester,
      ) async {
        final native = GlassNative(tester)..install();
        CloudyXuiPlugin.registerWith();
        await tester.pump();
        final before = CloudyGlassSupport.instance.value;
        send(native.transparency!);
        await tester.pump();
        final reported = tester.takeException();
        final after = CloudyGlassSupport.instance.value;
        expect(reported, error);
        expect((before, after), (true, true));
      }, variant: _iOS);
    }
  });
}
