// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small controls on a touch platform: the filter chip, the drawn
// segmented control, the breadcrumb row and the chart's legend toggle lay out
// and paint at their desktop size on Android and iOS, with no band around
// them, and a finger still reaches each through the touch floor around that
// box under the root router: 48 on Android, 44 on iOS. Buttons, inputs and
// selects draw 36, and Apple's own segmented control keeps its size. Every
// pinned small size is the one a desktop platform lays the control out at.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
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
  variant: CloudyTagVariant.info,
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

Widget _crumbs({ValueChanged<int>? onSelected}) => CloudyBreadcrumb(
  items: const ['Projects', 'api-service', 'Deployments'],
  onSelected: onSelected ?? (_) {},
);

Widget _chart() => SizedBox(width: 480, child: chartLineSample());

final Finder _chipBody = find.byKey(const ValueKey('cloudyTagBody'));
final Finder _track = find.byKey(const ValueKey('cloudySegmentedTrack'));
Finder _segment(int i) => find.byType(CloudyPress).at(i);
final Finder _crumb = find.byKey(const ValueKey('cloudyBreadcrumbItem0'));
final Finder _legend = find.byKey(const ValueKey('cloudyChartLegend.requests'));

/// Each family's sample and the boxes it lays out, at the desktop size.
final List<(String, Widget Function(), List<(Finder, Size)>)> _families = [
  ('filter chip', _chip, [(_chipBody, _chipSize)]),
  (
    'segmented',
    _segmented,
    [(_track, const Size(203.33, 32.4)), (_segment(1), _segmentSize)],
  ),
  (
    'breadcrumb',
    _crumbs,
    [
      (find.byType(CloudyBreadcrumb), const Size(222.24, 18.6)),
      (_crumb, _crumbSize),
    ],
  ),
  ('legend toggle', _chart, [(_legend, _legendSize)]),
];

const _chipSize = Size(95.84, 24);
const _segmentSize = Size(69.53, 26.4);
const _crumbSize = Size(46.6, 18.6);
const _legendSize = Size(69.24, 19);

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

int _offCount(WidgetTester tester) =>
    tester.getSemantics(_legend).flagsCollection.isToggled == Tristate.isTrue
    ? 0
    : 1;

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  for (final (name, build, boxes) in _families) {
    testWidgets('the $name lays out at its desktop size on Android '
        'and iOS', (tester) async {
      for (final platform in [..._desktop, ..._touch]) {
        await _pump(tester, platform, build());
        for (final (box, size) in boxes) {
          final got = tester.getSize(box);
          expect(got.width, closeTo(size.width, 0.01), reason: '$platform');
          expect(got.height, closeTo(size.height, 0.01), reason: '$platform');
        }
      }
    });
  }

  final rings =
      <(String, Widget Function(void Function() hit), Finder, Size, bool)>[
        (
          'filter chip',
          (hit) => _chip(onRemove: hit),
          _chipBody,
          _chipSize,
          false,
        ),
        (
          'segment',
          (hit) => _segmented(
            onSelected: (i) {
              if (i == 1) hit();
            },
          ),
          _segment(1),
          _segmentSize,
          false,
        ),
        (
          'breadcrumb item',
          (hit) => _crumbs(
            onSelected: (i) {
              if (i == 0) hit();
            },
          ),
          _crumb,
          _crumbSize,
          false,
        ),
        ('legend toggle', (hit) => _chart(), _legend, _legendSize, true),
      ];
  for (final platform in _touch) {
    for (final (name, build, box, size, toggles) in rings) {
      testWidgets('${platform.name} reaches the $name through '
          'its touch floor around the desktop box', (tester) async {
        var hits = 0;
        await expectTouchRing(
          tester,
          platform: platform,
          build: () => build(() => hits++),
          box: box,
          size: size,
          // A fresh chart starts each series on; a landed tap turns it off.
          count: toggles ? () => _offCount(tester) : () => hits,
        );
      });
    }
  }

  for (final platform in _touch) {
    testWidgets('${platform.name}: a tap between two narrow '
        'segments goes to the nearer one only', (tester) async {
      final picked = <int>[];
      Future<void> pump() => _pump(
        tester,
        platform,
        _segmented(segments: const ['1d', '7d', '30d'], onSelected: picked.add),
      );
      await pump();
      final first = tester.getRect(_segment(0));
      final second = tester.getRect(_segment(1));
      // Both under the iOS floor's width, 2px apart: each ring reaches into
      // the gap and over the other's edge.
      expect(first.width, lessThan(iosTarget));
      expect(second.width, lessThan(iosTarget));
      expect(second.left - first.right, closeTo(2, 0.01));
      final gap = first.right + 1;
      for (final (point, owner) in [
        (Offset(gap - 0.5, first.center.dy), 0),
        (Offset(gap + 0.5, first.center.dy), 1),
        (Offset(gap - 0.5, first.top - 1), 0),
        (Offset(gap + 0.5, first.bottom + 1), 1),
      ]) {
        await pump();
        picked.clear();
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(picked, [owner], reason: '$point');
      }
    });

    testWidgets('${platform.name}: a tap between two stacked chips '
        'goes to the nearer one only', (tester) async {
      final removed = <String>[];
      Future<void> pump() => _pump(
        tester,
        platform,
        Column(
          mainAxisSize: MainAxisSize.min,
          // The filter bar's 8px gap between its lines.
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
    testWidgets('${platform.name}: each node keeps the rect its '
        'finger reaches', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (name, build, box, _, _) in rings) {
        await _pump(tester, platform, build(() {}));
        final rect = tester.getRect(box);
        expect(
          semanticsRectInView(tester, tester.getSemantics(box)),
          targetRect(rect, target),
          reason: name,
        );
        await expectLater(
          tester,
          meetsGuideline(
            platform == TargetPlatform.android
                ? androidTapTargetGuideline
                : iOSTapTargetGuideline,
          ),
          reason: name,
        );
      }
      handle.dispose();
    });
  }

  testWidgets('buttons, inputs and selects draw 36 on Android and '
      'iOS', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final platform in _touch) {
      for (final (name, control) in <(String, Widget)>[
        ('button', CloudyButton(label: 'Save', onPressed: () {})),
        (
          'input',
          SizedBox(
            width: 200,
            child: CloudyInput(controller: controller, semanticLabel: 'Name'),
          ),
        ),
        (
          'select',
          SizedBox(
            width: 200,
            child: CloudySelect<int>(
              value: 1,
              options: const [
                CloudySelectOption(value: 1, label: 'One'),
                CloudySelectOption(value: 2, label: 'Two'),
              ],
              onChanged: (_) {},
              semanticLabel: 'Pick',
            ),
          ),
        ),
      ]) {
        await _pump(
          tester,
          platform,
          KeyedSubtree(key: const ValueKey('control'), child: control),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('control'))).height,
          36,
          reason: '${platform.name} $name',
        );
      }
    }
  });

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

  testWidgets('the legend sits 20 from the card bottom, the '
      "web's distance, on every platform", (tester) async {
    for (final platform in [..._desktop, ..._touch]) {
      await _pump(
        tester,
        platform,
        SizedBox(width: 480, child: CloudyCard(child: chartLineSample())),
      );
      final card = tester.getRect(find.byType(CloudyCard));
      final label = tester.getRect(find.text('requests'));
      expect(
        card.bottom - label.bottom,
        closeTo(20, 0.01),
        reason: '$platform',
      );
      expect(
        tester.getSize(_legend).height,
        label.height,
        reason: '$platform: no band around the label',
      );
    }
  });
}
