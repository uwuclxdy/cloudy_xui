// A labelled CloudySpinner under an announcement owner (a data table's
// failure) keeps its label but drops its live region, drawn and native
// alike, so the owner's region is the one a reader hears; outside an owner it
// announces as before (test/spinner_test.dart, test/native_semantics_test.dart).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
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
      // The probe's reply on an iOS 27 simulator, as
      // test/native_semantics_test.dart gives it.
      ..support = {
        'available': true,
        'reduceTransparency': false,
        'controls': {
          'switch': {'width': 63.0, 'height': 28.0},
          'slider': {'width': null, 'height': 34.0},
          'spinner': {'width': 20.0, 'height': 20.0},
          'progress': {'width': null, 'height': 4.0},
        },
      }
      ..install();
    await tester.pumpWidget(_app(_owned));
    await tester.pump(const Duration(milliseconds: 600));
    // Apple's spinner, not the drawn ring, is what stands here.
    expect(native.barCreated['cloudy_xui/control'], hasLength(1));
    _expectLabelledNotLive();
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
