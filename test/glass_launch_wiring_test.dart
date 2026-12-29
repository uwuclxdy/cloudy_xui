// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The launch probe's two legs: before main it goes to the engine itself and
// its answer waits for the binding to wire native's flag and metrics; with a
// binding it wires at the answer, so a glass host pushed later builds on the
// fresh flag from its first build.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'Reduce Transparency turned on after the answer reaches a glass host '
    'pushed later before its first build',
    (tester) async {
      GlassNative(tester).install();
      // Native's stream: the current flag on listen, then each change.
      var reduce = false;
      MockStreamHandlerEventSink? sink;
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('cloudy_xui/reduce_transparency'),
        MockStreamHandler.inline(
          onListen: (_, events) {
            sink = events..success(reduce);
          },
          onCancel: (_) => sink = null,
        ),
      );
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(_app(const Text('splash')));
      await tester.pumpAndSettle();
      reduce = true;
      sink?.success(true);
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
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isFalse));
    },
    variant: _iOS,
  );

  testWidgets(
    'a glass host pushed after the probe answered builds on glass from its '
    'first build',
    (tester) async {
      GlassNative(tester).install();
      CloudyXuiPlugin.registerWith();
      await tester.pumpWidget(_app(const Text('splash')));
      await tester.pumpAndSettle();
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
      final firstViews = glassViews.evaluate().length;
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect(firstViews, 1);
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isTrue));
    },
    variant: _iOS,
  );

  group('before main', () {
    const codec = StandardMethodCodec();
    late List<
      ({String name, ByteData? data, ui.PlatformMessageResponseCallback? reply})
    >
    sent;

    setUp(() {
      sent = [];
      debugCloudyGlassBinding = () => false;
      debugCloudyEngineSend = (name, data, reply) =>
          sent.add((name: name, data: data, reply: reply));
    });
    tearDown(() {
      debugCloudyGlassBinding = null;
      debugCloudyEngineSend = null;
    });

    ByteData glass() => codec.encodeSuccessEnvelope({
      'available': true,
      'reduceTransparency': false,
      'metrics': {
        'button': cloudyMeasuredButtonMetrics,
        'segmented': cloudyMeasuredSegmentedMetrics,
        'select': cloudyMeasuredSelectMetrics,
      },
    });

    testWidgets('the probe goes to the engine as glassSupport on cloudy_xui', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      CloudyXuiPlugin.registerWith();
      expect(sent.map((s) => s.name), ['cloudy_xui']);
      final call = codec.decodeMethodCall(sent.single.data);
      expect((call.method, call.arguments), ('glassSupport', null));
      expect(native.supportCalls, isEmpty);
      sent.single.reply!(glass());
      await tester.pump();
      // Answered ahead of the binding: glass, its flag still to come.
      expect(
        (
          CloudyGlassSupport.instance.available,
          CloudyGlassSupport.instance.value,
        ),
        (true, false),
      );
    }, variant: _iOS);

    for (final (name, reply, error)
        in <(String, ByteData?, TypeMatcher<Object>)>[
          ('no reply', null, isA<MissingPluginException>()),
          (
            'an error envelope',
            codec.encodeErrorEnvelope(code: 'gone', message: 'no glass'),
            isA<PlatformException>().having((e) => e.code, 'code', 'gone'),
          ),
        ]) {
      testWidgets('$name from the engine reports, and the glass stays off', (
        tester,
      ) async {
        GlassNative(tester).install();
        CloudyXuiPlugin.registerWith();
        sent.single.reply!(reply);
        await tester.pump();
        expect(tester.takeException(), error);
        expect(CloudyGlassSupport.instance.value, isFalse);
      }, variant: _iOS);
    }

    testWidgets(
      'an answer before the binding wires native on the first listener',
      (tester) async {
        final native = GlassNative(tester)..install();
        CloudyXuiPlugin.registerWith();
        sent.single.reply!(glass());
        await tester.pump();
        final beforeListener = native.transparency;
        debugCloudyGlassBinding = null;
        CloudyGlassSupport.instance.addListener(() {});
        await tester.pump();
        expect(beforeListener, isNull);
        expect(native.transparency, isNotNull);
      },
      variant: _iOS,
    );

    testWidgets(
      'with Reduce Transparency off, a first-screen glass host sends glass on '
      'the first frame after an answer ahead of the binding',
      (tester) async {
        GlassNative(tester).install();
        // Native's stream: the current flag, off, on listen.
        tester.binding.defaultBinaryMessenger.setMockStreamHandler(
          const EventChannel('cloudy_xui/reduce_transparency'),
          MockStreamHandler.inline(
            onListen: (_, events) => events.success(false),
          ),
        );
        CloudyXuiPlugin.registerWith();
        sent.single.reply!(glass());
        await tester.idle();
        debugCloudyGlassBinding = null;
        final frames = <({bool sent, int glass})>[];
        void record(Duration _) {
          frames.add((
            sent: tester.binding.sendFramesToEngine,
            glass: glassViews.evaluate().length,
          ));
          if (frames.length < 20) tester.binding.addPostFrameCallback(record);
        }

        tester.binding.addPostFrameCallback(record);
        await tester.pumpWidget(
          _app(
            const SizedBox(
              width: 200,
              height: 60,
              child: CloudyGlassHost(child: SizedBox.expand()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final shown = [...frames];
        await tester.pumpWidget(const SizedBox());
        expect(shown.first.sent, isFalse);
        expect(shown.any((f) => f.sent), isTrue);
        expect(shown.firstWhere((f) => f.sent).glass, 1);
      },
      variant: _iOS,
    );
  });
}
