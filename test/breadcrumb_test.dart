// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyBreadcrumb behaviour pins: the trail as a navigation landmark named
// `Breadcrumb` (an app's own name, never empty) with each crumb its own node
// in traversal order, link semantics with the separators out of
// the tree, the trail's geometry (every platform, text scale), the drawn `›`
// separator, the item colours and their hover, activation, the focus ring and
// the touch hit ring. Every expected number is the web's (components.css
// "---- Breadcrumb ----", body line-height 1.55), never read off the widget.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph, SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

const List<String> _trail = ['Projects', 'api-service', 'Deployments'];

Finder _item(int i) => find.byKey(ValueKey('cloudyBreadcrumbItem$i'));

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  TextScaler scaler = TextScaler.noScaling,
}) {
  // The platform is pinned under the app's own animated theme, so a re-pump
  // on a new platform lands in its first frame.
  return MaterialApp(
    theme: buildCloudyTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    ),
    home: Center(child: child),
  );
}

CloudyBreadcrumb _sample({ValueChanged<int>? onSelected}) =>
    CloudyBreadcrumb(items: _trail, onSelected: onSelected ?? (_) {});

TextStyle _style(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text).first).text.style!;

void main() {
  testWidgets('earlier items are links, the current page is text, the '
      'separators are out of the tree', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample()));
    for (final i in [0, 1]) {
      final node = tester.getSemantics(find.byType(CloudyPress).at(i));
      expect(node.flagsCollection.isLink, isTrue, reason: 'item $i');
      expect(node.flagsCollection.isButton, isFalse, reason: 'item $i');
      expect(node.label, _trail[i]);
    }
    expect(find.byType(CloudyPress), findsNWidgets(2));
    expect(find.bySemanticsLabel('Deployments'), findsOneWidget);
    expect(find.bySemanticsLabel('›'), findsNothing);
    handle.dispose();
  });

  testWidgets('the trail is a navigation landmark named Breadcrumb, each '
      'crumb its own node under it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample()));
    // rhythm.md: `<nav class="breadcrumb" aria-label="Breadcrumb">`.
    final nav = tester.getSemantics(find.byType(CloudyBreadcrumb));
    expect(nav.role, SemanticsRole.navigation);
    expect(nav.label, 'Breadcrumb');
    expect(nav.childrenCount, _trail.length);
    // A screen reader meets the landmark, then each crumb by its own name:
    // nothing merges into the landmark's label or a neighbour's.
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(order, ['Breadcrumb', ..._trail]);
    handle.dispose();
  });

  testWidgets('an app names the landmark in its own language', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyBreadcrumb(
          items: _trail,
          onSelected: (_) {},
          semanticLabel: 'Fil d’Ariane',
        ),
      ),
    );
    final nav = tester.getSemantics(find.byType(CloudyBreadcrumb));
    expect(nav.role, SemanticsRole.navigation);
    expect(nav.label, 'Fil d’Ariane');
    handle.dispose();
  });

  testWidgets('an empty landmark name asserts', (tester) async {
    expect(
      () => CloudyBreadcrumb(
        items: _trail,
        onSelected: (_) {},
        semanticLabel: '',
      ),
      throwsA(
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          'CloudyBreadcrumb: semanticLabel names the landmark and is never '
              'empty',
        ),
      ),
    );
  });

  testWidgets('the trail is 18.6 tall on a fine pointer, items 8px off a '
      '`›` separator', (tester) async {
    await tester.pumpWidget(_app(_sample()));
    // `.breadcrumb { font-size: var(--t-2) }` on the body's 1.55 line.
    for (final i in [0, 1, 2]) {
      expect(tester.getSize(_item(i)).height, closeTo(12 * 1.55, 0.01));
    }
    expect(
      tester.getSize(find.byType(CloudyBreadcrumb)).height,
      closeTo(18.6, 0.01),
    );
    final seps = find.text('›');
    expect(seps, findsNWidgets(2));
    final sep = tester.getRect(seps.first);
    expect(sep.left - tester.getRect(_item(0)).right, closeTo(8, 0.01));
    expect(tester.getRect(_item(1)).left - sep.right, closeTo(8, 0.01));
    final style = _style(tester, '›');
    expect(style.fontSize, 12);
    expect(style.height, 1.55);
    expect(style.fontFamily, CloudyType.sansFamily);
    expect(style.color, cloudyMocha.text4);
    final item = _style(tester, 'Projects');
    expect(item.fontSize, 12);
    expect(item.fontWeight, FontWeight.w400);
    expect(item.fontFamily, CloudyType.sansFamily);
  });

  testWidgets('the items keep their 18.6 line on a touch platform', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(_app(_sample(), platform: platform));
      for (final i in [0, 1, 2]) {
        expect(
          tester.getSize(_item(i)).height,
          closeTo(12 * 1.55, 0.01),
          reason: '${platform.name} $i',
        );
      }
    }
  });

  testWidgets('the trail grows with the text scale', (tester) async {
    await tester.pumpWidget(
      _app(_sample(), scaler: const TextScaler.linear(1.3)),
    );
    expect(tester.getSize(_item(0)).height, closeTo(12 * 1.3 * 1.55, 0.01));
  });

  testWidgets('items rest text-3, hover text, and the current page is text '
      'with no hover', (tester) async {
    await tester.pumpWidget(_app(_sample()));
    expect(_style(tester, 'Projects').color, cloudyMocha.text3);
    expect(_style(tester, 'Deployments').color, cloudyMocha.text);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(_item(0)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_style(tester, 'Projects').color, cloudyMocha.text);
    await gesture.moveTo(tester.getCenter(_item(2)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_style(tester, 'Projects').color, cloudyMocha.text3);
    expect(_style(tester, 'Deployments').color, cloudyMocha.text);
  });

  testWidgets('a tap and Enter report an earlier index; Space and the '
      'current page take none', (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(_app(_sample(onSelected: picked.add)));
    await tester.tap(_item(2));
    await tester.tap(_item(1));
    tester
        .widget<CloudyPress>(find.byType(CloudyPress).first)
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    // A link takes Enter only, as a browser's link does.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(picked, [1, 0]);
  });

  testWidgets('the focus ring is 2px at a 3px offset over a bg keyline ring', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(_app(_sample()));
    tester
        .widget<CloudyPress>(find.byType(CloudyPress).first)
        .focusNode
        .requestFocus();
    await tester.pumpAndSettle();
    final box = tester.getSize(_item(0));
    final ring = find.ancestor(
      of: _item(0),
      matching: find.byType(CustomPaint),
    );
    expect(
      tester.renderObject(ring.first),
      paints
        // The keyline is a 1px ring outside the box, never a fill under it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            Radius.zero,
          ),
          inner: RRect.fromRectAndRadius(Offset.zero & box, Radius.zero),
          color: cloudyMocha.bg,
        )
        // A square link keeps a square outline, as Chrome paints it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            Radius.zero,
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            Radius.zero,
          ),
          color: cloudyMocha.accent,
        ),
    );
    expect(tester.widget<Container>(_item(0)).decoration, isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name}: an item takes a tap in its touch ring '
        'under the router', (tester) async {
      final picked = <int>[];
      // A short first item, under 44 on both axes, so the ring reaches past
      // every side on both platforms.
      Widget sample() => CloudyBreadcrumb(
        items: const ['Hq', 'api-service', 'Deployments'],
        onSelected: picked.add,
      );
      await tester.pumpWidget(_app(sample()));
      final desktop = tester.getSize(_item(0));
      expect(desktop.width, lessThan(iosTarget));
      await expectTouchRing(
        tester,
        platform: platform,
        build: sample,
        box: _item(0),
        size: desktop,
        count: () => picked.length,
      );
      expect(picked, everyElement(0));
    });
  }
}
