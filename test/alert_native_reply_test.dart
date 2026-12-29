// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: a null reply from Apple's alert resolves null with no
// error; a probe reset while the call waits still decides on the live answer;
// an empty action list or a second cancel fails in every build mode, as
// native refuses both; Apple's alert takes the light theme's deeper sapphire
// in both themes.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const List<CloudyAlertAction<String>> _actions = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({TargetPlatform.android});

Future<BuildContext> _mount(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
}) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  return context;
}

Iterable<MethodCall> _calls(GlassNative native, String method) =>
    native.supportCalls.where((c) => c.method == method);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a null reply resolves null and reports nothing', (tester) async {
    final native = GlassNative(tester)..install();
    final reply = native.alertReply = Completer<Object?>();
    final context = await _mount(tester);
    final results = <String?>[];
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        actions: _actions,
      ).then(results.add),
    );
    await tester.pumpAndSettle();
    expect(_calls(native, 'presentAlert'), hasLength(1));
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    reply.complete();
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(results, [null]);
    expect(reported, isEmpty);
  }, variant: _iOS);

  testWidgets(
    "a probe reset while the call waits still presents Apple's alert",
    (tester) async {
      final gate = Completer<void>();
      final native = GlassNative(tester)
        ..supportGate = gate
        ..alertReply = Completer<Object?>()
        ..install();
      final context = await _mount(tester);
      unawaited(
        showCloudyAlert<String>(
          context: context,
          title: 'Delete project?',
          actions: _actions,
        ),
      );
      await tester.pump();
      await CloudyGlassSupport.debugReset();
      gate.complete();
      await tester.pumpAndSettle();
      expect(_calls(native, 'presentAlert'), hasLength(1));
      expect(find.byKey(const ValueKey('cloudyModalPanel')), findsNothing);
      native.alertReply!.complete(0);
      await tester.pumpAndSettle();
    },
    variant: _iOS,
  );

  testWidgets('no action fails in every build mode', (tester) async {
    final context = await _mount(tester);
    await expectLater(
      () => showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        actions: const [],
      ),
      throwsArgumentError,
    );
  }, variant: _drawn);

  testWidgets('a second cancel fails in every build mode', (tester) async {
    final context = await _mount(tester);
    await expectLater(
      () => showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        actions: const [
          CloudyAlertAction(
            label: 'Cancel',
            value: 'cancel',
            role: CloudyAlertRole.cancel,
          ),
          CloudyAlertAction(
            label: 'Back',
            value: 'back',
            role: CloudyAlertRole.cancel,
          ),
        ],
      ),
      throwsArgumentError,
    );
  }, variant: _drawn);

  // Apple's iOS 27 alert paints the tint as the preferred action's fill under
  // its own white title: the light theme's deeper sapphire in both themes,
  // the native fill button's rule.
  for (final brightness in Brightness.values) {
    testWidgets("Apple's alert tints the light theme's deeper sapphire "
        '(${brightness.name})', (tester) async {
      final native = GlassNative(tester)
        ..alertReply = Completer<Object?>()
        ..install();
      final context = await _mount(tester, brightness: brightness);
      unawaited(
        showCloudyAlert<String>(
          context: context,
          title: 'Delete project?',
          actions: _actions,
        ),
      );
      await tester.pumpAndSettle();
      final args =
          _calls(native, 'presentAlert').single.arguments
              as Map<Object?, Object?>;
      expect(args['tint'], 0xFF004192);
      native.alertReply!.complete(0);
      await tester.pumpAndSettle();
    }, variant: _iOS);
  }
}
