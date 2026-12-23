// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabs behaviour pins: semantics, the box ladder (fine, coarse, text
// scale), the row's own hairline, the ink's rest place, its transform-only
// slide on one curve, reduced motion, keyboard activation, the hover tint, the
// count chip, the focus ring and the Android hit ring. Every expected number
// is the web's (components.css "---- Tabs (underline) ----", `.tab-ink`, the
// coarse block's `.tab`), never read off the widget.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/spring_oracle.dart';

// The web's slide curve, written from `.tab-ink`'s transition.
const Cubic _webSlide = Cubic(0, 0.85, 0.35, 1);

const List<CloudyTab> _tabs = [
  CloudyTab('Overview'),
  CloudyTab('Activity', badge: '12'),
  CloudyTab('Settings'),
];

final Finder _ink = find.byKey(const ValueKey('cloudyTabsInk'));
final Finder _row = find.byType(CloudyTabs);
Finder _body(int i) => find.byKey(ValueKey('cloudyTabBody$i'));

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  TextScaler scaler = TextScaler.noScaling,
  bool reduce = false,
  double width = 420,
}) {
  // The platform is pinned under the app's own animated theme, so a re-pump
  // on a new platform lands in its first frame.
  return MaterialApp(
    theme: buildCloudyTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: scaler, disableAnimations: reduce),
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    ),
    home: Center(
      child: SizedBox(width: width, child: child),
    ),
  );
}

/// A row that keeps its own selection, the way an app wires it.
Widget _live({List<CloudyTab> tabs = _tabs, int initial = 0}) {
  var selected = initial;
  return StatefulBuilder(
    builder: (context, setState) => CloudyTabs(
      tabs: tabs,
      selectedIndex: selected,
      onSelected: (i) => setState(() => selected = i),
    ),
  );
}

void main() {
  testWidgets('each tab announces selected, its text and not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyTabs(tabs: _tabs, selectedIndex: 1, onSelected: (_) {})),
    );
    final active = tester.getSemantics(find.byType(CloudyPress).at(1));
    expect(active.flagsCollection.isSelected, Tristate.isTrue);
    expect(active.flagsCollection.isButton, isFalse);
    // The tab's accessible name is its text content, the badge included.
    expect(active.label, 'Activity 12');
    final rest = tester.getSemantics(find.byType(CloudyPress).at(0));
    expect(rest.flagsCollection.isSelected, Tristate.isFalse);
    expect(rest.label, 'Overview');
    handle.dispose();
  });

  testWidgets('a tab is 34.8 fine and 44 coarse, the row 1px taller', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // 9px padding + 14px x 1.2 line + 9px padding.
    await tester.pumpWidget(_app(_live()));
    expect(tester.getSize(_body(0)).height, closeTo(34.8, 0.01));
    expect(tester.getSize(_row).height, closeTo(35.8, 0.01));
    expect(tester.getSize(_row).width, 420);
    // The coarse block: 12px padding (40.8) floored at 44.
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(_app(_live(), platform: platform));
      expect(tester.getSize(_body(0)).height, 44, reason: platform.name);
      expect(tester.getSize(_row).height, 45, reason: platform.name);
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    handle.dispose();
  });

  testWidgets('the tab grows with the text scale', (tester) async {
    await tester.pumpWidget(
      _app(_live(), scaler: const TextScaler.linear(1.3)),
    );
    expect(tester.getSize(_body(0)).height, closeTo(14 * 1.3 * 1.2 + 18, 0.01));
    await tester.pumpWidget(
      _app(
        _live(),
        platform: TargetPlatform.iOS,
        scaler: const TextScaler.linear(2.5),
      ),
    );
    expect(tester.getSize(_body(0)).height, closeTo(14 * 2.5 * 1.2 + 24, 0.01));
  });

  testWidgets('the label sits inside 14px of side padding', (tester) async {
    await tester.pumpWidget(_app(_live()));
    final tab = tester.getRect(_body(0));
    final label = tester.getRect(find.text('Overview'));
    expect(label.left - tab.left, closeTo(14, 0.01));
    expect(tab.right - label.right, closeTo(14, 0.01));
    final style = tester
        .renderObject<RenderParagraph>(find.text('Overview'))
        .text
        .style!;
    expect(style.fontFamily, CloudyType.sansFamily);
    expect(style.fontSize, 14);
    expect(style.fontWeight, FontWeight.w500);
    expect(style.height, 1.2);
  });

  testWidgets('the row draws its own line-soft hairline across its width', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_live()));
    final size = tester.getSize(_row);
    expect(
      tester.renderObject(_row.first),
      paints..rect(
        rect: Rect.fromLTWH(0, size.height - 1, size.width, 1),
        color: cloudyMocha.lineSoft,
      ),
    );
  });

  testWidgets('the ink rests under the selected tab on the first frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(CloudyTabs(tabs: _tabs, selectedIndex: 1, onSelected: (_) {})),
    );
    final ink = tester.getRect(_ink);
    final tab = tester.getRect(_body(1));
    final row = tester.getRect(_row);
    expect(ink.left, closeTo(tab.left, 0.01));
    expect(ink.width, closeTo(tab.width, 0.01));
    expect(ink.height, closeTo(2, 0.01));
    // `bottom: -1px`: the ink lies over the row's hairline.
    expect(ink.bottom, closeTo(row.bottom, 0.01));
    final fill = tester.widget<DecoratedBox>(_ink);
    final decoration = fill.decoration as BoxDecoration;
    expect(decoration.color, cloudyMocha.accent);
    expect(decoration.borderRadius, CloudyRadii.pillAll);
  });

  testWidgets('the ink slides on its transform alone, position and length '
      'on one curve', (tester) async {
    await tester.pumpWidget(_app(_live()));
    final from = tester.getRect(_body(0));
    final to = tester.getRect(_body(1));
    final restSize = tester.renderObject<RenderBox>(_ink).size;

    await tester.tap(find.byType(CloudyPress).at(1));
    await tester.pump();
    for (final ms in [110, 220, 330]) {
      await tester.pump(const Duration(milliseconds: 110));
      final ink = tester.getRect(_ink);
      final e = _webSlide.transform(ms / 440);
      expect(
        ink.left,
        closeTo(from.left + (to.left - from.left) * e, 0.05),
        reason: 'position at ${ms}ms',
      );
      expect(
        ink.width,
        closeTo(from.width + (to.width - from.width) * e, 0.05),
        reason: 'length at ${ms}ms',
      );
      // The laid-out box never moves: the travel is the paint transform's.
      expect(
        tester.renderObject<RenderBox>(_ink).size,
        restSize,
        reason: 'layout at ${ms}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getRect(_ink).left, closeTo(to.left, 0.01));
    expect(tester.getRect(_ink).width, closeTo(to.width, 0.01));
  });

  testWidgets('android: the ink slides on the default spring, position and '
      'length together', (tester) async {
    await tester.pumpWidget(_app(_live(), platform: TargetPlatform.android));
    final from = tester.getRect(_body(0));
    final to = tester.getRect(_body(2));

    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    var elapsed = Duration.zero;
    for (final step in const [40, 40, 80, 80, 120]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final ink = tester.getRect(_ink);
      final reason = 'at ${elapsed.inMilliseconds}ms';
      expect(
        ink.left,
        closeTo(springLerp(m3Default, from.left, to.left, elapsed), 0.05),
        reason: reason,
      );
      expect(
        ink.width,
        closeTo(springLerp(m3Default, from.width, to.width, elapsed), 0.05),
        reason: reason,
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getRect(_ink).left, closeTo(to.left, 0.01));
    expect(tester.getRect(_ink).width, closeTo(to.width, 0.01));
  });

  testWidgets('a selection moved mid-slide starts from where the ink is', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_live()));
    final first = tester.getRect(_body(0));
    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    final midway = tester.getRect(_ink);
    expect(midway.left, greaterThan(first.left));

    await tester.tap(find.byType(CloudyPress).at(0));
    await tester.pump();
    expect(tester.getRect(_ink).left, closeTo(midway.left, 0.5));
    expect(tester.getRect(_ink).width, closeTo(midway.width, 0.5));
    await tester.pumpAndSettle();
    expect(tester.getRect(_ink).left, closeTo(first.left, 0.01));
  });

  testWidgets('reduced motion lands the ink at once', (tester) async {
    await tester.pumpWidget(_app(_live(), reduce: true));
    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    final to = tester.getRect(_body(2));
    expect(tester.getRect(_ink).left, closeTo(to.left, 0.01));
    expect(tester.getRect(_ink).width, closeTo(to.width, 0.01));
  });

  testWidgets('the ink follows live geometry with no slide', (tester) async {
    var scale = 1.0;
    var label = 'Overview';
    Future<void> pump() async {
      await tester.pumpWidget(
        _app(
          CloudyTabs(
            tabs: [CloudyTab(label), ..._tabs.skip(1)],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          scaler: TextScaler.linear(scale),
        ),
      );
      await tester.pump();
      final tab = tester.getRect(_body(0));
      expect(tester.getRect(_ink).left, closeTo(tab.left, 0.01));
      expect(tester.getRect(_ink).width, closeTo(tab.width, 0.01));
    }

    await pump();
    scale = 1.3;
    await pump();
    label = 'Overview and more';
    await pump();
  });

  testWidgets('a tap, Enter and Space report the index', (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(
      _app(
        CloudyTabs(
          tabs: _tabs,
          selectedIndex: 0,
          onSelected: picked.add,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(find.byType(CloudyPress).at(2));
    expect(picked, [0, 0, 2]);
  });

  testWidgets('hover tints the label text-2 over the tint duration and '
      'never squashes', (tester) async {
    await tester.pumpWidget(_app(_live()));
    Color? label(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color;
    expect(label('Settings'), cloudyMocha.text4);
    expect(label('Overview'), cloudyMocha.accentText);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(_body(2)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(label('Settings'), cloudyMocha.text2);
    final transform = tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(CloudyPress).at(2),
            matching: find.byType(Transform),
          ),
        )
        .transform;
    expect(transform.storage[0], 1);
  });

  testWidgets('the count chip is 10px on a 14px pill, quiet accent when '
      'selected', (tester) async {
    await tester.pumpWidget(
      _app(CloudyTabs(tabs: _tabs, selectedIndex: 0, onSelected: (_) {})),
    );
    final chip = find.byKey(const ValueKey('cloudyTabBadge1'));
    expect(tester.getSize(chip).height, closeTo(14, 0.01));
    expect(
      tester.getRect(find.text('12')).left - tester.getRect(chip).left,
      closeTo(5, 0.01),
    );
    // The gap from the label is the tab's own 8px.
    expect(
      tester.getRect(chip).left - tester.getRect(find.text('Activity')).right,
      closeTo(8, 0.01),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text('12'))
        .text
        .style!;
    expect(style.fontSize, 10);
    expect(style.fontWeight, FontWeight.w500);
    expect(style.fontFamily, CloudyType.sansFamily);
    expect(style.color, cloudyMocha.text3);
    BoxDecoration deco() =>
        tester.widget<Container>(chip).decoration! as BoxDecoration;
    expect(deco().color, cloudyMocha.surface2);
    expect(deco().borderRadius, CloudyRadii.pillAll);

    await tester.pumpWidget(
      _app(CloudyTabs(tabs: _tabs, selectedIndex: 1, onSelected: (_) {})),
    );
    expect(deco().color, cloudyMocha.accentQuiet);
    expect(
      tester.renderObject<RenderParagraph>(find.text('12')).text.style!.color,
      cloudyMocha.accentText,
    );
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
    await tester.pumpWidget(
      _app(
        CloudyTabs(
          tabs: _tabs,
          selectedIndex: 0,
          onSelected: (_) {},
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getSize(_body(0));
    final ring = find.ancestor(
      of: _body(0),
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
        // A square tab keeps a square outline, as Chrome paints it.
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
    expect(tester.widget<Container>(_body(0)).decoration, isNull);
  });

  testWidgets('android: a tab takes a tap in its 48 ring under the router; '
      'iOS keeps the box', (tester) async {
    final picked = <int>[];
    await expectAndroidRing(
      tester,
      build: () =>
          CloudyTabs(tabs: _tabs, selectedIndex: 1, onSelected: picked.add),
      box: _body(0),
      height: CloudyControls.minTarget,
      count: () => picked.length,
    );
    expect(picked, everyElement(0));
  });
}
