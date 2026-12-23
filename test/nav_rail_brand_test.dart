// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyNavRail's head and row badge: `.sidebar-logo`, `.sona`, `.logo-name`,
// `.sidebar-collapse` and `.nav-badge` (components.css "---- Sidebar nav ----"
// and the geometry block after "---- Rail collapse ----"; references/shells.md
// "Sidebar"). Every expected number is Chrome's, measured on the reference
// sheet's sidebar open and folded on 2026-11-07 (1400x900, both themes), or
// derived from the same block's `--rail` formulas where a value sits mid-fold
// or on a coarse pointer. The folded mark is 28, `.sidebar-logo .sona`'s
// `calc(28px + 8px * var(--rail))`, centred under the collapse button.
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart'
    show ClipRectLayer, RenderBox, RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/oklab.dart';
import 'helpers/os_flags.dart';

const Cubic _webEase = Cubic(0.2, 0, 0, 1);

const List<CloudyNavGroup> _groups = [
  CloudyNavGroup(
    label: 'Foundation',
    items: [
      CloudyNavItem('Colors'),
      CloudyNavItem('Inputs', badge: '4'),
    ],
  ),
];

/// Two rows and no group label: 82 of list.
const List<CloudyNavGroup> _twoRows = [
  CloudyNavGroup(items: [CloudyNavItem('Colors'), CloudyNavItem('Inputs')]),
];

/// More rows than a 600px column holds.
final List<CloudyNavGroup> _longGroups = [
  CloudyNavGroup(items: [for (var i = 0; i < 40; i++) CloudyNavItem('Row $i')]),
];

final Finder _rail = find.byKey(const ValueKey('cloudyNavRail'));
final Finder _head = find.byKey(const ValueKey('cloudyNavBrand'));
final Finder _name = find.byKey(const ValueKey('cloudyNavBrandName'));
final Finder _collapse = find.byKey(const ValueKey('cloudyNavCollapse'));
final Finder _collapseGlyph = find.byKey(
  const ValueKey('cloudyNavCollapseGlyph'),
);
Finder _row(int i) => find.byKey(ValueKey('cloudyNavRow$i'));
Finder _badge(int i) => find.byKey(ValueKey('cloudyNavBadge$i'));
Finder _dot(int i) => find.byKey(ValueKey('cloudyNavDot$i'));
final Finder _mark = find.byType(CloudySona);
final Finder _link = find.byKey(const ValueKey('cloudyNavBrandLink'));

Finder _nearestClip(Finder of) =>
    find.ancestor(of: of, matching: find.byType(ClipRect)).first;

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
  Brightness brightness = Brightness.dark,
  TextDirection direction = TextDirection.ltr,
  TextScaler textScaler = TextScaler.noScaling,
  bool router = false,
}) {
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    builder: (context, child) {
      final app = Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduce, textScaler: textScaler),
          child: Theme(
            data: Theme.of(context).copyWith(platform: platform),
            child: child!,
          ),
        ),
      );
      return router ? CloudyHitAreaRouter(child: app) : app;
    },
    home: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 600),
        child: child,
      ),
    ),
  );
}

/// A rail holding its own fold, with a brand and the chevron.
class _Live extends StatefulWidget {
  // A named type reads as the rest of the package's widgets do.
  // ignore: unnecessary_type_name_in_constructor
  const _Live({
    this.collapsed = false,
    this.onPressed,
    this.groups = _groups,
    this.name = 'Acme',
    this.brand = true,
    this.chevron = true,
    this.onChanged,
    this.image,
  });

  final bool collapsed;
  final VoidCallback? onPressed;
  final ImageProvider? image;
  final List<CloudyNavGroup> groups;
  final String name;
  final bool brand;
  final bool chevron;
  final ValueChanged<bool>? onChanged;

  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late bool collapsed = widget.collapsed;

  @override
  void didUpdateWidget(_Live oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collapsed != widget.collapsed) collapsed = widget.collapsed;
  }

  @override
  Widget build(BuildContext context) => CloudyNavRail(
    groups: widget.groups,
    selectedIndex: 0,
    onSelected: (_) {},
    collapsed: collapsed,
    brand: widget.brand
        ? CloudyNavBrand(
            name: widget.name,
            onPressed: widget.onPressed,
            image: widget.image,
          )
        : null,
    onCollapsedChanged: widget.chevron
        ? (v) {
            widget.onChanged?.call(v);
            setState(() => collapsed = v);
          }
        : null,
  );
}

double _opacity(WidgetTester tester, Finder f) {
  var o = 1.0;
  for (final e in tester.widgetList<Opacity>(
    find.ancestor(of: f, matching: find.byType(Opacity)),
  )) {
    o *= e.opacity;
  }
  return o;
}

double _glyphAngle(WidgetTester tester) {
  final m = tester.widget<Transform>(_collapseGlyph).transform;
  // A rotation by a about the box's centre: storage[0] is cos a, [1] sin a.
  return math.atan2(m.storage[1], m.storage[0]);
}

double _glyphTurn(WidgetTester tester) => _glyphAngle(tester).abs();

/// The fold's number, read off the column's width.
double _railOf(WidgetTester tester) => (tester.getSize(_rail).width - 66) / 186;

/// Taps the chevron and stops [ms] into the fold.
Future<double> _midFold(WidgetTester tester, {int ms = 60}) async {
  await tester.tap(_collapse);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  final rail = _railOf(tester);
  expect(rail, inExclusiveRange(0.01, 0.99));
  return rail;
}

void main() {
  group('the head', () {
    testWidgets("open: the mark, the name and the chevron on Chrome's boxes", (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      expect(tester.getRect(_mark), const Rect.fromLTWH(16, 16, 36, 36));
      expect(tester.getTopLeft(_name), const Offset(60, 24));
      expect(tester.getSize(_name).height, 20);
      expect(tester.getRect(_collapse), const Rect.fromLTWH(209, 17, 26, 26));
      expect(
        tester.getRect(_collapseGlyph),
        const Rect.fromLTWH(215, 23, 14, 14),
      );
      // 16 of padding, the row's 36 + 16, its 1px rule and 12 of margin.
      expect(tester.getRect(_head), const Rect.fromLTWH(0, 16, 251, 53));
      // The group label's 26 + 2, then the first row: 81 + 28.
      expect(tester.getTopLeft(_row(0)), const Offset(12, 109));
    });

    testWidgets('the name is 600 16/20 at -0.32, on text', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      final style = tester.widget<Text>(_name).style!;
      expect(style.fontSize, 16);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.height, 1.25);
      expect(style.letterSpacing, closeTo(-0.32, 1e-9));
      expect(style.color, cloudyMocha.text);
    });

    testWidgets('folded: the chevron above a 28 mark, the rule gone', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live(collapsed: true)));
      expect(tester.getRect(_collapse), const Rect.fromLTWH(20, 16, 26, 26));
      expect(tester.getRect(_mark), const Rect.fromLTWH(19, 50, 28, 28));
      // Both sit on the column's 33 line.
      expect(tester.getCenter(_mark).dx, tester.getCenter(_collapse).dx);
      // 16 + 34 + 28 + 16 + 1 + 12, then the group label's 28.
      expect(tester.getTopLeft(_row(0)).dy, 135);
      expect(_opacity(tester, _name), 0);
      final rule = tester.widget<Container>(_head).decoration! as BoxDecoration;
      expect((rule.border! as Border).bottom.color.a, 0);
      expect(_glyphTurn(tester), closeTo(math.pi, 1e-9));
    });

    testWidgets('the rule is line-soft open', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      final rule = tester.widget<Container>(_head).decoration! as BoxDecoration;
      expect((rule.border! as Border).bottom.color, cloudyMocha.lineSoft);
      expect((rule.border! as Border).bottom.width, 1);
      expect(_glyphTurn(tester), closeTo(0, 1e-9));
    });

    testWidgets('no chevron reserves no slot: the head is the plain row', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(chevron: false, name: 'x' * 60)));
      expect(_collapse, findsNothing);
      // The name clips at the row's own 16 inset, not at the chevron's slot.
      final clip = find.ancestor(of: _name, matching: find.byType(ClipRect));
      expect(tester.getRect(clip.first).right, 235);
      await tester.pumpWidget(
        _app(const _Live(chevron: false, collapsed: true)),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_mark), const Rect.fromLTWH(19, 16, 28, 28));
    });

    testWidgets('no brand and no chevron draws the rail it always drew', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live(brand: false, chevron: false)));
      expect(_head, findsNothing);
      expect(_mark, findsNothing);
      // 16 of padding, then the group label's 28.
      expect(tester.getTopLeft(_row(0)), const Offset(12, 44));
    });

    testWidgets('a chevron with no brand keeps its box, with no mark', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live(brand: false)));
      expect(_mark, findsNothing);
      expect(tester.getRect(_collapse), const Rect.fromLTWH(209, 17, 26, 26));
      await tester.pumpWidget(_app(const _Live(brand: false, collapsed: true)));
      await tester.pumpAndSettle();
      expect(tester.getRect(_collapse), const Rect.fromLTWH(20, 16, 26, 26));
      // The mark's 28 stays empty, so the rows sit where a brand leaves them.
      expect(tester.getTopLeft(_row(0)).dy, 135);
    });

    testWidgets('a long name clips short of the chevron, on one line', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(name: 'x' * 60)));
      final clip = find.ancestor(of: _name, matching: find.byType(ClipRect));
      // The slot's edge: 251 - 16 - 26 - 8.
      expect(tester.getRect(clip.first).right, 201);
      expect(tester.getRect(_head).height, 53);
      expect(tester.widget<Text>(_name).softWrap, isFalse);
    });

    testWidgets('the mid-fold head stays on the --rail line', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final width = tester.getSize(_rail).width;
      final rail = (width - 66) / 186;
      expect(rail, inExclusiveRange(0.01, 0.99));
      expect(tester.getSize(_mark).width, closeTo(28 + 8 * rail, 1e-6));
      expect(tester.getTopLeft(_mark).dx, closeTo(16 + 3 * (1 - rail), 1e-6));
      expect(tester.getTopLeft(_collapse).dy, closeTo(16 + rail, 1e-6));
      expect(_glyphTurn(tester), closeTo(math.pi * (1 - rail), 1e-6));
    });

    testWidgets("the name fades on the labels' clock, the mark never", (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      expect(
        _opacity(tester, _name),
        closeTo(1 - _webEase.transform(0.5), 1e-3),
      );
      expect(_opacity(tester, _mark), 1);
    });

    testWidgets('the head stays put while the list scrolls under it', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(groups: _longGroups)));
      final head = tester.getRect(_head);
      final row = tester.getTopLeft(_row(0));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_head), head);
      expect(tester.getTopLeft(_row(0)).dy, lessThan(row.dy));
    });

    testWidgets("reduced motion snaps the head and keeps the name's fade", (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live(), reduce: true));
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(_mark), const Size(28, 28));
      expect(tester.getRect(_collapse), const Rect.fromLTWH(20, 16, 26, 26));
      await tester.pump(const Duration(milliseconds: 54));
      expect(_opacity(tester, _name), inExclusiveRange(0, 1));
    });

    testWidgets('a coarse pointer floors the chevron at 44 on the same '
        'formulas', (tester) async {
      await tester.pumpWidget(
        _app(const _Live(), platform: TargetPlatform.android),
      );
      // --cbtn 44: slot 52, rise 8, the top inset max(0, 28 - 44) / 2 = 0.
      expect(tester.getRect(_collapse), const Rect.fromLTWH(191, 16, 44, 44));
      expect(tester.getRect(_mark), const Rect.fromLTWH(16, 24, 36, 36));
      await tester.pumpWidget(
        _app(const _Live(collapsed: true), platform: TargetPlatform.android),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_collapse), const Rect.fromLTWH(11, 16, 44, 44));
      expect(tester.getRect(_mark), const Rect.fromLTWH(19, 68, 28, 28));
    });

    testWidgets('the chevron meets the tap floor', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const _Live(), platform: TargetPlatform.iOS),
      );
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('android: the chevron takes a tap in its 48 ring under the '
        'router; iOS keeps the box', (tester) async {
      final asked = <bool>[];
      await expectAndroidRing(
        tester,
        build: () => SizedBox(
          height: 200,
          child: CloudyNavRail(
            groups: const [],
            selectedIndex: null,
            onSelected: (_) {},
            onCollapsedChanged: asked.add,
          ),
        ),
        box: _collapse,
        height: CloudyControls.minTarget,
        count: () => asked.length,
      );
    });
  });

  group('the chevron', () {
    testWidgets('it rests in text-4 and hovers text-2 on surface-2', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      Color glyph() => tester
          .widget<IconTheme>(
            find
                .ancestor(
                  of: find.byType(CloudyIcon),
                  matching: find.byType(IconTheme),
                )
                .first,
          )
          .data
          .color!;
      final box = find.descendant(
        of: _collapse,
        matching: find.byKey(const ValueKey('cloudyNavCollapseBox')),
      );
      expect(glyph(), cloudyMocha.text4);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_collapse));
      addTearDown(mouse.removePointer);
      await tester.pumpAndSettle();
      expect(glyph(), cloudyMocha.text2);
      final deco = tester.widget<Container>(box).decoration! as BoxDecoration;
      expect(deco.color, cloudyMocha.surface2);
      expect(deco.borderRadius, CloudyRadii.all);
    });

    testWidgets('a tap, Enter and Space ask for the other state; the app '
        'owns it', (tester) async {
      final asked = <bool>[];
      await tester.pumpWidget(
        _app(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            onCollapsedChanged: asked.add,
          ),
        ),
      );
      await tester.tap(_collapse);
      await tester.pumpAndSettle();
      expect(asked, [true]);
      // Unmoved: the app kept `collapsed`.
      expect(tester.getSize(_rail).width, 252);
      Focus.of(tester.element(_collapseGlyph)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(asked, [true, true, true]);
    });

    testWidgets('a folded rail asks to open', (tester) async {
      final asked = <bool>[];
      await tester.pumpWidget(
        _app(_Live(collapsed: true, onChanged: asked.add)),
      );
      await tester.tap(_collapse);
      await tester.pumpAndSettle();
      expect(asked, [false]);
      expect(tester.getSize(_rail).width, 252);
    });

    testWidgets('it announces a button with its label and expanded state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const _Live()));
      expect(
        tester.getSemantics(_collapse),
        isSemantics(
          label: 'Collapse sidebar',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          isExpanded: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      await tester.tap(_collapse);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_collapse),
        isSemantics(
          label: 'Expand sidebar',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          isExpanded: false,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets("the labels are the app's", (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            onCollapsedChanged: (_) {},
            collapseLabel: 'Fold',
            expandLabel: 'Unfold',
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      await tester.pump();
      expect(tester.getSemantics(_collapse).label, 'Fold');
      await tester.pumpWidget(
        _app(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            collapsed: true,
            onCollapsedChanged: (_) {},
            collapseLabel: 'Fold',
            expandLabel: 'Unfold',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_collapse).label, 'Unfold');
      handle.dispose();
    });
  });

  group('the brand link', () {
    testWidgets('onPressed makes the mark and the name one link', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var pressed = 0;
      await tester.pumpWidget(_app(_Live(onPressed: () => pressed++)));
      await tester.tap(_mark);
      await tester.tap(_name);
      expect(pressed, 2);
      expect(tester.getSemantics(_name).label, 'Acme');
      expect(tester.getSemantics(_name).flagsCollection.isLink, isTrue);
      handle.dispose();
    });

    testWidgets('folded, the link keeps its name; a plain brand drops it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_Live(collapsed: true, onPressed: () {})));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Acme'), findsOneWidget);
      await tester.pumpWidget(_app(const _Live(collapsed: true)));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Acme'), findsNothing);
      handle.dispose();
    });

    testWidgets('no onPressed draws no target and no click hand', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_name));
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(
        find.ancestor(of: _name, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
    });

    testWidgets('a link shows the click hand and never squashes', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(onPressed: () {})));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_name));
      addTearDown(mouse.removePointer);
      await tester.pumpAndSettle();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
      );
      Matrix4 press() => tester
          .widget<Transform>(
            find.descendant(of: _link, matching: find.byType(Transform)).first,
          )
          .transform;
      expect(press(), Matrix4.identity());
      await mouse.down(tester.getCenter(_name));
      await tester.pumpAndSettle();
      expect(press(), Matrix4.identity());
      await mouse.up();
      await tester.pumpAndSettle();
    });

    testWidgets('folded, on a fine pointer, the link is exactly the mark', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(collapsed: true, onPressed: () {})));
      expect(tester.getRect(_link), const Rect.fromLTWH(19, 50, 28, 28));
      expect(tester.getRect(_link), tester.getRect(_mark));
    });

    testWidgets('the image reaches the mark', (tester) async {
      const image = AssetImage('missing.png');
      await tester.pumpWidget(
        _app(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            brand: const CloudyNavBrand(name: 'Acme', image: image),
          ),
        ),
      );
      expect(tester.widget<CloudySona>(_mark).image, image);
    });
  });

  group('the link on a coarse pointer', () {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('${platform.name}: the hit box is the 44 floor, the look '
          "stays Chrome's", (tester) async {
        var pressed = 0;
        Widget app({required bool collapsed}) => _app(
          _Live(collapsed: collapsed, onPressed: () => pressed++),
          platform: platform,
        );
        await tester.pumpWidget(app(collapsed: false));
        expect(tester.getRect(_mark), const Rect.fromLTWH(16, 24, 36, 36));
        expect(tester.getRect(_head).height, 61);
        final open = tester.getRect(_link);
        expect(open.topLeft, const Offset(16, 20));
        expect(open.height, 44);
        await tester.pumpWidget(app(collapsed: true));
        await tester.pumpAndSettle();
        expect(tester.getRect(_mark), const Rect.fromLTWH(19, 68, 28, 28));
        expect(tester.getRect(_head).height, 97);
        expect(tester.getRect(_link), const Rect.fromLTWH(11, 60, 44, 44));
        // Flush with the chevron's 60, each keeping its own taps.
        expect(tester.getRect(_collapse).bottom, 60);
        await tester.tapAt(const Offset(12, 61));
        await tester.tapAt(const Offset(54, 103));
        await tester.pumpAndSettle();
        expect(pressed, 2);
      });

      testWidgets('${platform.name}: with no chevron the floor grows from '
          'the mark, the rows unmoved', (tester) async {
        Widget app({required bool collapsed}) => _app(
          _Live(collapsed: collapsed, chevron: false, onPressed: () {}),
          platform: platform,
        );
        await tester.pumpWidget(app(collapsed: false));
        expect(tester.getRect(_mark), const Rect.fromLTWH(16, 16, 36, 36));
        expect(tester.getRect(_link).height, 44);
        expect(tester.getRect(_head).height, 53);
        await tester.pumpWidget(app(collapsed: true));
        await tester.pumpAndSettle();
        expect(tester.getRect(_mark), const Rect.fromLTWH(19, 16, 28, 28));
        expect(tester.getRect(_link), const Rect.fromLTWH(11, 16, 44, 44));
        expect(tester.getRect(_head).height, 45);
      });
    }

    for (final collapsed in [false, true]) {
      testWidgets('android: the link takes a tap in its 48 ring, collapsed '
          '$collapsed', (tester) async {
        var pressed = 0;
        await expectAndroidRing(
          tester,
          build: () => SizedBox(
            height: 200,
            child: CloudyNavRail(
              groups: const [],
              selectedIndex: null,
              onSelected: (_) {},
              collapsed: collapsed,
              brand: CloudyNavBrand(name: 'Acme', onPressed: () => pressed++),
            ),
          ),
          box: _link,
          height: CloudyControls.minTarget,
          count: () => pressed,
        );
      });
    }
  });

  group('a column smaller than its head', () {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      for (final collapsed in [false, true]) {
        testWidgets('${platform.name}, collapsed $collapsed: no overflow down '
            'to 0, the head pinned and clipped at the column', (tester) async {
          for (final height in [
            300.0,
            141.0,
            123.0,
            105.0,
            97.0,
            60.0,
            32.0,
            20.0,
            1.0,
            0.0,
          ]) {
            await tester.pumpWidget(
              _app(
                SizedBox(
                  height: height,
                  child: _Live(collapsed: collapsed, onPressed: () {}),
                ),
                platform: platform,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'at $height');
            expect(tester.getSize(_rail).height, height);
            final head = tester.getRect(_head);
            expect(head.top, 16, reason: 'at $height');
            expect(head.height, greaterThan(50), reason: 'at $height');
            expect(
              tester.getSize(find.byType(SingleChildScrollView)).height,
              // The group label's 28, two rows, their gap and the group's 12.
              clampDouble(
                height - 16 - 16 - head.height - 12,
                0,
                platform == TargetPlatform.android ? 130 : 110,
              ),
              reason: 'at $height',
            );
            // Clipped at the column's own box once the head passes it, and
            // never before: a clip at rest cuts the antialiased edge.
            final box = Offset.zero & tester.getSize(_rail);
            final clip = paints..clipRect(rect: box);
            expect(
              tester.renderObject(_rail),
              16 + head.height + 12 > height ? clip : isNot(clip),
              reason: 'at $height',
            );
          }
        });
      }
    }

    testWidgets('what the clip leaves stays live, what it cuts does not', (
      tester,
    ) async {
      var pressed = 0;
      final asked = <bool>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 60,
            child: _Live(
              collapsed: true,
              onPressed: () => pressed++,
              onChanged: asked.add,
            ),
          ),
        ),
      );
      // The mark's top 10, past the 28 the column's content box holds.
      await tester.tapAt(const Offset(33, 55));
      expect(pressed, 1);
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 40,
            child: _Live(
              collapsed: true,
              onPressed: () => pressed++,
              onChanged: asked.add,
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(33, 41));
      await tester.pumpAndSettle();
      expect(asked, isEmpty);
    });

    testWidgets("at a normal height the clip spares the link's outside ring", (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Live(onPressed: () {})));
      // The ring reaches 5 past the box, its keyline 6.
      final ring = tester.getRect(_link).inflate(6);
      final rail = tester.getRect(_rail);
      expect(rail.top, lessThanOrEqualTo(ring.top));
      expect(rail.left, lessThanOrEqualTo(ring.left));
      expect(
        find.ancestor(of: _link, matching: find.byType(ClipRect)),
        findsNothing,
      );
      expect(
        tester.renderObject(_rail),
        isNot(paints..clipRect(rect: Offset.zero & rail.size)),
      );
    });

    for (final (collapsed, height) in [(false, 179.0), (true, 205.0)]) {
      testWidgets('an unbounded parent gets the head and the list, collapsed '
          '$collapsed', (tester) async {
        Widget live() => _Live(collapsed: collapsed, groups: _twoRows);
        await tester.pumpWidget(_app(SingleChildScrollView(child: live())));
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_rail).height, height);
        await tester.pumpWidget(_app(IntrinsicHeight(child: live())));
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_rail).height, height);
        final box = tester.renderObject<RenderBox>(_rail);
        expect(
          box.getDryLayout(BoxConstraints(maxWidth: box.size.width)).height,
          height,
        );
        expect(
          box
              .getDryLayout(
                BoxConstraints(maxWidth: box.size.width, maxHeight: 40),
              )
              .height,
          40,
        );
      });
    }
  });

  group('right to left', () {
    testWidgets("open: the head and rows on Chrome's dir=rtl boxes", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const _Live(), direction: TextDirection.rtl),
      );
      expect(tester.getRect(_mark), const Rect.fromLTWH(199, 16, 36, 36));
      expect(tester.getRect(_name).top, 24);
      expect(tester.getRect(_name).right, 191);
      expect(tester.getRect(_collapse), const Rect.fromLTWH(16, 17, 26, 26));
      expect(tester.getRect(_head), const Rect.fromLTWH(0, 16, 251, 53));
      expect(tester.getRect(_row(0)), const Rect.fromLTWH(12, 109, 227, 34));
      expect(tester.getRect(_dot(0)).right, 231);
      expect(tester.getRect(_badge(1)).left, 20);
      final label = find.descendant(
        of: find.byKey(const ValueKey('cloudyNavGroupLabel0')),
        matching: find.byType(Text),
      );
      expect(tester.getRect(label).right, 231);
      expect(_glyphAngle(tester), closeTo(0, 1e-9));
    });

    testWidgets('folded: the mark and chevron on the mirrored line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const _Live(collapsed: true), direction: TextDirection.rtl),
      );
      expect(tester.getRect(_mark), const Rect.fromLTWH(18, 50, 28, 28));
      expect(tester.getRect(_collapse), const Rect.fromLTWH(19, 16, 26, 26));
      expect(tester.getCenter(_mark).dx, tester.getCenter(_collapse).dx);
      expect(tester.getRect(_row(0)), const Rect.fromLTWH(12.5, 135, 40, 34));
      expect(tester.getCenter(_dot(0)).dx, 32.5);
      expect(tester.getCenter(_dot(1)).dx, 32.5);
      expect(_glyphAngle(tester).abs(), closeTo(math.pi, 1e-9));
    });

    testWidgets('a rail with no head keeps its dots folded', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            collapsed: true,
          ),
          direction: TextDirection.rtl,
        ),
      );
      expect(tester.getCenter(_dot(0)).dx, 32.5);
      expect(tester.getCenter(_dot(1)).dx, 32.5);
    });

    testWidgets("the column's edge border stays on the right, as the web's "
        'physical `border-right` does', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(_app(const _Live(), direction: direction));
        final deco =
            tester.widget<DecoratedBox>(_rail).decoration as BoxDecoration;
        final border = deco.border! as Border;
        expect(border.right.width, 1);
        expect(border.left, BorderSide.none);
      }
    });

    testWidgets('a long label clips at the gap on the badge side', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Live(
            groups: [
              CloudyNavGroup(items: [CloudyNavItem('y' * 60, badge: '4')]),
            ],
          ),
          direction: TextDirection.rtl,
        ),
      );
      final clip = tester.getRect(_nearestClip(find.text('y' * 60)));
      expect(clip.left, tester.getRect(_badge(0)).right + 8);
      expect(clip.right, 239);
    });

    testWidgets('mid-fold the head mirrors the same formulas, the chevron '
        'turning the same way', (tester) async {
      await tester.pumpWidget(
        _app(const _Live(), direction: TextDirection.rtl),
      );
      final rail = await _midFold(tester);
      final width = tester.getSize(_rail).width - 1;
      final mark = 28 + 8 * rail;
      expect(
        tester.getTopLeft(_mark).dx,
        closeTo(width - (16 + 3 * (1 - rail)) - mark, 1e-6),
      );
      expect(
        tester.getTopLeft(_collapse).dx,
        closeTo(16 * rail + 19 * (1 - rail), 1e-6),
      );
      expect(_glyphAngle(tester), closeTo(math.pi * (1 - rail), 1e-6));
    });
  });

  group('the fold mid-flight', () {
    testWidgets('the chevron turns clockwise, the way the web rotates it', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      final rail = await _midFold(tester);
      expect(_glyphAngle(tester), closeTo(math.pi * (1 - rail), 1e-6));
    });

    testWidgets('the rule mixes away on the fold', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      final rail = await _midFold(tester);
      final rule = tester.widget<Container>(_head).decoration! as BoxDecoration;
      expect(
        (rule.border! as Border).bottom.color.a,
        closeTo(cloudyMocha.lineSoft.a * rail, 1e-6),
      );
    });

    testWidgets('the name and its gap give their width back on the fold', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      final natural = tester.getSize(_name).width;
      // Early, while the closing column still leaves the name its width.
      final rail = await _midFold(tester, ms: 24);
      expect(
        tester.getSize(_nearestClip(_name)).width,
        closeTo((natural + 8) * rail, 1e-6),
      );
    });

    testWidgets('the badge rides out past the closing edge from its slot', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      final rail = await _midFold(tester);
      final row = tester.getRect(_row(1));
      final badge = tester.getRect(_badge(1));
      final slot = (badge.width + 8) * rail;
      expect(badge.left, closeTo(row.right - 8 * rail - slot + 8, 1e-6));
    });

    testWidgets('a row keeps its badge in its name until the fade ends, and '
        'takes it back on the first frame of opening', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const _Live()));
      await _midFold(tester);
      expect(tester.getSemantics(_row(1)).label, 'Inputs 4');
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_row(1)).label, 'Inputs');
      await tester.tap(_collapse);
      await tester.pump();
      expect(tester.getSemantics(_row(1)).label, 'Inputs 4');
      handle.dispose();
    });

    testWidgets('the badge tints on --dur-tint', (tester) async {
      Widget app(int selected) => _app(
        CloudyNavRail(
          groups: _groups,
          selectedIndex: selected,
          onSelected: (_) {},
        ),
      );
      await tester.pumpWidget(app(0));
      await tester.pumpWidget(app(1));
      await tester.pump(const Duration(milliseconds: 60));
      final share = _webEase.transform(0.5);
      final deco =
          tester.widget<Container>(_badge(1)).decoration! as BoxDecoration;
      expect(deco.color!.a, closeTo(1 - share, 1e-3));
      final text = tester.widget<Text>(
        find.descendant(of: _badge(1), matching: find.text('4')),
      );
      // the label's `color` transition interpolates in Oklab
      expectWithinLevel(
        text.style!.color!,
        oklabLerp(
          cloudyMocha.text3,
          CloudyMix.accentLabel(cloudyMocha),
          share,
          palette: cloudyMocha,
        ),
      );
    });

    testWidgets('the chevron tints on --dur-tint', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_collapse));
      addTearDown(mouse.removePointer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final box = find.byKey(const ValueKey('cloudyNavCollapseBox'));
      final deco = tester.widget<Container>(box).decoration! as BoxDecoration;
      expect(deco.color!.a, closeTo(_webEase.transform(0.5), 1e-3));
    });

    testWidgets('no row, wordmark or badge overflows on any frame, there or '
        'back', (tester) async {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
        await tester.pumpWidget(
          _app(
            _Live(
              name: 'z' * 80,
              onPressed: () {},
              groups: [
                CloudyNavGroup(
                  items: [
                    CloudyNavItem('y' * 60, badge: 'x' * 80),
                    const CloudyNavItem('Short', icon: CloudyIcons.grid),
                  ],
                ),
              ],
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        for (var way = 0; way < 2; way++) {
          await tester.tap(_collapse);
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 8));
            expect(tester.takeException(), isNull);
          }
          await tester.pumpAndSettle();
        }
      }
    });
  });

  group('the badge', () {
    testWidgets("mono 500 10 in text-3 on surface-2, a pill, at the row's "
        'end', (tester) async {
      await tester.pumpWidget(_app(const _Live()));
      final deco =
          tester.widget<Container>(_badge(1)).decoration! as BoxDecoration;
      expect(deco.color, cloudyMocha.surface2);
      expect(deco.borderRadius, CloudyRadii.pillAll);
      final text = tester.widget<Text>(
        find.descendant(of: _badge(1), matching: find.text('4')),
      );
      expect(text.style!.fontFamily, CloudyType.monoFamily);
      expect(text.style!.fontSize, 10);
      expect(text.style!.height, 1);
      expect(text.style!.fontWeight, FontWeight.w500);
      expect(text.style!.color, cloudyMocha.text3);
      // The row's 8px inline padding: 12 + 227 - 8; 3 / 7 of padding.
      expect(tester.getTopRight(_badge(1)).dx, 231);
      expect(tester.getSize(_badge(1)).height, 16);
      expect(tester.getCenter(_badge(1)).dy, tester.getCenter(_row(1)).dy);
    });

    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      testWidgets('on the active row it drops its fill for the band '
          '(${brightness.name})', (tester) async {
        await tester.pumpWidget(
          _app(
            CloudyNavRail(
              groups: _groups,
              selectedIndex: 1,
              onSelected: (_) {},
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final deco =
            tester.widget<Container>(_badge(1)).decoration! as BoxDecoration;
        expect(deco.color!.a, 0);
        final text = tester.widget<Text>(
          find.descendant(of: _badge(1), matching: find.text('4')),
        );
        expect(text.style!.color, CloudyMix.accentLabel(p));
      });
    }

    testWidgets('a row names its badge open and drops it folded', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const _Live()));
      expect(tester.getSemantics(_row(1)).label, 'Inputs 4');
      await tester.tap(_collapse);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_row(1)).label, 'Inputs');
      handle.dispose();
    });

    testWidgets('it fades with the labels and takes no width in the rail', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const _Live()));
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      expect(_opacity(tester, _badge(1)), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_opacity(tester, _badge(1)), 0);
      // The dot stays dead centre on the 40px pill.
      expect(
        tester.getCenter(find.byKey(const ValueKey('cloudyNavDot1'))).dx,
        32.5,
      );
      // No width: the label's slot still spans the whole pill.
      expect(tester.getRect(_nearestClip(_dot(1))), tester.getRect(_row(1)));
    });

    testWidgets('under the OS flag the fold keeps its clock', (tester) async {
      osRemoveAnimations(tester);
      await tester.pumpWidget(_app(const _Live()));
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getSize(_rail).width, inExclusiveRange(66, 252));
    });

    for (final reduce in [false, true]) {
      for (final direction in TextDirection.values) {
        testWidgets('it never sits on the dot, reduced motion $reduce, '
            '${direction.name}', (tester) async {
          await tester.pumpWidget(
            _app(const _Live(), reduce: reduce, direction: direction),
          );
          await tester.tap(_collapse);
          var fading = 0;
          for (var i = 0; i < 24; i++) {
            await tester.pump(const Duration(milliseconds: 8));
            final badge = tester.getRect(_badge(1));
            final dot = tester.getRect(_dot(1));
            expect(badge.overlaps(dot), isFalse, reason: 'frame $i');
            final opacity = _opacity(tester, _badge(1));
            if (opacity > 0 && opacity < 1) fading++;
          }
          // The fade runs under reduced motion too, as the web's does.
          expect(fading, greaterThan(3));
          await tester.pumpAndSettle();
          // Past the row's clip, as Chrome's sits at 122.84 past the row's
          // 52.5.
          final badge = tester.getRect(_badge(1));
          final row = tester.getRect(_row(1));
          expect(badge.overlaps(row), isFalse);
        });
      }
    }

    testWidgets('a label too long for its row clips 8 short of a badge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Live(
            groups: [
              CloudyNavGroup(items: [CloudyNavItem('y' * 60, badge: '4')]),
            ],
          ),
        ),
      );
      final clip = _nearestClip(find.text('y' * 60));
      expect(tester.widget<ClipRect>(clip).clipBehavior, Clip.hardEdge);
      expect(tester.getRect(clip).left, 12);
      expect(tester.getRect(clip).right, tester.getRect(_badge(0)).left - 8);
    });

    testWidgets("with no badge a long label runs on to the band's edge", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Live(
            groups: [
              CloudyNavGroup(items: [CloudyNavItem('y' * 60)]),
            ],
          ),
        ),
      );
      expect(
        tester.widget<ClipRect>(_nearestClip(find.text('y' * 60))).clipBehavior,
        Clip.none,
      );
    });

    testWidgets('a badge too long for its row leaves the marker and its gap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Live(
            groups: [
              CloudyNavGroup(items: [CloudyNavItem('Inputs', badge: 'x' * 80)]),
            ],
          ),
        ),
      );
      final dot = tester.getRect(_dot(0));
      final clip = tester.getRect(_nearestClip(_dot(0)));
      expect(clip.right, dot.right + 8);
      expect(tester.getRect(_badge(0)).left, clip.right + 8);
      expect(tester.getRect(_badge(0)).right, 231);
    });
  });

  group('text scale 2', () {
    testWidgets("open, the wordmark's line sets the row", (tester) async {
      await tester.pumpWidget(
        _app(const _Live(), textScaler: const TextScaler.linear(2)),
      );
      expect(tester.getRect(_mark).top, 18);
      expect(tester.getRect(_head).height, 57);
    });

    testWidgets("folded, the invisible wordmark's line sets nothing", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const _Live(collapsed: true),
          textScaler: const TextScaler.linear(2),
        ),
      );
      expect(tester.getRect(_mark), const Rect.fromLTWH(19, 50, 28, 28));
      expect(tester.getRect(_head).height, 79);
    });

    testWidgets('mid-fold the line gives its height back on the fold', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const _Live(), textScaler: const TextScaler.linear(2)),
      );
      final rail = await _midFold(tester);
      expect(
        tester.getSize(_nearestClip(_name)).height,
        closeTo(40 * rail, 1e-6),
      );
    });
  });

  group("the floor is a finger's", () {
    Object? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

    for (final (platform, router) in [
      (TargetPlatform.iOS, false),
      (TargetPlatform.iOS, true),
      (TargetPlatform.android, false),
      (TargetPlatform.android, true),
    ]) {
      testWidgets('${platform.name}, router $router: a mouse and a trackpad '
          'reach nothing on the band, every other pointer reaches the link', (
        tester,
      ) async {
        var pressed = 0;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        Widget app({required bool collapsed}) => _app(
          _Live(collapsed: collapsed, onPressed: () => pressed++),
          platform: platform,
          router: router,
        );
        for (final (collapsed, points) in [
          (false, const [Offset(34, 21), Offset(34, 63)]),
          (true, const [Offset(33, 61), Offset(33, 103), Offset(12, 82)]),
        ]) {
          await tester.pumpWidget(app(collapsed: collapsed));
          await tester.pumpAndSettle();
          for (final point in points) {
            expect(tester.getRect(_link).contains(point), isTrue);
            expect(tester.getRect(_mark).contains(point), isFalse);
            await mouse.moveTo(point);
            await tester.pump();
            expect(cursor(), SystemMouseCursors.basic, reason: '$point');
            await mouse.down(point);
            await mouse.up();
            await tester.tapAt(point, kind: PointerDeviceKind.trackpad);
            await tester.pumpAndSettle();
            expect(pressed, 0, reason: 'a cursor device at $point');
            for (final finger in [
              PointerDeviceKind.touch,
              PointerDeviceKind.stylus,
            ]) {
              await tester.tapAt(point, kind: finger);
              await tester.pumpAndSettle();
              expect(pressed, 1, reason: '$finger at $point');
              pressed = 0;
            }
          }
          final mark = tester.getCenter(_mark);
          await mouse.moveTo(mark);
          await tester.pump();
          expect(cursor(), SystemMouseCursors.click);
          await mouse.down(mark);
          await mouse.up();
          await tester.pumpAndSettle();
          expect(pressed, 1, reason: 'a mouse on the look');
          pressed = 0;
        }
      });
    }

    testWidgets('the band is on the render object from the first frame, before '
        'any pointer', (tester) async {
      await tester.pumpWidget(
        _app(_Live(onPressed: () {}), platform: TargetPlatform.iOS),
      );
      final area = tester.renderObject<RenderCloudyHitArea>(
        find.descendant(of: _link, matching: find.byType(CloudyHitArea)),
      );
      expect(area.touchBand, const EdgeInsets.fromLTRB(0, 4, 0, 4));
    });

    /// A mouse at [point] clicks and shows the hand on the look, and does
    /// neither on the band.
    Future<void> expectMouse(
      WidgetTester tester,
      TestGesture mouse,
      Offset point, {
      required bool onLook,
      required int Function() pressed,
    }) async {
      final before = pressed();
      await mouse.moveTo(point);
      await tester.pump();
      expect(
        cursor(),
        onLook ? SystemMouseCursors.click : SystemMouseCursors.basic,
        reason: 'cursor at $point',
      );
      await mouse.down(point);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(pressed() - before, onLook ? 1 : 0, reason: 'click at $point');
    }

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets("${platform.name}: the band ends on the look's own edge, "
          '0.5 either side', (tester) async {
        var pressed = 0;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await tester.pumpWidget(
          _app(
            _Live(collapsed: true, onPressed: () => pressed++),
            platform: platform,
          ),
        );
        expect(tester.getRect(_mark), const Rect.fromLTWH(19, 68, 28, 28));
        for (final (point, onLook) in const [
          (Offset(33, 67.5), false),
          (Offset(33, 68.5), true),
          (Offset(33, 95.5), true),
          (Offset(33, 96.5), false),
          (Offset(18.5, 82), false),
          (Offset(19.5, 82), true),
          (Offset(46.5, 82), true),
          (Offset(47.5, 82), false),
        ]) {
          await expectMouse(
            tester,
            mouse,
            point,
            onLook: onLook,
            pressed: () => pressed,
          );
        }
      });

      testWidgets('${platform.name}: with no chevron the band runs along the '
          'bottom alone, open and folded', (tester) async {
        var pressed = 0;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        Widget app({required bool collapsed}) => _app(
          _Live(
            chevron: false,
            collapsed: collapsed,
            onPressed: () => pressed++,
          ),
          platform: platform,
        );
        await tester.pumpWidget(app(collapsed: false));
        expect(tester.getRect(_mark), const Rect.fromLTWH(16, 16, 36, 36));
        for (final (point, onLook) in const [
          (Offset(34, 16.5), true),
          (Offset(34, 51.5), true),
          (Offset(34, 52.5), false),
          (Offset(34, 59.5), false),
        ]) {
          await expectMouse(
            tester,
            mouse,
            point,
            onLook: onLook,
            pressed: () => pressed,
          );
        }
        await tester.pumpWidget(app(collapsed: true));
        await tester.pumpAndSettle();
        expect(tester.getRect(_mark), const Rect.fromLTWH(19, 16, 28, 28));
        for (final (point, onLook) in const [
          (Offset(33, 16.5), true),
          (Offset(33, 43.5), true),
          (Offset(33, 44.5), false),
          (Offset(33, 59.5), false),
        ]) {
          await expectMouse(
            tester,
            mouse,
            point,
            onLook: onLook,
            pressed: () => pressed,
          );
        }
        // A finger on that same band reaches the link.
        pressed = 0;
        await tester.tapAt(const Offset(33, 50));
        await tester.pumpAndSettle();
        expect(pressed, 1);
      });
    }

    testWidgets("android: the link's own band stays the link's under the "
        "chevron's ring, which keeps a mouse off it too", (tester) async {
      var pressed = 0;
      final asked = <bool>[];
      await tester.pumpWidget(
        _app(
          _Live(
            collapsed: true,
            onPressed: () => pressed++,
            onChanged: asked.add,
          ),
          platform: TargetPlatform.android,
          router: true,
        ),
      );
      // In the chevron's 48 ring, past its box, on the link's own box.
      await tester.tapAt(const Offset(33, 61));
      await tester.pumpAndSettle();
      expect(pressed, 1);
      expect(asked, isEmpty);
    });
  });

  group('the floor mid-fold', () {
    for (final (name, chevron, top) in [
      ('with a chevron', true, 16.0),
      ('with none', false, 16.0),
    ]) {
      testWidgets('$name its reach runs on the fold, the box still 44', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            _Live(chevron: chevron, onPressed: () {}),
            platform: TargetPlatform.iOS,
          ),
        );
        // The chevron-less rail folds through the app.
        if (!chevron) {
          await tester.pumpWidget(
            _app(
              _Live(chevron: chevron, collapsed: true, onPressed: () {}),
              platform: TargetPlatform.iOS,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
        }
        final rail = chevron ? await _midFold(tester) : _railOf(tester);
        expect(rail, inExclusiveRange(0.01, 0.99));
        final folded = 1 - rail;
        final mark = 28 + 8 * rail;
        final link = tester.getRect(_link);
        expect(link.height, closeTo(44, 1e-6));
        expect(link.left, closeTo(16 + 3 * folded - 8 * folded, 1e-6));
        final padding = chevron ? 8 * rail + 52 * folded : 0.0;
        expect(tester.getTopLeft(_mark).dy, closeTo(top + padding, 1e-6));
        expect(
          link.top,
          closeTo(top + padding - math.min((44 - mark) / 2, padding), 1e-6),
        );
      });
    }
  });

  group('the link on a coarse pointer, focused', () {
    testWidgets('the ring keeps the look, on its keyline, inside the 44 box', (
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
          _Live(collapsed: true, onPressed: () {}),
          platform: TargetPlatform.iOS,
        ),
      );
      tester.widget<CloudyPress>(_link).focusNode.requestFocus();
      await tester.pumpAndSettle();
      final ring = find.ancestor(of: _mark, matching: find.byType(CustomPaint));
      expect(tester.getRect(ring.first), const Rect.fromLTWH(19, 68, 28, 28));
      expect(tester.getRect(_link), const Rect.fromLTWH(11, 60, 44, 44));
      expect(
        tester.renderObject(ring.first),
        paints
          ..drrect(color: cloudyMocha.bg)
          ..drrect(color: cloudyMocha.accent),
      );
    });
  });

  group('the name mid-fold', () {
    for (final direction in TextDirection.values) {
      testWidgets('its text stays anchored at the gap, ${direction.name}', (
        tester,
      ) async {
        await tester.pumpWidget(_app(const _Live(), direction: direction));
        await _midFold(tester, ms: 24);
        final mark = tester.getRect(_mark);
        final name = tester.getRect(_name);
        if (direction == TextDirection.ltr) {
          expect(name.left, closeTo(mark.right + 8, 1e-6));
        } else {
          expect(name.right, closeTo(mark.left - 8, 1e-6));
        }
      });
    }
  });

  group('the mark mid-fold', () {
    testWidgets('it keeps the image through the fold', (tester) async {
      const image = AssetImage('missing.png');
      await tester.pumpWidget(_app(const _Live(image: image)));
      await _midFold(tester);
      expect(tester.widget<CloudySona>(_mark).image, image);
      await tester.pumpAndSettle();
      expect(_railOf(tester), 0);
      expect(tester.widget<CloudySona>(_mark).image, image);
    });
  });

  group('the head order', () {
    // The web's DOM keeps `.sidebar-logo` ahead of `.sidebar-collapse` in both
    // states, so Tab and a screen reader meet the brand link before the
    // chevron, open or folded, and the rows after both.
    for (final collapsed in [false, true]) {
      testWidgets('a screen reader reads the link, the chevron, then the rows, '
          'collapsed $collapsed', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(_Live(collapsed: collapsed, onPressed: () {})),
        );
        await tester.pumpAndSettle();
        final labels = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((n) => n.label)
            .toList();
        final link = labels.indexOf('Acme');
        final chevron = labels.indexOf(
          collapsed ? 'Expand sidebar' : 'Collapse sidebar',
        );
        final row = labels.indexWhere((l) => l.startsWith('Colors'));
        expect(link, isNonNegative, reason: '$labels');
        expect(chevron, isNonNegative, reason: '$labels');
        expect(row, isNonNegative, reason: '$labels');
        expect(link < chevron && chevron < row, isTrue, reason: '$labels');
        handle.dispose();
      });

      testWidgets('Tab reaches the link, the chevron, then the first row, '
          'collapsed $collapsed', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(_Live(collapsed: collapsed, onPressed: () {})),
        );
        await tester.pumpAndSettle();
        Tristate focused(Finder f) =>
            tester.getSemantics(f).flagsCollection.isFocused;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focused(_link), Tristate.isTrue, reason: 'first Tab');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focused(_collapse), Tristate.isTrue, reason: 'second Tab');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focused(_row(0)), Tristate.isTrue, reason: 'third Tab');
        handle.dispose();
      });
    }
  });

  group('a cut column', () {
    testWidgets('semantics read through the cut, and only through a cut', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Widget app(double height) => _app(
        SizedBox(
          height: height,
          child: _Live(collapsed: true, onPressed: () {}),
        ),
      );
      await tester.pumpWidget(app(300));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_link).rect.size, const Size(28, 28));
      await tester.pumpWidget(app(60));
      await tester.pump();
      // The mark runs 50..78, the column ends at 60.
      expect(tester.getSemantics(_link).rect.size, const Size(28, 10));
      await tester.pumpWidget(app(45));
      await tester.pump();
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
        isNot(contains('Acme')),
      );
      await tester.pumpWidget(app(300));
      await tester.pump();
      expect(tester.getSemantics(_link).rect.size, const Size(28, 28));
      handle.dispose();
    });

    testWidgets('the clip is a layer of its own, kept across repaints and '
        'dropped when the column grows back', (tester) async {
      Widget app(double height) => _app(
        SizedBox(
          height: height,
          child: _Live(collapsed: true, onPressed: () {}),
        ),
      );
      Iterable<ClipRectLayer> clips() => tester.layers
          .whereType<ClipRectLayer>()
          .where((l) => l.clipRect == const Rect.fromLTWH(0, 0, 66, 60));
      await tester.pumpWidget(app(60));
      await tester.pumpAndSettle();
      expect(clips(), hasLength(1));
      final layer = clips().single;
      tester.renderObject(_rail).markNeedsPaint();
      await tester.pump();
      expect(clips().single, same(layer));
      await tester.pumpWidget(app(300));
      await tester.pumpAndSettle();
      expect(clips(), isEmpty);
      await tester.pumpWidget(app(60));
      await tester.pumpAndSettle();
      expect(clips(), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    for (final (collapsed, height) in [(false, 179.0), (true, 205.0)]) {
      testWidgets('min and max intrinsic heights are the real height, '
          'collapsed $collapsed', (tester) async {
        await tester.pumpWidget(
          _app(
            SingleChildScrollView(
              child: _Live(collapsed: collapsed, groups: _twoRows),
            ),
          ),
        );
        final box = tester.renderObject<RenderBox>(_rail);
        expect(box.getMinIntrinsicHeight(box.size.width), height);
        expect(box.getMaxIntrinsicHeight(box.size.width), height);
      });
    }

    for (final (collapsed, width) in [(false, 252.0), (true, 66.0)]) {
      testWidgets('an IntrinsicWidth parent reads $width', (tester) async {
        await tester.pumpWidget(
          _app(IntrinsicWidth(child: _Live(collapsed: collapsed))),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_rail).width, width);
      });
    }
  });
}
