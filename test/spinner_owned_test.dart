// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A labelled CloudySpinner shown as an announcement owner's region arrives (a
// data table's failure, a page notice) keeps its label but drops its live
// region, drawn and native alike, so that arrival is one post; one shown
// later posts its own label, and outside an owner it announces as before
// (test/spinner_test.dart, test/native_semantics_test.dart).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: Center(child: child)),
);

const Widget _owned = CloudyAnnouncementOwner(
  child: CloudySpinner(semanticLabel: 'Retrying'),
);

/// The probe's reply on an iOS 27 simulator, as
/// test/native_semantics_test.dart gives it.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
    'spinner': {'width': 20.0, 'height': 20.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

void _expectLabelledNotLive() {
  final nodes = find.semantics.byLabel('Retrying').evaluate().toList();
  expect(nodes, hasLength(1));
  expect(find.semantics.byFlag(SemanticsFlag.isLiveRegion).evaluate(), isEmpty);
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the drawn ring under an owner reads its label, not live', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_owned));
    _expectLabelledNotLive();
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets("Apple's spinner under an owner reads its label, not live", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final native = GlassNative(tester)
      ..support = Map.of(_measured)
      ..install();
    await tester.pumpWidget(_app(_owned));
    await tester.pump(const Duration(milliseconds: 600));
    // Apple's spinner, not the drawn ring, is what stands here.
    expect(native.barCreated['cloudy_xui/control'], hasLength(1));
    _expectLabelledNotLive();
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  // The owner's region arrives with what it holds; a spinner arriving in a
  // later frame posts its own label.
  for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
    testWidgets('a spinner swapped in under a standing owner posts its label, '
        '${platform.name}', (tester) async {
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      Widget owned(Widget child) =>
          _app(CloudyAnnouncementOwner(child: Center(child: child)));
      await tester.pumpWidget(owned(const SizedBox.shrink()));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(
        owned(const CloudySpinner(semanticLabel: 'Retrying')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      // Apple's spinner, not the drawn ring, on iOS.
      expect(
        native.barCreated['cloudy_xui/control'] ?? const [],
        hasLength(platform == TargetPlatform.iOS ? 1 : 0),
      );
      expect(
        find.semantics
            .byFlag(SemanticsFlag.isLiveRegion)
            .evaluate()
            .map((n) => n.label),
        ['Retrying'],
      );
      handle.dispose();
    }, variant: TargetPlatformVariant.only(platform));
  }
}
