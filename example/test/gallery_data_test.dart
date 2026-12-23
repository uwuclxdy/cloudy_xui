// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's data page: the Services toolbar packed to the start, the Build
// minutes ring after its text, and a table that drops its selection and its
// pages while it has no rows to act on.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_data.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/gallery_page.dart';

/// The table-state segmented control, found by its `Loaded` segment.
Finder get _tableSegmented => find.ancestor(
  of: find.text('Loaded'),
  matching: find.byType(CloudySegmented),
);

/// The Actions menu button.
Finder get _actions => find.widgetWithText(CloudyButton, 'Actions');

/// The table under the toolbar.
Finder get _table => find.byType(CloudyDataTable);

/// The page's content start: every section child stretches to the column.
double _contentLeft(WidgetTester tester) => tester.getTopLeft(_table).dx;

Finder get _selectAll => find.bySemanticsLabel('Select all rows on this page');

Finder _pageButton(int page) => find.bySemanticsLabel('Page $page');

/// Scrolls [finder] into the page's scroll column, then taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settleGallery(tester, const Duration(milliseconds: 200));
  await tester.tap(finder);
  await settleGallery(tester, const Duration(milliseconds: 200));
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the Services toolbar packs to the start, 12 apart at 1280 and '
      'at the run start at 412', (tester) async {
    await pumpGalleryPage(
      tester,
      const DataPage(),
      size: const Size(1280, 915),
    );
    expect(
      tester.getTopLeft(_tableSegmented).dx,
      moreOrLessEquals(_contentLeft(tester), epsilon: 0.5),
      reason: 'the segmented starts the run',
    );
    expect(
      tester.getTopLeft(_actions).dx,
      moreOrLessEquals(
        tester.getTopRight(_tableSegmented).dx + CloudySpace.s3,
        epsilon: 0.5,
      ),
      reason: 'the button follows 12 after the segmented',
    );
    expect(
      tester.getCenter(_actions).dy,
      moreOrLessEquals(tester.getCenter(_tableSegmented).dy, epsilon: 0.5),
      reason: 'one run, centred on each other',
    );

    // The test font's wider segments push the button to a second run at 412,
    // as the real face does at a narrower width: the run starts at the start.
    await pumpGalleryPage(tester, const DataPage(), size: const Size(412, 915));
    expect(
      tester.getTopLeft(_tableSegmented).dx,
      moreOrLessEquals(_contentLeft(tester), epsilon: 0.5),
      reason: 'the segmented starts the run at 412',
    );
    expect(
      tester.getTopLeft(_actions).dx,
      moreOrLessEquals(_contentLeft(tester), epsilon: 0.5),
      reason: 'the second run starts at the start, never the far edge',
    );
    expect(
      tester.getTopLeft(_actions).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_tableSegmented).dy),
      reason: 'the button takes the next run at 412',
    );
  });

  testWidgets('a Services toolbar too narrow for one run starts its second '
      'run at the start', (tester) async {
    await pumpGalleryPage(tester, const DataPage());
    final need =
        tester.getSize(_tableSegmented).width +
        tester.getSize(_actions).width +
        CloudySpace.s3;
    // The page's two s5 gutters beside a content width one pixel short of
    // both controls on one run.
    tester.view.physicalSize = Size(need + 2 * CloudySpace.s5 - 1, 915);
    await tester.pump();
    await settleGallery(tester, const Duration(milliseconds: 200));
    expect(
      tester.getTopLeft(_actions).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_tableSegmented).dy),
      reason: 'the button takes the next run',
    );
    expect(
      tester.getTopLeft(_actions).dx,
      moreOrLessEquals(_contentLeft(tester), epsilon: 0.5),
      reason: 'the next run starts at the start, never the far edge',
    );
  });

  testWidgets('the Build minutes card puts its ring after the text, left to '
      'right and right to left', (tester) async {
    for (final direction in TextDirection.values) {
      await pumpGalleryPage(tester, const DataPage(), direction: direction);
      final head = tester.getRect(find.text('Build minutes'));
      final ring = tester.getRect(find.byType(CloudyRing));
      final card = tester.getRect(
        find
            .ancestor(
              of: find.byType(CloudyRing),
              matching: find.byType(CloudyCard),
            )
            .first,
      );
      if (direction == TextDirection.ltr) {
        expect(head.left, lessThan(ring.left), reason: 'ltr: text, then ring');
        expect(
          ring.right,
          moreOrLessEquals(card.right - CloudySpace.s5, epsilon: 0.5),
          reason: 'ltr: the ring ends the card',
        );
        expect(
          head.left,
          moreOrLessEquals(card.left + CloudySpace.s5, epsilon: 0.5),
          reason: 'ltr: the text starts the card',
        );
      } else {
        expect(
          head.left,
          greaterThan(ring.left),
          reason: 'rtl: the text leads from the right, the ring ends left',
        );
        expect(
          ring.left,
          moreOrLessEquals(card.left + CloudySpace.s5, epsilon: 0.5),
          reason: 'rtl: the ring ends the card',
        );
        expect(
          head.right,
          moreOrLessEquals(card.right - CloudySpace.s5, epsilon: 0.5),
          reason: 'rtl: the text starts the card',
        );
      }
    }
  });

  testWidgets('a screen reader meets the Build minutes head before its ring, '
      'either direction', (tester) async {
    final handle = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      await pumpGalleryPage(tester, const DataPage(), direction: direction);
      final walk = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.getSemanticsData(),
      ];
      final head = walk.indexWhere(
        (data) => data.label == 'Build minutes' && data.value.isEmpty,
      );
      final ring = walk.indexWhere(
        (data) =>
            data.label == 'Build minutes' && data.value == '62 percent used',
      );
      expect(head, isNonNegative, reason: '${direction.name}: head node');
      expect(ring, isNonNegative, reason: '${direction.name}: ring node');
      expect(
        ring,
        greaterThan(head),
        reason: '${direction.name}: the head reads first',
      );
    }
    handle.dispose();
  });

  testWidgets('Loading and Failed drop the selection and leave no page of '
      'rows the table is not showing', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpGalleryPage(
      tester,
      const DataPage(),
      size: const Size(800, 1600),
    );
    // A selection made on page 2.
    await _tap(tester, _pageButton(2));
    await _tap(tester, _selectAll);
    expect(find.text('Actions (5)'), findsOneWidget, reason: 'five selected');

    Future<void> expectDropped(String state) async {
      expect(
        find.text('Actions'),
        findsOneWidget,
        reason: '$state: the plain label',
      );
      expect(
        tester.widget<CloudyButton>(_actions).onPressed,
        isNull,
        reason: '$state: the button is disabled',
      );
      expect(
        tester.widget<CloudyDataTable>(_table).selected,
        isEmpty,
        reason: '$state: the table holds no selection',
      );
      expect(
        find.byType(CloudyPagination),
        findsOneWidget,
        reason: '$state: the pager stays mounted',
      );
      expect(
        find.text('0 of 0 services'),
        findsOneWidget,
        reason: '$state: the pager offers no rows',
      );
      expect(
        _pageButton(2),
        findsNothing,
        reason: '$state: no page the table is not showing',
      );
      expect(
        tester.widget<CloudyPagination>(find.byType(CloudyPagination)).page,
        1,
        reason: '$state: the pager is on the one page it shows',
      );
      expect(
        tester
            .widget<CloudyButton>(find.byKey(const ValueKey('cloudyPagePrev')))
            .onPressed,
        isNull,
        reason: '$state: no earlier page to reach',
      );
      expect(
        tester
            .widget<CloudyButton>(find.byKey(const ValueKey('cloudyPageNext')))
            .onPressed,
        isNull,
        reason: '$state: no later page to reach',
      );
    }

    await _tap(tester, find.text('Failed'));
    await expectDropped('failed');
    // The current page stays a live target while unloaded; a tap on it must
    // not move the page Loaded comes back to.
    await _tap(tester, _pageButton(1));

    await _tap(tester, find.text('Loaded'));
    expect(find.text('Actions'), findsOneWidget, reason: 'loaded: plain label');
    expect(
      tester.widget<CloudyPagination>(find.byType(CloudyPagination)).page,
      2,
      reason: 'loaded: the page the user was on comes back',
    );
    expect(
      tester.widget<CloudyButton>(_actions).onPressed,
      isNull,
      reason: 'loaded: nothing came back selected',
    );
    expect(
      tester.widget<CloudyDataTable>(_table).selected,
      isEmpty,
      reason: 'loaded: nothing came back selected',
    );
    expect(
      _pageButton(2),
      findsOneWidget,
      reason: 'loaded: the pager offers its pages again',
    );

    await _tap(tester, find.text('Loading'));
    await expectDropped('loading');
    handle.dispose();
  });

  testWidgets('the state change fades the Actions label and the pager arrow '
      'to disabled instead of cutting', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpGalleryPage(
      tester,
      const DataPage(),
      size: const Size(800, 1600),
    );
    await _tap(tester, _pageButton(2));
    await _tap(tester, _selectAll);
    final palette = CloudyTokens.of(tester.element(_table)).palette;
    final before = tester.widget<Text>(find.text('Actions (5)')).style!.color;
    expect(before, palette.text2, reason: 'the secondary button at rest');

    // The failing tap is not settled past the tint it starts.
    await tester.ensureVisible(find.text('Failed'));
    await settleGallery(tester, const Duration(milliseconds: 200));
    await tester.tap(find.text('Failed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    final label = tester.widget<Text>(find.text('Actions')).style!.color;
    expect(label, isNot(palette.text2), reason: 'the tint left its rest');
    expect(
      label,
      isNot(palette.textDisabled),
      reason: 'the tint has not cut to disabled one frame in',
    );
    final arrow = tester
        .widget<IconTheme>(
          find
              .descendant(
                of: find.byKey(const ValueKey('cloudyPagePrev')),
                matching: find.byType(IconTheme),
              )
              .first,
        )
        .data
        .color;
    expect(arrow, isNot(palette.text2), reason: 'the arrow left its rest');
    expect(
      arrow,
      isNot(palette.textDisabled),
      reason: 'the arrow has not cut to disabled one frame in',
    );
    handle.dispose();
  });
}
