// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The corner ladder as the families draw it, from the package's own two steps
// (--r-1, 12px, for controls and the small shapes; --r-2, 20px, for cards,
// menus, popovers and modals) and components.css: the brand mark, the icon
// tile, the tooltip and the segmented track at --r-1 with the segment at
// --r-1 less the track's 3px; a popover's edge rows at --r-2 less its 4px
// gutter (`--row-edge`), so the row and the panel share a centre; a select
// panel's rows stopping at its gutter line on their own --r-1 while the list
// scrolls; the palette's rows clear of its curve at the scroller's 8px stop.
// Every expected number is hand-derived from those rules, never read back
// from CloudyRadii.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyMenuRowFace;
import 'package:cloudy_xui/src/select.dart' show CloudySelectBorderPainter;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const ValueKey<String> _boundary = ValueKey('corners-boundary');

void _noop() {}

/// Every corner radius below [root], and [root]'s own, that a box, a clip
/// or the select's outline draws: zero corners and pills left out.
Set<double> _corners(WidgetTester tester, Finder root) {
  final found = <double>{};
  void add(BorderRadiusGeometry? radius) {
    if (radius == null) return;
    final r = radius.resolve(TextDirection.ltr);
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      if (c.x > 0 && c.x < 100) found.add(c.x);
    }
  }

  void decoration(Decoration? d) {
    if (d is BoxDecoration) add(d.borderRadius);
    if (d is ShapeDecoration && d.shape is RoundedRectangleBorder) {
      add((d.shape as RoundedRectangleBorder).borderRadius);
    }
  }

  final all = find.descendant(
    of: root,
    matching: find.byWidgetPredicate((_) => true),
  );
  for (final e in [...root.evaluate(), ...all.evaluate()]) {
    final w = e.widget;
    if (w is Container) {
      decoration(w.decoration);
      decoration(w.foregroundDecoration);
    } else if (w is DecoratedBox) {
      decoration(w.decoration);
    } else if (w is ClipRRect) {
      add(w.borderRadius);
    } else if (w is CustomPaint) {
      final painter = w.painter ?? w.foregroundPainter;
      if (painter is CloudySelectBorderPainter) add(painter.radius);
    }
  }
  return found;
}

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => RepaintBoundary(key: _boundary, child: child),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: Padding(padding: const EdgeInsets.all(40), child: child),
    ),
  ),
);

/// The painted RGBA of the whole app at 1 px per logical px.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, Offset at) {
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The largest sRGB channel distance between two colours, 0..255.
int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce(math.max);
}

/// Each family and the corners it draws, by components.css.
final List<(String, Widget, Set<double>)> _families = [
  ('button', const CloudyButton(label: 'Deploy', onPressed: _noop), {12}),
  ('input', const CloudyInput(placeholder: 'Name'), {12}),
  (
    'select trigger',
    CloudySelect<int>(
      value: 0,
      options: const [CloudySelectOption(value: 0, label: 'One')],
      onChanged: (_) {},
      semanticLabel: 'Count',
    ),
    {12},
  ),
  ('card', const CloudyCard(child: Text('Body')), {20}),
  ('stat card', const CloudyStatCard(label: 'Runs', value: '12'), {20}),
  ('callout', const CloudyCallout(body: 'Saved.'), {20}),
  ('image placeholder', const CloudyImagePlaceholder(label: 'Hero'), {20, 12}),
  ('brand mark', const CloudySona(), {12}),
  ('icon tile', const CloudyIconTile(CloudyIcons.terminal), {12}),
  (
    'segmented control',
    CloudySegmented(
      segments: const ['1d', '7d'],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
    // The track at --r-1, the segment and its ink at --r-1 less 3.
    {12, 9},
  ),
  ('keycap', const CloudyKeycap(label: 'K'), {12}),
  ('skeleton', const CloudySkeleton(width: 80, height: 12), {12}),
  ('swatch', const CloudySwatch(color: Color(0xFF68BBEF)), {12}),
  (
    'checkbox',
    CloudyCheckbox(value: true, onChanged: (_) {}, semanticLabel: 'All'),
    // `.checkbox { border-radius: calc(var(--r-1) * 0.5) }`.
    {6},
  ),
  (
    'disclosure',
    const CloudyDisclosure(title: 'More', child: Text('Body')),
    {12},
  ),
  ('log view', const CloudyLogView(text: 'line'), {12}),
  ('code head', const CloudyCodeHead(fileName: 'a.dart'), {12}),
];

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('every family draws the new ladder', () {
    for (final (name, widget, expected) in _families) {
      testWidgets(
        name,
        (tester) async {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
          await tester.pumpWidget(
            _app(KeyedSubtree(key: const ValueKey('family'), child: widget)),
          );
          await tester.pumpAndSettle();
          expect(
            _corners(tester, find.byKey(const ValueKey('family'))),
            expected,
          );
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }),
      );
    }
  });

  testWidgets('a popover on glass keeps the card corner, 20', (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 200,
          height: 120,
          child: CloudyPopover(child: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pane = tester.widget<CloudyGlassPane>(find.byType(CloudyGlassPane));
    expect(pane.shape, const CloudyGlassShape.radius(20));
    expect(
      (native.setPanes.last['panes']! as List)
          .cast<Map<Object?, Object?>>()
          .map((p) => p['radius']),
      [20.0],
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  group("the rail's brand mark", () {
    Widget rail({required bool collapsed}) => SizedBox(
      height: 400,
      child: CloudyNavRail(
        groups: const [
          CloudyNavGroup(items: [CloudyNavItem('Colors')]),
        ],
        selectedIndex: 0,
        onSelected: (_) {},
        collapsed: collapsed,
        brand: const CloudyNavBrand(name: 'Acme'),
      ),
    );

    testWidgets('open: 36 on --r-1, 12', (tester) async {
      await tester.pumpWidget(_app(rail(collapsed: false)));
      await tester.pumpAndSettle();
      final mark = find.byKey(const ValueKey('cloudySonaBody'));
      expect(tester.getSize(mark), const Size(36, 36));
      expect(_corners(tester, mark), {12});
    });

    testWidgets('folded: the 28 mark is the one circle, 7/6 of --r-1, 14', (
      tester,
    ) async {
      await tester.pumpWidget(_app(rail(collapsed: true)));
      await tester.pumpAndSettle();
      final mark = find.byKey(const ValueKey('cloudySonaBody'));
      expect(tester.getSize(mark), const Size(28, 28));
      expect(_corners(tester, mark), {14});
    });
  });

  testWidgets('a focused button rings at --r-1 + 3 and + 5: 15 and 17', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Deploy',
          onPressed: _noop,
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final box = Offset.zero & tester.getSize(body);
    expect(
      tester.renderObject(
        find.ancestor(of: body, matching: find.byType(CustomPaint)).first,
      ),
      paints
        ..drrect()
        ..drrect(
          outer: RRect.fromRectAndRadius(
            box.inflate(5),
            const Radius.circular(17),
          ),
          inner: RRect.fromRectAndRadius(
            box.inflate(3),
            const Radius.circular(15),
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  group('a menu row meets the panel concentric', () {
    Widget menu(List<CloudyMenuEntry> items) => _Menu(items: items);

    Finder row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

    BorderRadius band(WidgetTester tester, String label) =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: row(label),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .borderRadius!
            .resolve(TextDirection.ltr);

    testWidgets('a lone row takes 16 on all four corners', (tester) async {
      await tester.pumpWidget(
        _app(menu([CloudyMenuItem(label: 'Rename', onPressed: () {})])),
      );
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      final panel = tester.getRect(
        find.byKey(const ValueKey('cloudyMenuPanel')),
      );
      final rename = tester.getRect(row('Rename'));
      // The 4px gutter, so --r-2 20 - 4 shares the panel's arc centre.
      expect(rename.topLeft - panel.topLeft, const Offset(4, 4));
      expect(panel.bottomRight - rename.bottomRight, const Offset(4, 4));
      expect(band(tester, 'Rename'), BorderRadius.circular(16));
    });

    testWidgets('a row after a divider at the top keeps 12', (tester) async {
      await tester.pumpWidget(
        _app(
          menu([
            const CloudyMenuDivider(),
            CloudyMenuItem(label: 'Rename', onPressed: () {}),
            CloudyMenuItem(label: 'Delete', onPressed: () {}),
          ]),
        ),
      );
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      expect(
        band(tester, 'Rename'),
        BorderRadius.circular(12),
        reason: 'the divider, not the row, meets the panel corner',
      );
      expect(
        band(tester, 'Delete'),
        const BorderRadius.vertical(
          top: Radius.circular(12),
          bottom: Radius.circular(16),
        ),
      );
    });

    testWidgets("the focused first row's ring traces its 16 corner, inside "
        'its band', (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      await tester.pumpWidget(
        _app(
          menu([
            CloudyMenuItem(label: 'Rename', onPressed: () {}),
            CloudyMenuItem(label: 'Delete', onPressed: () {}),
          ]),
          platform: TargetPlatform.macOS,
        ),
      );
      // Tab onto the anchor; ArrowDown opens the menu on its first row.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CloudyMenuRowFace>(
              find.descendant(
                of: row('Rename'),
                matching: find.byType(CloudyMenuRowFace),
              ),
            )
            .fill,
        cloudyMocha.surface2,
        reason: 'the first row holds keyboard focus',
      );
      final rename = tester.getRect(row('Rename'));
      final (bytes, width) = await _pixels(tester);
      // On the ring: the top edge's first two pixel rows, mid-row.
      expect(
        _distance(
          _at(bytes, width, Offset(rename.center.dx, rename.top + 0.5)),
          cloudyMocha.accent,
        ),
        lessThanOrEqualTo(1),
      );
      // The pixel 3..4 in from the row's corner lies past a 16 arc (its
      // nearest point sits 16.97 from the arc centre) and inside a 12 or 10
      // one: the panel's own tone shows there, never the ring or the band.
      expect(
        _distance(
          _at(bytes, width, rename.topLeft + const Offset(3.5, 3.5)),
          cloudyMocha.surface1,
        ),
        lessThanOrEqualTo(1),
      );
    });
  });

  testWidgets('a scrolled select panel stops its rows at the gutter line on '
      '--r-1', (tester) async {
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 220,
          child: CloudySelect<int>(
            value: 0,
            options: [
              for (var i = 0; i < 20; i++)
                CloudySelectOption(value: i, label: 'Option $i'),
            ],
            onChanged: (_) {},
            semanticLabel: 'Count',
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CloudySelect<int>));
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('cloudySelectMenu'));
    final rect = tester.getRect(panel);
    await tester.drag(panel, const Offset(0, -30));
    await tester.pumpAndSettle();
    // A row crosses the bottom gutter line, 1px edge + 4px gutter up.
    final line = rect.bottom - 5;
    final crossing = [
      for (var i = 0; i < 20; i++)
        if (find.text('Option $i').evaluate().isNotEmpty)
          tester.getRect(
            find
                .ancestor(
                  of: find.text('Option $i'),
                  matching: find.byType(GestureDetector),
                )
                .first,
          ),
    ].where((r) => r.top < line && r.bottom > line);
    expect(crossing, isNotEmpty, reason: 'a row runs past the gutter line');
    // The clip: the panel inside its 1px edge and 4px gutter (the seam side
    // has no edge), rounded at the rows' own 12.
    expect(
      tester.renderObject(panel),
      paints..clipRRect(
        rrect: RRect.fromRectAndRadius(
          Rect.fromLTRB(5, 4, rect.width - 5, rect.height - 5),
          const Radius.circular(12),
        ),
      ),
    );
  });

  testWidgets('a select panel with nothing to scroll clips no row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 220,
          child: CloudySelect<int>(
            value: 0,
            options: [
              for (var i = 0; i < 3; i++)
                CloudySelectOption(value: i, label: 'Option $i'),
            ],
            onChanged: (_) {},
            semanticLabel: 'Count',
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CloudySelect<int>));
    await tester.pumpAndSettle();
    // The rows rest on the gutter lines on their own corners: a clip there
    // would trim their edge pixels a second time.
    expect(
      tester.renderObject(find.byKey(const ValueKey('cloudySelectMenu'))),
      isNot(paints..clipRRect()),
    );
  });

  testWidgets('a scrolled palette keeps every row clear of its 20 corner', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(700, 420);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        _Palette(
          groups: [
            CloudyPaletteGroup('Many', [
              for (var i = 0; i < 30; i++)
                CloudyPaletteItem(label: 'Row $i', onPressed: () {}),
            ]),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('cloudyPalettePanel'));
    // The surface's own clip: the one spanning the whole panel.
    final clip = find
        .descendant(of: panel, matching: find.byType(ClipRRect))
        .evaluate()
        .map((e) => find.byElementPredicate((c) => c == e))
        .singleWhere((c) => tester.getRect(c) == tester.getRect(panel));
    final outline = tester
        .widget<ClipRRect>(clip)
        .borderRadius
        .resolve(TextDirection.ltr)
        .toRRect(tester.getRect(clip));
    expect(outline.blRadiusX, 20);
    // The rows' scroller: the tallest scrollable (the field holds one too).
    final viewport = find
        .descendant(of: panel, matching: find.byType(Scrollable))
        .evaluate()
        .map((e) => tester.getRect(find.byElementPredicate((c) => c == e)))
        .reduce((a, b) => a.height >= b.height ? a : b);
    // The scroller stops 8 above the panel's foot.
    expect(outline.bottom - viewport.bottom, 8);
    // At rest, two drags that leave a row across the stop at different
    // depths, and the end of the list.
    var crossings = 0;
    for (final dy in [0.0, -37.0, -53.0, -4000.0]) {
      if (dy != 0) {
        await tester.dragFrom(viewport.center, Offset(0, dy));
        await tester.pumpAndSettle();
      }
      final rows = find.descendant(
        of: panel,
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'cloudyPaletteRow:',
              ),
        ),
      );
      for (final e in rows.evaluate()) {
        final box = e.renderObject! as RenderBox;
        final whole = box.localToGlobal(Offset.zero) & box.size;
        if (whole.top < viewport.bottom && whole.bottom > viewport.bottom) {
          crossings++;
        }
        final shown = whole.intersect(viewport);
        if (shown.isEmpty || shown.height <= 0) continue;
        final band = shown.deflate(0.5);
        for (final corner in [
          band.topLeft,
          band.topRight,
          band.bottomLeft,
          band.bottomRight,
        ]) {
          expect(outline.contains(corner), isTrue, reason: '$corner of $e');
        }
      }
    }
    expect(crossings, greaterThanOrEqualTo(2), reason: 'rows cut at the stop');
  });

  group('an end of a scrolling select with no rows past it clips nothing', () {
    Widget select(int count, int value) => SizedBox(
      width: 220,
      child: CloudySelect<int>(
        value: value,
        options: [
          for (var i = 0; i < count; i++)
            CloudySelectOption(value: i, label: 'Option $i'),
        ],
        onChanged: (_) {},
        semanticLabel: 'Count',
      ),
    );

    Rect option(WidgetTester tester, int i) => tester.getRect(
      find
          .ancestor(
            of: find.descendant(
              of: find.byKey(const ValueKey('cloudySelectMenu')),
              matching: find.text('Option $i'),
            ),
            matching: find.byType(GestureDetector),
          )
          .first,
    );

    // The picked row's two corners on one side, 14px square each: a clip
    // resting on the row's own edge would trim their arcs a second time.
    Future<List<Color>> corners(
      WidgetTester tester,
      Rect row, {
      required bool top,
    }) async {
      final (bytes, width) = await _pixels(tester);
      final y0 = (top ? row.top - 2 : row.bottom - 12).floor();
      return [
        for (final x0 in [row.left.floor() - 2, row.right.floor() - 12])
          for (var y = y0; y < y0 + 14; y++)
            for (var x = x0; x < x0 + 14; x++)
              _at(bytes, width, Offset(x + 0.5, y + 0.5)),
      ];
    }

    testWidgets('the picked first row at rest', (tester) async {
      await tester.pumpWidget(_app(select(3, 0)));
      await tester.tap(find.byType(CloudySelect<int>));
      await tester.pumpAndSettle();
      final still = await corners(tester, option(tester, 0), top: true);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(select(20, 0)));
      await tester.tap(find.byType(CloudySelect<int>));
      await tester.pumpAndSettle();
      expect(await corners(tester, option(tester, 0), top: true), still);
    });

    testWidgets('the picked last row scrolled to the end', (tester) async {
      await tester.pumpWidget(_app(select(3, 2)));
      await tester.tap(find.byType(CloudySelect<int>));
      await tester.pumpAndSettle();
      final still = await corners(tester, option(tester, 2), top: false);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(select(20, 19)));
      await tester.tap(find.byType(CloudySelect<int>));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('cloudySelectMenu')),
        const Offset(0, -4000),
      );
      await tester.pumpAndSettle();
      expect(await corners(tester, option(tester, 19), top: false), still);
    });
  });

  group('the dark row line reads on a card; light holds its value', () {
    for (final (brightness, line) in [
      // Chrome's readback of --line-soft, oklch(0.3379 0.036 268) and
      // oklch(0.920 0.014 268).
      (Brightness.dark, const Color(0xFF2F374A)),
      (Brightness.light, const Color(0xFFE0E4EE)),
    ]) {
      testWidgets(brightness.name, (tester) async {
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 360,
              child: CloudySettingsCard(
                rows: [
                  for (final label in ['One', 'Two'])
                    CloudySettingRow(
                      label: label,
                      value: true,
                      onChanged: (_) {},
                    ),
                ],
              ),
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final divider = tester.getRect(
          find.byKey(const ValueKey('cloudySettingDivider')),
        );
        final (bytes, width) = await _pixels(tester);
        expect(_at(bytes, width, divider.center), line);
      });
    }
  });
}

/// A menu the test opens through its anchor.
class _Menu extends StatefulWidget {
  const new({required this.items});

  final List<CloudyMenuEntry> items;

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => CloudyMenu(
    open: _open,
    onOpenChanged: (open) => setState(() => _open = open),
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: widget.items,
  );
}

/// An open palette holding [groups].
class _Palette extends StatefulWidget {
  const new({required this.groups});

  final List<CloudyPaletteGroup> groups;

  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  bool _open = true;
  String _query = '';

  @override
  Widget build(BuildContext context) => CloudyCommandPalette(
    open: _open,
    onOpenChanged: (open) => setState(() => _open = open),
    query: _query,
    onQueryChanged: (query) => setState(() => _query = query),
    groups: widget.groups,
  );
}
