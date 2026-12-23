// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A glass probe answering after a test replaced the support state
// (debugOverride, debugReset) lands nowhere: it reports nothing and wires no
// handler or Reduce Transparency subscription for the state it was sent for.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final (name, fail) in <(String, void Function(Completer<void>))>[
    ('a malformed reply', (gate) => gate.complete()),
    (
      'a native error',
      (gate) => gate.completeError(PlatformException(code: 'gone')),
    ),
  ]) {
    testWidgets('$name after debugOverride reports nothing', (tester) async {
      final gate = Completer<void>();
      GlassNative(tester)
        ..support = {'available': 'yes'}
        ..supportGate = gate
        ..install();
      CloudyGlassSupport.instance.addListener(() {});
      CloudyGlassSupport.debugOverride(available: true);
      fail(gate);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(CloudyGlassSupport.instance.value, isTrue);
    }, variant: _iOS);
  }

  for (final (name, replace) in <(String, Future<void> Function())>[
    (
      'debugOverride',
      () async => CloudyGlassSupport.debugOverride(available: false),
    ),
    ('debugReset', CloudyGlassSupport.debugReset),
  ]) {
    testWidgets('a probe answering after $name wires nothing', (tester) async {
      final gate = Completer<void>();
      final native = GlassNative(tester)
        ..supportGate = gate
        ..install();
      CloudyGlassSupport.instance.addListener(() {});
      await replace();
      gate.complete();
      await tester.pump();
      expect(native.supportCalls, hasLength(1));
      expect(native.transparency, isNull);
    }, variant: _iOS);
  }
}
