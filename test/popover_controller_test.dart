// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopoverController: the portal controller whose hide() plays the
// popover's exit (components.css popover-out over --dur-out-near on --ease, to
// 4px up at 0.98) before the overlay child leaves, a reopen mid-exit carrying
// on from the pose on screen; the dartdoc's example closing from its own
// trigger; and the popover's origin, the edge its scale pivots on.
import 'dart:io';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const _start = {'opacity': 0.0, 'dy': -4.0, 'scale': 0.98};
const _rest = {'opacity': 1.0, 'dy': 0.0, 'scale': 1.0};
const Key _body = ValueKey('popover-body');

Finder _part(String key) => find.descendant(
  of: find.byType(CloudyPopover),
  matching: find.byKey(ValueKey(key)),
);

Map<String, double> _pose(WidgetTester tester) {
  expect(_part('cloudyPanelOpacity'), findsOneWidget);
  return {
    'opacity': tester.widget<Opacity>(_part('cloudyPanelOpacity')).opacity,
    'dy': tester
        .widget<Transform>(_part('cloudyPanelTranslate'))
        .transform
        .getTranslation()
        .y,
    'scale': tester
        .widget<Transform>(_part('cloudyPanelScale'))
        .transform
        .storage[0],
  };
}

Widget _app(
  OverlayPortalController portal, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
  TextDirection direction = TextDirection.ltr,
  AlignmentGeometry? origin,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: Directionality(textDirection: direction, child: child!),
  ),
  home: OverlayPortal(
    controller: portal,
    overlayChildBuilder: (context) => Positioned(
      left: 16,
      top: 64,
      width: 200,
      child: origin == null
          ? const CloudyPopover(child: SizedBox(key: _body, height: 80))
          : CloudyPopover(
              origin: origin,
              child: const SizedBox(key: _body, height: 80),
            ),
    ),
    child: const SizedBox.expand(),
  ),
);

Future<void> _open(WidgetTester tester, CloudyPopoverController portal) async {
  portal.show();
  await tester.pumpAndSettle();
  expectSamePose(_pose(tester), _rest, when: 'open');
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('hide() plays popover-out from rest, then the overlay '
        'child leaves (${platform.name})', (tester) async {
      final portal = CloudyPopoverController();
      await tester.pumpWidget(_app(portal, platform: platform));
      await _open(tester, portal);
      portal.hide();
      expect(portal.isShowing, isFalse);
      await tester.pump();
      expectSamePose(_pose(tester), _rest, when: 'on the first tick');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: _rest,
        to: _start,
        share: exitShare,
        phase: 'exit',
        steps: const [16, 38, 40],
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsNothing);
      expect(portal.isShowing, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a close 60ms into the entrance leaves from the pose on '
        'screen (${platform.name})', (tester) async {
      final portal = CloudyPopoverController();
      await tester.pumpWidget(_app(portal, platform: platform));
      portal.show();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final shown = _pose(tester);
      expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
      portal.hide();
      await tester.pump();
      expectSamePose(_pose(tester), shown, when: 'on the close frame');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: shown,
        to: _start,
        share: exitShare,
        phase: 'exit',
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsNothing);
    });

    testWidgets('a toggle() 50ms into the exit reopens from the pose on '
        'screen, the same popover (${platform.name})', (tester) async {
      final portal = CloudyPopoverController();
      await tester.pumpWidget(_app(portal, platform: platform));
      await _open(tester, portal);
      final state = tester.state(find.byType(CloudyPopover));
      portal.hide();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final shown = _pose(tester);
      expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.95)));
      portal.toggle();
      expect(portal.isShowing, isTrue);
      // A zero-length frame: settling's first 100ms would finish the exit
      // before the reopen lands.
      await tester.pump();
      expect(tester.state(find.byType(CloudyPopover)), same(state));
      expectSamePose(_pose(tester), shown, when: 'on the reopen frame');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: shown,
        to: _rest,
        share: entranceShare(platform),
        phase: 'reopen',
      );
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), _rest, when: 'settled');
      expect(portal.isShowing, isTrue);
    });
  }

  testWidgets('a tap on the popover mid-exit reaches its content', (
    tester,
  ) async {
    var taps = 0;
    const tapMe = ValueKey('popover-tap');
    final portal = CloudyPopoverController();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: OverlayPortal(
          controller: portal,
          overlayChildBuilder: (context) => Positioned(
            left: 16,
            top: 64,
            width: 200,
            child: CloudyPopover(
              child: GestureDetector(
                key: tapMe,
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(height: 80),
              ),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _open(tester, portal);
    portal.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(find.byKey(tapMe));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hide() before any popover mounts hides the portal at once', (
    tester,
  ) async {
    final portal = CloudyPopoverController();
    await tester.pumpWidget(_app(portal));
    portal
      ..show()
      ..hide();
    expect(portal.isShowing, isFalse);
    await tester.pump();
    expect(find.byType(CloudyPopover), findsNothing);
  });

  testWidgets('a popover the app drops mid-exit still lands the hide', (
    tester,
  ) async {
    final portal = CloudyPopoverController();
    final popover = ValueNotifier(true);
    addTearDown(popover.dispose);
    const other = ValueKey('not-a-popover');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: OverlayPortal(
          controller: portal,
          overlayChildBuilder: (context) => ValueListenableBuilder<bool>(
            valueListenable: popover,
            builder: (context, on, _) => on
                ? const CloudyPopover(child: SizedBox(height: 80))
                : const SizedBox(key: other, height: 80),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _open(tester, portal);
    portal.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    popover.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(other), findsNothing);
    expect(portal.isShowing, isFalse);
  });

  for (final os in [false, true]) {
    testWidgets('reduced motion keeps the exit fade and drops the move'
        '${os ? ' (the OS flag)' : ''}', (tester) async {
      if (os) osRemoveAnimations(tester);
      final portal = CloudyPopoverController();
      await tester.pumpWidget(_app(portal, reduce: true));
      await _open(tester, portal);
      portal.hide();
      await tester.pump();
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: _rest,
        to: const {'opacity': 0, 'dy': 0, 'scale': 1},
        share: exitShare,
        phase: 'reduced exit',
        steps: const [16, 38, 40],
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsNothing);
    });
  }

  group(
    'hide() then show() before the next build carries on from the pose',
    () {
      testWidgets('at rest, with no cut to the start pose', (tester) async {
        final portal = CloudyPopoverController();
        await tester.pumpWidget(_app(portal));
        await _open(tester, portal);
        portal
          ..hide()
          ..show();
        await tester.pump();
        expectSamePose(
          _pose(tester),
          _rest,
          when: 'on the frame after the flip',
        );
        await tester.pump(const Duration(milliseconds: 50));
        expectSamePose(_pose(tester), _rest, when: '50ms on');
        await tester.pumpAndSettle();
        expectSamePose(_pose(tester), _rest, when: 'settled');
        expect(find.byType(CloudyPopover), findsOneWidget);
        expect(portal.isShowing, isTrue);
        expect(tester.takeException(), isNull);
      });

      for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
        testWidgets('60ms into the entrance, the entrance resumes from its '
            'clock (${platform.name})', (tester) async {
          final portal = CloudyPopoverController();
          await tester.pumpWidget(_app(portal, platform: platform));
          portal.show();
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          final shown = _pose(tester);
          expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
          portal
            ..hide()
            ..show();
          await tester.pump();
          expectSamePose(
            _pose(tester),
            shown,
            when: 'on the frame after the flip',
          );
          await expectPoseRun(
            tester,
            () => _pose(tester),
            from: _start,
            to: _rest,
            share: entranceShare(platform),
            phase: 'entrance',
            since: const Duration(milliseconds: 60),
          );
          await tester.pumpAndSettle();
          expectSamePose(_pose(tester), _rest, when: 'settled');
          expect(portal.isShowing, isTrue);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('60ms into a reduced entrance, the fade resumes from its '
          'clock', (tester) async {
        final portal = CloudyPopoverController();
        await tester.pumpWidget(_app(portal, reduce: true));
        portal.show();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final shown = _pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        expect(shown['dy'], 0, reason: 'the move is dropped');
        portal
          ..hide()
          ..show();
        await tester.pump();
        expectSamePose(
          _pose(tester),
          shown,
          when: 'on the frame after the flip',
        );
        await expectPoseRun(
          tester,
          () => _pose(tester),
          from: const {'opacity': 0.0, 'dy': 0.0, 'scale': 1.0},
          to: _rest,
          share: (key, elapsed) => webStandard.transform(
            math.min(
              1,
              elapsed.inMicroseconds /
                  const Duration(milliseconds: 180).inMicroseconds,
            ),
          ),
          phase: 'reduced entrance',
          since: const Duration(milliseconds: 60),
        );
        await tester.pumpAndSettle();
        expectSamePose(_pose(tester), _rest, when: 'settled');
        expect(tester.takeException(), isNull);
      });
    },
  );

  group('the class dartdoc closes from its own trigger', () {
    // The fenced dart block of the class dartdoc, with the `/// ` prefixes
    // stripped.
    String? example(String doc) {
      final start = doc.indexOf('/// ```dart');
      if (start < 0) return null;
      final end = doc.indexOf('/// ```', start + 11);
      if (end < 0) return null;
      return doc
          .substring(start + '/// ```dart'.length, end)
          .split('\n')
          .map((line) {
            var code = line;
            if (code.startsWith('/// ')) code = code.substring(4);
            if (code.startsWith('///')) code = code.substring(3);
            return code;
          })
          .join('\n');
    }

    // The documented shape: the trigger and the popover share one
    // TapRegion group, so a tap on the trigger lands inside the popover's
    // region and toggles once.
    bool grouped(String example) =>
        'groupId: group'.allMatches(example).length == 2 &&
        example.contains('onPressed: popover.toggle') &&
        example.contains('onTapOutside');

    test("the example on disk wires the trigger into the popover's group", () {
      final doc = File('lib/src/popover.dart').readAsStringSync();
      final block = example(doc);
      expect(block, isNotNull);
      expect(
        grouped(block!),
        isTrue,
        reason: 'the documented example closes from its own trigger',
      );
    });

    test(
      'the scan flags an example whose trigger stands outside the region',
      () {
        const old = '''
OverlayPortal(
  controller: popover,
  overlayChildBuilder: (context) => Positioned(
    left: 16,
    top: 64,
    width: 240,
    child: TapRegion(
      onTapOutside: (_) => popover.hide(),
      child: CloudyPopover(child: rows),
    ),
  ),
  child: CloudyButton(label: 'Build', onPressed: popover.toggle),
)
''';
        expect(grouped(old), isFalse);
        expect(
          grouped('''
final group = Object();

TapRegion(
  groupId: group,
  onTapOutside: (_) => popover.hide(),
  child: CloudyPopover(child: rows),
)

TapRegion(
  groupId: group,
  child: CloudyButton(label: 'Build', onPressed: popover.toggle),
)
'''),
          isTrue,
        );
      },
    );

    testWidgets('the documented shape: a trigger tap while open toggles once', (
      tester,
    ) async {
      final portal = CloudyPopoverController();
      final group = Object();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: OverlayPortal(
            controller: portal,
            overlayChildBuilder: (context) => Positioned(
              left: 16,
              top: 64,
              width: 240,
              child: TapRegion(
                groupId: group,
                onTapOutside: (_) => portal.hide(),
                child: const CloudyPopover(
                  child: SizedBox(key: _body, height: 80),
                ),
              ),
            ),
            child: TapRegion(
              groupId: group,
              child: CloudyButton(label: 'Build', onPressed: portal.toggle),
            ),
          ),
        ),
      );
      portal.show();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Build'));
      await tester.pumpAndSettle();
      expect(
        find.byType(CloudyPopover),
        findsNothing,
        reason: 'one toggle closed it',
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('origin: the corner the scale pivots on, 90ms into the entrance', () {
    // (origin, direction, the laid-out x the pivot keeps: the panel spans 16
    // to 216, top 64)
    final cases = <(AlignmentGeometry?, TextDirection, double)>[
      (null, TextDirection.ltr, 16),
      (AlignmentDirectional.topEnd, TextDirection.ltr, 216),
      (AlignmentDirectional.topEnd, TextDirection.rtl, 16),
    ];
    for (final (origin, direction, pivot) in cases) {
      testWidgets('${origin ?? 'default'} ${direction.name}', (tester) async {
        final portal = CloudyPopoverController();
        await tester.pumpWidget(
          _app(portal, origin: origin, direction: direction),
        );
        portal.show();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final e = webEaseOut.transform(0.5);
        final scale = 0.98 + 0.02 * e;
        final dy = -4 * (1 - e);
        final rect = tester.getRect(find.byKey(_body));
        expect(rect.width, closeTo(200 * scale, 1e-6));
        expect(rect.top, closeTo(64 + dy, 1e-6));
        final kept = pivot == 16 ? rect.left : rect.right;
        expect(kept, closeTo(pivot, 1e-6), reason: 'the pivot edge holds');
      });
    }
  });
}
