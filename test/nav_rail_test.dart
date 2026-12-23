// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyNavRail behaviour pins: row semantics, the column and list geometry
// (fine, coarse), the row colours and the band, the dot marker growing and
// shrinking on one frame, reduced motion, the 66px rail and the animated fold
// on the web's own measured frames, the label crossfade on its own clock, the
// focus ring and the Android hit ring. Every expected number is the web's
// (components.css "---- Sidebar nav ----", "---- Rail collapse ----", the
// geometry block, the coarse block's `.nav-item`, references/shells.md
// "Sidebar"), never read off the widget.
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

// The web's two easings, written from tokens.css.
const Cubic _webEase = Cubic(0.2, 0, 0, 1);
const Cubic _webEaseOut = Cubic(0.16, 1, 0.3, 1);

const List<CloudyNavGroup> _groups = [
  CloudyNavGroup(
    label: 'Foundation',
    items: [
      CloudyNavItem('Colors'),
      CloudyNavItem('Typography'),
      CloudyNavItem('Motion'),
    ],
  ),
  CloudyNavGroup(
    label: 'Components',
    items: [CloudyNavItem('Buttons', icon: CloudyIcons.grid)],
  ),
];

final Finder _rail = find.byKey(const ValueKey('cloudyNavRail'));
Finder _row(int i) => find.byKey(ValueKey('cloudyNavRow$i'));
Finder _dot(int i) => find.byKey(ValueKey('cloudyNavDot$i'));
Finder _groupLabel(int g) => find.byKey(ValueKey('cloudyNavGroupLabel$g'));

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
  Brightness brightness = Brightness.dark,
}) {
  // The platform is pinned under the app's own animated theme, so a re-pump
  // on a new platform lands in its first frame.
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    ),
    home: Align(
      alignment: Alignment.topLeft,
      // A loose 600px slot: the column fills it on its own.
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 600),
        child: child,
      ),
    ),
  );
}

/// A rail that keeps its own selection and fold, the way an app wires it.
class _Live extends StatefulWidget {
  /// Constructs the live rail.
  // ignore: unnecessary_type_name_in_constructor
  const _Live({this.initial = 0, this.collapsed = false});

  final int? initial;
  final bool collapsed;

  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late int? selected = widget.initial;
  late bool collapsed = widget.collapsed;

  void fold() => setState(() => collapsed = !collapsed);

  @override
  Widget build(BuildContext context) => CloudyNavRail(
    groups: _groups,
    selectedIndex: selected,
    onSelected: (i) => setState(() => selected = i),
    collapsed: collapsed,
  );
}

_LiveState _live(WidgetTester tester) =>
    tester.state<_LiveState>(find.byType(_Live));

BoxDecoration _deco(WidgetTester tester, Finder f) =>
    tester.widget<Container>(f).decoration! as BoxDecoration;

Color? _labelColor(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color;

double _opacity(WidgetTester tester, Finder f) {
  var o = 1.0;
  for (final e in tester.widgetList<Opacity>(
    find.ancestor(of: f, matching: find.byType(Opacity)),
  )) {
    o *= e.opacity;
  }
  return o;
}

void main() {
  testWidgets('rows are buttons; the active one announces selected', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const _Live(initial: 1)));
    final active = tester.getSemantics(find.byType(CloudyPress).at(1));
    expect(active.flagsCollection.isButton, isTrue);
    expect(active.flagsCollection.isSelected, Tristate.isTrue);
    expect(active.label, 'Typography');
    final rest = tester.getSemantics(find.byType(CloudyPress).at(0));
    expect(rest.flagsCollection.isSelected, Tristate.isFalse);
    expect(rest.label, 'Colors');
    // The caps are painted; the authored label is announced.
    expect(find.text('FOUNDATION'), findsOneWidget);
    expect(find.bySemanticsLabel('Foundation'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the column is 252 on surface-1 with a line-soft right edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Live()));
    expect(tester.getSize(_rail).width, 252);
    // `height: 100vh`: the column fills the slot it is given.
    expect(tester.getSize(_rail).height, 600);
    final deco = tester.widget<DecoratedBox>(_rail).decoration as BoxDecoration;
    expect(deco.color, cloudyMocha.surface1);
    expect(deco.border, Border(right: BorderSide(color: cloudyMocha.lineSoft)));
  });

  testWidgets('the list: label 26 at 12px, rows 34 x 227 two apart, groups '
      '12 apart, the dot at 20px', (tester) async {
    await tester.pumpWidget(_app(const _Live()));
    final rail = tester.getRect(_rail);
    final label = tester.getRect(_groupLabel(0));
    // `.sidebar { padding: 16px 0 }`, `.sidebar-nav { padding: 0 12px }`.
    expect(label.top - rail.top, closeTo(16, 0.01));
    expect(label.left - rail.left, closeTo(12, 0.01));
    expect(label.height, closeTo(26, 0.01));
    expect(label.width, closeTo(227, 0.01));
    // `.nav-group-label { padding: 0 8px }`: its text lands on the dots' 20px.
    expect(
      tester.getRect(find.text('FOUNDATION')).left - rail.left,
      closeTo(20, 0.01),
    );
    final rows = [for (var i = 0; i < 4; i++) tester.getRect(_row(i))];
    expect(rows[0].top - label.bottom, closeTo(2, 0.01));
    for (final r in rows) {
      expect(r.left - rail.left, closeTo(12, 0.01));
      expect(r.width, closeTo(227, 0.01));
      expect(r.height, closeTo(34, 0.01));
    }
    expect(rows[1].top - rows[0].bottom, closeTo(2, 0.01));
    // `.nav-group { margin-bottom: 12px }`, then the next label.
    expect(
      tester.getRect(_groupLabel(1)).top - rows[2].bottom,
      closeTo(12, 0.01),
    );
    final dot = tester.getRect(_dot(1));
    expect(dot.left - rail.left, closeTo(20, 0.01));
    expect(dot.size, const Size(6, 6));
    expect(dot.center.dy, closeTo(rows[1].center.dy, 0.01));
    expect(tester.getRect(_dot(0)).size, const Size(6, 16));
    // The label 8px past the dot; with a glyph, the 14px glyph comes first.
    expect(
      tester.getRect(find.text('Typography')).left - dot.right,
      closeTo(8, 0.01),
    );
    final glyph = tester.getRect(
      find.descendant(of: _row(3), matching: find.byType(CloudyIcon)),
    );
    expect(glyph.size, const Size(14, 14));
    expect(glyph.left - tester.getRect(_dot(3)).right, closeTo(8, 0.01));
    expect(
      tester.getRect(find.text('Buttons')).left - glyph.right,
      closeTo(8, 0.01),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text('Typography'))
        .text
        .style!;
    expect(style.fontFamily, CloudyType.sansFamily);
    expect(style.fontSize, 14);
    expect(style.height, 1);
    expect(style.fontWeight, FontWeight.w400);
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('Colors'))
          .text
          .style!
          .fontWeight,
      FontWeight.w500,
    );
  });

  testWidgets('rows floor at 44 on a coarse pointer', (tester) async {
    final handle = tester.ensureSemantics();
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(_app(const _Live(), platform: platform));
      expect(tester.getSize(_row(0)).height, 44, reason: platform.name);
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    handle.dispose();
  });

  testWidgets('rest, hover and active paint the web colours', (tester) async {
    await tester.pumpWidget(_app(const _Live()));
    const p = cloudyMocha;
    // Active: text on the accent-quiet band, the dot accent with its glow.
    expect(_labelColor(tester, 'Colors'), p.text);
    expect(_deco(tester, _row(0)).color, p.accentQuiet);
    final activeDot =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyNavDotFill0')),
                )
                .decoration!
            as BoxDecoration;
    expect(activeDot.color, p.accent);
    expect(activeDot.boxShadow, [p.accentGlow]);
    expect(activeDot.borderRadius, CloudyRadii.pillAll);
    // Rest: text-3, no band, a text-4 dot.
    expect(_labelColor(tester, 'Motion'), p.text3);
    expect(_deco(tester, _row(2)).color, const Color(0x00000000));
    final restDot =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyNavDotFill2')),
                )
                .decoration!
            as BoxDecoration;
    expect(restDot.color, p.text4);
    // Hover, settled over the tint: text-2 on surface-2, a text-3 dot.
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(_row(2)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_labelColor(tester, 'Motion'), p.text2);
    expect(_deco(tester, _row(2)).color, p.surface2);
    final hoverDot =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyNavDotFill2')),
                )
                .decoration!
            as BoxDecoration;
    expect(hoverDot.color, p.text3);
    // The active row keeps its band and text under the pointer.
    await gesture.moveTo(tester.getCenter(_row(0)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_labelColor(tester, 'Colors'), p.text);
    expect(_deco(tester, _row(0)).color, p.accentQuiet);
    expect(_deco(tester, _row(0)).borderRadius, CloudyRadii.all);
  });

  testWidgets('the glyph dims at rest and goes full on the active row', (
    tester,
  ) async {
    final glyph = find.descendant(
      of: _row(3),
      matching: find.byType(CloudyIcon),
    );
    for (final (brightness, dim) in [
      (Brightness.dark, 0.7),
      (Brightness.light, 0.9),
    ]) {
      await tester.pumpWidget(
        _app(
          KeyedSubtree(key: UniqueKey(), child: const _Live()),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _opacity(tester, glyph),
        closeTo(dim, 0.001),
        reason: '$brightness',
      );
      await tester.tap(_row(3));
      await tester.pumpAndSettle();
      expect(_opacity(tester, glyph), closeTo(1, 0.001), reason: '$brightness');
    }
  });

  testWidgets('the dot grows and the leaving dot shrinks on the same frame '
      'over the near clock', (tester) async {
    await tester.pumpWidget(_app(const _Live()));
    await tester.tap(_row(2));
    await tester.pump();
    await tester.pump(CloudyMotion.near ~/ 2);
    final growing = tester.getSize(_dot(2)).height;
    final shrinking = tester.getSize(_dot(0)).height;
    expect(growing, greaterThan(6));
    expect(growing, lessThan(16));
    // One clock and one curve: the two move as mirror images.
    expect(growing + shrinking, closeTo(22, 0.01));
    await tester.pump(CloudyMotion.near);
    expect(tester.getSize(_dot(2)), const Size(6, 16));
    expect(tester.getSize(_dot(0)), const Size(6, 6));
  });

  testWidgets('android: the dots grow and shrink on the fast spring', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const _Live(), platform: TargetPlatform.android),
    );
    await tester.tap(_row(2));
    await tester.pump();
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final x = springAt(m3Fast, elapsed);
      final ms = elapsed.inMilliseconds;
      expect(
        tester.getSize(_dot(2)).height,
        closeTo(6 + 10 * x, 1e-6),
        reason: 'growing at ${ms}ms',
      );
      expect(
        tester.getSize(_dot(0)).height,
        closeTo(16 - 10 * x, 1e-6),
        reason: 'shrinking at ${ms}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getSize(_dot(2)), const Size(6, 16));
  });

  testWidgets('reduced motion snaps the dot and keeps its colour fade', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Live(), reduce: true));
    await tester.tap(_row(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.getSize(_dot(2)), const Size(6, 16));
    await tester.pump(CloudyMotion.tint ~/ 2);
    final fill =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyNavDotFill2')),
                )
                .decoration!
            as BoxDecoration;
    expect(fill.color, isNot(cloudyMocha.accent));
    await tester.pump(CloudyMotion.tint);
    final settled =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyNavDotFill2')),
                )
                .decoration!
            as BoxDecoration;
    expect(settled.color, cloudyMocha.accent);
  });

  testWidgets('the rail is 66 wide: 40px rows at 12.5, dots dead centre, '
      'labels faded but kept in layout', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const _Live(collapsed: true)));
    await tester.pumpAndSettle();
    final rail = tester.getRect(_rail);
    expect(rail.width, 66);
    for (var i = 0; i < 4; i++) {
      final row = tester.getRect(_row(i));
      expect(row.left - rail.left, closeTo(12.5, 0.01));
      expect(row.width, closeTo(40, 0.01));
      // 12.5 margin + 17 padding: the dot's centre on the 65px content's.
      expect(tester.getRect(_dot(i)).left - rail.left, closeTo(29.5, 0.01));
      expect(tester.getSize(_dot(i)), const Size(6, 6));
    }
    // The active row keeps its band as the rail's mark.
    expect(_deco(tester, _row(0)).color, cloudyMocha.accentQuiet);
    expect(tester.getSize(_groupLabel(0)).height, closeTo(26, 0.01));
    expect(_opacity(tester, find.text('FOUNDATION')), 0);
    expect(_opacity(tester, find.text('Typography')), 0);
    // A folded group label leaves the tree; a row keeps its name.
    expect(find.bySemanticsLabel('Foundation'), findsNothing);
    expect(
      tester.getSemantics(find.byType(CloudyPress).at(1)).label,
      'Typography',
    );
    handle.dispose();
  });

  testWidgets('the fold runs the web exit: 105.5 at 60ms, 69.8 at 120ms, '
      'every row on the same number', (tester) async {
    await tester.pumpWidget(_app(const _Live()));
    _live(tester).fold();
    await tester.pump();
    // shells.md, measured in Chrome: "the column reads 105.5px at 60ms and
    // 69.8 at 120ms of a 156ms fold".
    for (final (ms, measured) in [(60, 105.5), (120, 69.8)]) {
      await tester.pump(const Duration(milliseconds: 60));
      final w = tester.getSize(_rail).width;
      expect(w, closeTo(measured, 1.5), reason: 'web frame at ${ms}ms');
      expect(
        w,
        closeTo(252 - 186 * _webEase.transform(ms / 156), 0.05),
        reason: '--ease at ${ms}ms',
      );
      final e = (w - 66) / 186;
      expect(
        tester.getSize(_row(0)).width,
        closeTo(40 + 187 * e, 0.05),
        reason: 'row at ${ms}ms',
      );
      expect(
        tester.getRect(_row(0)).left - tester.getRect(_rail).left,
        closeTo(12 * e + 12.5 * (1 - e), 0.05),
        reason: 'row inset at ${ms}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getSize(_rail).width, 66);
  });

  testWidgets('expanding is the entrance: --dur-far on ease-out', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Live(collapsed: true)));
    await tester.pumpAndSettle();
    _live(tester).fold();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getSize(_rail).width,
      closeTo(66 + 186 * _webEaseOut.transform(100 / 260), 0.05),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_rail).width, 252);
  });

  testWidgets('android: expanding rides the default spring, held at 252; '
      'the labels keep their clock; the fold keeps the web exit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const _Live(collapsed: true), platform: TargetPlatform.android),
    );
    await tester.pumpAndSettle();
    _live(tester).fold();
    await tester.pump();
    var elapsed = Duration.zero;
    for (final step in const [45, 45, 90, 90]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final ms = elapsed.inMilliseconds;
      expect(
        tester.getSize(_rail).width,
        closeTo(66 + 186 * math.min(1, springAt(m3Default, elapsed)), 0.05),
        reason: 'width at ${ms}ms',
      );
      expect(
        _opacity(tester, find.text('Typography')),
        closeTo(_webEaseOut.transform(math.min(1, ms / 180)), 0.001),
        reason: 'label at ${ms}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getSize(_rail).width, 252);

    _live(tester).fold();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      tester.getSize(_rail).width,
      closeTo(252 - 186 * _webEase.transform(60 / 156), 0.05),
    );
  });

  for (final os in [false, true]) {
    testWidgets('labels crossfade on their own clock: out at 108ms, in at '
        '180ms; reduced motion snaps the width and keeps the fade'
        '${os ? ' (the OS flag)' : ''}', (tester) async {
      if (os) osRemoveAnimations(tester);
      await tester.pumpWidget(_app(const _Live(), reduce: true));
      _live(tester).fold();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.getSize(_rail).width, 66);
      await tester.pump(const Duration(milliseconds: 53));
      final mid = _opacity(tester, find.text('Typography'));
      expect(mid, greaterThan(0.05));
      expect(mid, lessThan(0.95));
      await tester.pump(const Duration(milliseconds: 60));
      expect(_opacity(tester, find.text('Typography')), 0);

      _live(tester).fold();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(_opacity(tester, find.text('Typography')), lessThan(1));
      await tester.pump(const Duration(milliseconds: 70));
      expect(_opacity(tester, find.text('Typography')), 1);
    });
  }

  testWidgets('the column answers intrinsic sizing, as a table cell or an '
      'IntrinsicWidth asks it to', (tester) async {
    await tester.pumpWidget(
      _app(
        IntrinsicWidth(
          child: CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_rail).width, 252);
  });

  testWidgets('a tap, Enter and Space report the row index', (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(
      _app(
        CloudyNavRail(
          groups: _groups,
          selectedIndex: 0,
          onSelected: picked.add,
        ),
      ),
    );
    await tester.tap(_row(3));
    tester
        .widget<CloudyPress>(find.byType(CloudyPress).at(1))
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(picked, [3, 1, 1]);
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
    await tester.pumpWidget(_app(const _Live()));
    tester
        .widget<CloudyPress>(find.byType(CloudyPress).at(1))
        .focusNode
        .requestFocus();
    await tester.pumpAndSettle();
    final box = tester.getSize(_row(1));
    final ring = find.ancestor(of: _row(1), matching: find.byType(CustomPaint));
    expect(
      tester.renderObject(ring.first),
      paints
        // The keyline is a 1px ring outside the box, never a fill under it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            const Radius.circular(CloudyRadii.r1 + 1),
          ),
          inner: RRect.fromRectAndRadius(
            Offset.zero & box,
            const Radius.circular(CloudyRadii.r1),
          ),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            const Radius.circular(CloudyRadii.r1 + 5),
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            const Radius.circular(CloudyRadii.r1 + 3),
          ),
          color: cloudyMocha.accent,
        ),
    );
    expect(_deco(tester, _row(1)).boxShadow, isNull);
  });

  testWidgets('android: a row takes a tap in its 48 ring under the router; '
      'iOS keeps the box', (tester) async {
    final picked = <int>[];
    await expectAndroidRing(
      tester,
      // One row, so the ring below it reaches no neighbour's.
      build: () => SizedBox(
        height: 200,
        child: CloudyNavRail(
          groups: const [
            CloudyNavGroup(items: [CloudyNavItem('Colors')]),
          ],
          selectedIndex: null,
          onSelected: picked.add,
        ),
      ),
      box: _row(0),
      height: CloudyControls.minTarget,
      count: () => picked.length,
    );
    expect(picked, everyElement(0));
  });
}
