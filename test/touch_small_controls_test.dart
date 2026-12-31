// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small controls on a touch platform: a chip that can go lays out and
// paints at its desktop size on Android and iOS, with no band around it, and a
// finger still reaches it through the touch floor around that box under the
// root router: 48 on Android, 44 on iOS. Inputs and selects draw 36, and
// Apple's own segmented control keeps its size. Every pinned small size is the
// one a desktop platform lays the control out at.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';

const List<TargetPlatform> _desktop = [
  TargetPlatform.macOS,
  TargetPlatform.linux,
  TargetPlatform.windows,
];
const List<TargetPlatform> _touch = [
  TargetPlatform.android,
  TargetPlatform.iOS,
];

Widget _chip({String label = 'degraded', VoidCallback? onRemove}) => CloudyTag(
  label,
  variant: CloudyTagVariant.accent,
  dot: true,
  onRemove: onRemove ?? () {},
  removeLabel: 'Remove $label filter',
);

Widget _segmented({
  List<String> segments = const ['Loaded', 'Loading', 'Failed'],
  ValueChanged<int>? onSelected,
}) => CloudySegmented(
  segments: segments,
  selectedIndex: 0,
  onSelected: onSelected ?? (_) {},
);

final Finder _chipBody = find.byKey(const ValueKey('cloudyTagBody'));

const _chipSize = Size(114.90, 32);

Future<void> _pump(
  WidgetTester tester,
  TargetPlatform platform,
  Widget child,
) async {
  await tester.pumpWidget(
    routedApp(platform, KeyedSubtree(key: UniqueKey(), child: child)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the filter chip lays out at its desktop size on Android and '
      'iOS', (tester) async {
    for (final platform in [..._desktop, ..._touch]) {
      await _pump(tester, platform, _chip());
      final got = tester.getSize(_chipBody);
      expect(got.width, closeTo(_chipSize.width, 0.01), reason: '$platform');
      expect(got.height, closeTo(_chipSize.height, 0.01), reason: '$platform');
    }
  });

  for (final platform in _touch) {
    testWidgets('${platform.name} reaches the filter chip through its touch '
        'floor around the desktop box', (tester) async {
      var hits = 0;
      await expectTouchRing(
        tester,
        platform: platform,
        build: () => _chip(onRemove: () => hits++),
        box: _chipBody,
        size: _chipSize,
        count: () => hits,
      );
    });
  }

  for (final platform in _touch) {
    testWidgets('${platform.name}: a tap between two stacked chips '
        'goes to the nearer one only', (tester) async {
      final removed = <String>[];
      Future<void> pump() => _pump(
        tester,
        platform,
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            _chip(label: 'live', onRemove: () => removed.add('live')),
            _chip(label: 'failed', onRemove: () => removed.add('failed')),
          ],
        ),
      );
      await pump();
      final upper = tester.getRect(_chipBody.at(0));
      final lower = tester.getRect(_chipBody.at(1));
      expect(lower.top - upper.bottom, 8);
      final x = upper.center.dx;
      for (final (point, owner) in [
        (Offset(x, upper.bottom + 1), 'live'),
        (Offset(x, upper.bottom + 3.5), 'live'),
        (Offset(x, lower.top - 3.5), 'failed'),
        (Offset(x, lower.top - 1), 'failed'),
      ]) {
        await pump();
        removed.clear();
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(removed, [owner], reason: '$point');
      }
    });
  }

  for (final (platform, target) in [
    (TargetPlatform.android, androidTarget),
    (TargetPlatform.iOS, iosTarget),
  ]) {
    testWidgets("${platform.name}: the chip's node keeps the rect its "
        'finger reaches', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, platform, _chip());
      expect(
        semanticsRectInView(tester, tester.getSemantics(_chipBody)),
        targetRect(tester.getRect(_chipBody), target),
      );
      await expectLater(
        tester,
        meetsGuideline(
          platform == TargetPlatform.android
              ? androidTapTargetGuideline
              : iOSTapTargetGuideline,
        ),
      );
      handle.dispose();
    });
  }

  testWidgets("Apple's segmented control keeps its own size", (tester) async {
    await CloudyGlassSupport.debugReset();
    GlassNative(tester).install();
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.iOS,
        KeyedSubtree(key: const ValueKey('native'), child: _segmented()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('native'))),
      const Size(204, 32),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
