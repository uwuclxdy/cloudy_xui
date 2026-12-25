// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopoverController: the portal controller whose hide() plays the
// popover's exit before the overlay child leaves, and a show() on the way that
// turns it round; the dartdoc's example closing from its own trigger; and the
// popover's origin.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/grown.dart'
    show CloudyArriving, RenderCloudyArriving;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Key _body = ValueKey('popover-body');

double _share(WidgetTester tester) =>
    tester.widget<CloudyArriving>(find.byType(CloudyArriving)).share.value;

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
  expect(_share(tester), 1);
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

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
        expect(_share(tester), 1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(_share(tester), 1);
        await tester.pumpAndSettle();
        expect(_share(tester), 1);
        expect(find.byType(CloudyPopover), findsOneWidget);
        expect(portal.isShowing, isTrue);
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

  group('origin: the corner it grows from', () {
    // (origin, direction, the x of the edge that stays: the panel spans 16 to
    // 216, top 64)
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
        final panel = tester.renderObject<RenderCloudyArriving>(
          find.byType(CloudyArriving),
        );
        final rect = panel.card.shift(panel.localToGlobal(Offset.zero));
        // On its way.
        expect(rect.width, inExclusiveRange(48, 200));
        expect(rect.height, inExclusiveRange(0, 80));
        expect(rect.top, closeTo(64, 1e-6));
        final kept = pivot == 16 ? rect.left : rect.right;
        expect(kept, closeTo(pivot, 1e-6), reason: 'the pivot edge holds');
      });
    }
  });

  testWidgets('it comes out of the button its portal hangs on, whatever its '
      'origin says, and goes back there', (tester) async {
    final portal = CloudyPopoverController();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Align(
          alignment: Alignment.topRight,
          child: OverlayPortal(
            controller: portal,
            overlayChildBuilder: (context) => const Positioned(
              left: 400,
              top: 60,
              width: 300,
              child: CloudyPopover(child: SizedBox(key: _body, height: 200)),
            ),
            child: CloudyButton(label: 'Space left', onPressed: portal.toggle),
          ),
        ),
      ),
    );
    final button = tester.getRect(find.byType(CloudyButton));
    Rect card() {
      final panel = tester.renderObject<RenderCloudyArriving>(
        find.byType(CloudyArriving),
      );
      return panel.card.shift(panel.localToGlobal(Offset.zero));
    }

    await tester.tap(find.byType(CloudyButton));
    await tester.pump();
    expect(card().bottomLeft, button.bottomLeft);
    expect(card().topRight, button.bottomRight);
    await tester.pumpAndSettle();
    expect(card(), const Rect.fromLTWH(400, 60, 300, 200));
    portal.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect((card().bottomLeft - button.bottomLeft).distance, lessThan(12));
    expect((card().topRight - button.bottomRight).distance, lessThan(4));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyPopover), findsNothing);
  });
}
