// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPagination pins, against the installed web kit (components.css
// "---- Pagination ----", components.md §Table patterns, ui.js
// `initTables`): the count line (`1-5 of 12 services`, 400 12px/1.4,
// tabular, text3), the strip of `.btn .btn-icon .btn-sm` (36 x 30 fine as
// Chrome lays it out, 36 x 36 coarse and taller under a text scale that
// needs it, 8px apart), the current page on the
// outlined-primary pair with its selected state, prev and next disabled at
// the ends and never hidden, and the strip scrolling inside itself when the
// row is too narrow, the count line above it, so only the count line bounds
// the min intrinsic width. A labelled pager is the reference sheet's
// `<nav class="pagination" aria-label>`: a navigation landmark named by the
// label alone.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show SemanticsRole;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 600,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Center(
    child: SizedBox(width: width, child: child),
  ),
);

CloudyPagination _pager({
  int page = 1,
  int pageSize = 5,
  int total = 12,
  ValueChanged<int>? onPageChanged,
}) => CloudyPagination(
  page: page,
  pageSize: pageSize,
  total: total,
  noun: 'services',
  onPageChanged: onPageChanged ?? (_) {},
);

final Finder _count = find.byKey(const ValueKey('cloudyPaginationCount'));
final Finder _strip = find.byKey(const ValueKey('cloudyPaginationStrip'));
final Finder _prev = find.byKey(const ValueKey('cloudyPagePrev'));
final Finder _next = find.byKey(const ValueKey('cloudyPageNext'));
Finder _page(int n) => find.byKey(ValueKey(('cloudyPage', n)));
Finder _body(Finder button) => find.descendant(
  of: button,
  matching: find.byKey(const ValueKey('cloudyButtonBody')),
);

BoxDecoration _box(WidgetTester tester, Finder button) =>
    tester.widget<Container>(_body(button)).decoration! as BoxDecoration;

Color _label(WidgetTester tester, Finder button) => tester
    .widget<Text>(find.descendant(of: button, matching: find.byType(Text)))
    .style!
    .color!;

void main() {
  group('the count line', () {
    for (final (page, want) in [
      (1, '1-5 of 12 services'),
      (2, '6-10 of 12 services'),
      (3, '11-12 of 12 services'),
    ]) {
      testWidgets('page $page reads "$want"', (tester) async {
        await tester.pumpWidget(_app(_pager(page: page)));
        expect(tester.widget<Text>(_count).data, want);
      });
    }

    testWidgets('no rows reads "0 of 0 services"', (tester) async {
      await tester.pumpWidget(_app(_pager(total: 0)));
      expect(tester.widget<Text>(_count).data, '0 of 0 services');
      expect(find.byType(CloudyButton), findsNWidgets(2));
      expect(_page(1), findsOneWidget);
    });

    testWidgets('400 12px/1.4, tabular, text3', (tester) async {
      await tester.pumpWidget(_app(_pager()));
      final style = tester.widget<Text>(_count).style!;
      expect(style.fontSize, 12);
      expect(style.height, 1.4);
      expect(style.fontWeight, FontWeight.w400);
      expect(style.fontFamily, CloudyType.sansFamily);
      expect(style.fontFeatures, CloudyType.tnum);
      expect(style.color, cloudyMocha.text3);
    });
  });

  group('the strip', () {
    testWidgets('prev, every page, next; 36 x 30 apiece, 8px apart', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_pager()));
      final order = [_prev, _page(1), _page(2), _page(3), _next];
      for (final b in order) {
        expect(tester.getSize(_body(b)), const Size(36, 30));
      }
      for (var i = 1; i < order.length; i++) {
        expect(
          tester.getRect(_body(order[i])).left -
              tester.getRect(_body(order[i - 1])).right,
          8,
        );
      }
    });

    testWidgets('coarse: 36 x 36 apiece and each node the whole ring', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // The router an app holds makes each 36 box's ring its target. The
      // platform guideline skips a node a scroll viewport clips, so each
      // node's rect is pinned directly.
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        final target = platform == TargetPlatform.android
            ? androidTarget
            : iosTarget;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme().copyWith(platform: platform),
            builder: (context, child) => CloudyHitAreaRouter(child: child!),
            home: Center(child: SizedBox(width: 600, child: _pager())),
          ),
        );
        await tester.pumpAndSettle();
        for (final b in [_prev, _page(1), _page(2), _page(3), _next]) {
          expect(
            tester.getSize(_body(b)),
            const Size(36, 36),
            reason: platform.name,
          );
          final box = tester.getRect(b);
          final node = semanticsRectInView(tester, tester.getSemantics(b));
          expect(
            node.size,
            Size(target, target),
            reason: '${platform.name} the node is the ring',
          );
          expect(node.center, box.center, reason: platform.name);
        }
      }
      handle.dispose();
    });

    testWidgets('prev and next disable at the ends, never hide', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_pager()));
      expect(tester.widget<CloudyButton>(_prev).onPressed, isNull);
      expect(tester.widget<CloudyButton>(_next).onPressed, isNotNull);
      await tester.pumpWidget(_app(_pager(page: 3)));
      expect(tester.widget<CloudyButton>(_prev).onPressed, isNotNull);
      expect(tester.widget<CloudyButton>(_next).onPressed, isNull);
      await tester.pumpWidget(_app(_pager(total: 5)));
      expect(tester.widget<CloudyButton>(_prev).onPressed, isNull);
      expect(tester.widget<CloudyButton>(_next).onPressed, isNull);
    });

    testWidgets('a page, prev and next report the page they ask for', (
      tester,
    ) async {
      final asked = <int>[];
      await tester.pumpWidget(_app(_pager(page: 2, onPageChanged: asked.add)));
      await tester.tap(_page(3));
      await tester.tap(_prev);
      await tester.tap(_next);
      expect(asked, [3, 1, 3]);
    });

    testWidgets('the prev and next names, and the current page selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_pager(page: 2)));
      expect(find.bySemanticsLabel('Previous page'), findsOneWidget);
      expect(find.bySemanticsLabel('Next page'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 2')),
        matchesSemantics(
          label: 'Page 2',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 1')),
        matchesSemantics(
          label: 'Page 1',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      handle.dispose();
    });
  });

  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    group(brightness.name, () {
      testWidgets('the current page wears the outlined-primary pair', (
        tester,
      ) async {
        await tester.pumpWidget(_app(_pager(page: 2), brightness: brightness));
        final box = _box(tester, _page(2));
        expect(box.color, p.accentQuiet);
        expect((box.border! as Border).top.color, p.accentLine);
        final label = _label(tester, _page(2));
        // Chrome paints the current label 0xFF8DD8FF dark, 0xFF00428D
        // light; light is the 70/30 remix.
        final web = brightness == Brightness.dark
            ? const Color(0xFF8DD8FF)
            : const Color(0xFF00428D);
        expect((label.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
        expect((label.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
        expect((label.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
      });

      testWidgets('the current label clears 4.5:1 on its fill, page and card', (
        tester,
      ) async {
        await tester.pumpWidget(_app(_pager(page: 2), brightness: brightness));
        final fill = _box(tester, _page(2)).color!;
        final label = _label(tester, _page(2));
        for (final ground in [p.bg, p.surface1]) {
          final l1 = label.computeLuminance();
          final l2 = Color.alphaBlend(fill, ground).computeLuminance();
          final ratio = (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
          expect(ratio, greaterThanOrEqualTo(4.5), reason: '$ground');
        }
      });

      testWidgets('a resting page is the icon button: text3 on a line edge', (
        tester,
      ) async {
        await tester.pumpWidget(_app(_pager(page: 2), brightness: brightness));
        final box = _box(tester, _page(1));
        expect(box.color?.a ?? 0, 0);
        expect((box.border! as Border).top.color, p.line);
        expect(_label(tester, _page(1)), p.text3);
      });

      testWidgets('a hovered page lifts to surface2, the label to text', (
        tester,
      ) async {
        await tester.pumpWidget(_app(_pager(page: 2), brightness: brightness));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(_page(3)));
        await tester.pump();
        await tester.pump(CloudyMotion.press);
        expect(_box(tester, _page(3)).color, p.surface2);
        expect(_label(tester, _page(3)), p.text);
        // the current page keeps its pair under the pointer
        await mouse.moveTo(tester.getCenter(_page(2)));
        await tester.pump();
        await tester.pump(CloudyMotion.press);
        expect(_box(tester, _page(2)).color, p.accentQuiet);
        await mouse.removePointer();
      });
    });
  }

  testWidgets('a labelled pager is a navigation landmark named by the label '
      'alone, the count line its own node', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyPagination(
          page: 1,
          pageSize: 5,
          total: 12,
          noun: 'services',
          onPageChanged: (_) {},
          semanticLabel: 'Services pagination',
        ),
      ),
    );
    // reference/index.html: `<nav class="pagination"
    // aria-label="Services pagination">`.
    final nav = tester.getSemantics(find.byType(CloudyPagination));
    expect(nav.role, SemanticsRole.navigation);
    expect(nav.label, 'Services pagination');
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(order.take(2), ['Services pagination', '1-5 of 12 services']);
    handle.dispose();
  });

  testWidgets('an empty landmark name asserts', (tester) async {
    expect(
      () => CloudyPagination(
        page: 1,
        pageSize: 5,
        total: 12,
        noun: 'services',
        onPageChanged: (_) {},
        semanticLabel: '',
      ),
      throwsA(
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          'CloudyPagination: semanticLabel names the landmark and is never '
              'empty',
        ),
      ),
    );
  });

  group('the row', () {
    testWidgets('wide: the count on the start edge, the strip on the end, '
        'one line', (tester) async {
      await tester.pumpWidget(_app(_pager()));
      final wrap = tester.getRect(find.byType(CloudyPagination));
      final count = tester.getRect(_count);
      final strip = tester.getRect(_strip);
      expect(count.left, wrap.left);
      expect(strip.right, wrap.right);
      expect(count.center.dy, closeTo(strip.center.dy, 0.01));
      expect(wrap.height, 30);
    });

    testWidgets('narrow: the count wraps above, the strip scrolls in itself', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_pager(pageSize: 1, total: 20), width: 358));
      final wrap = tester.getRect(find.byType(CloudyPagination));
      final count = tester.getRect(_count);
      final strip = tester.getRect(_strip);
      expect(strip.top - count.bottom, 12);
      expect(strip.left, wrap.left);
      expect(strip.width, 358);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: _strip, matching: find.byType(Scrollable)),
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      expect(tester.takeException(), isNull);
      // the last page is reachable by scrolling the strip
      await tester.drag(_strip, const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(_body(_page(20))).right,
        lessThanOrEqualTo(wrap.right + 0.01),
      );
    });

    testWidgets('the min intrinsic width is the count line alone: the strip '
        'scrolls at any width', (tester) async {
      await tester.pumpWidget(_app(_pager()));
      final row = tester.renderObject<RenderBox>(find.byType(CloudyPagination));
      final count = tester.renderObject<RenderBox>(_count);
      // Prev, three pages and next, 36 apiece and 8px apart.
      const strip = 5 * 36.0 + 4 * 8;
      expect(tester.getSize(_strip).width, strip);
      final countMin = count.getMinIntrinsicWidth(double.infinity);
      expect(countMin, lessThan(strip));
      expect(row.getMinIntrinsicWidth(double.infinity), countMin);
    });
  });
}
