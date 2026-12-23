// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyNavRail's head order past the left-to-right fine-pointer case
// test/nav_rail_brand_test.dart's 'the head order' pins: right to left, the
// Android router, and a page beside the rail. The web's DOM keeps
// `.sidebar-logo` ahead of `.sidebar-collapse` in every state, so Tab and a
// screen reader meet the link before the chevron and the rows after both.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

const List<CloudyNavGroup> _groups = [
  CloudyNavGroup(
    label: 'Foundation',
    items: [CloudyNavItem('Colors'), CloudyNavItem('Inputs')],
  ),
];

final Finder _link = find.byKey(const ValueKey('cloudyNavBrandLink'));
final Finder _collapse = find.byKey(const ValueKey('cloudyNavCollapse'));
final Finder _firstRow = find.byKey(const ValueKey('cloudyNavRow0'));

Widget _rail({required bool collapsed}) => CloudyNavRail(
  groups: _groups,
  selectedIndex: 0,
  onSelected: (_) {},
  collapsed: collapsed,
  brand: CloudyNavBrand(name: 'Acme', onPressed: () {}),
  onCollapsedChanged: (_) {},
);

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  TextDirection direction = TextDirection.ltr,
  bool router = false,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) {
    final app = Directionality(
      textDirection: direction,
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    );
    return router ? CloudyHitAreaRouter(child: app) : app;
  },
  home: Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(height: 600, child: child),
  ),
);

/// Asserts the reader meets the link, then the chevron, then the first row.
void _expectReadOrder(WidgetTester tester, {required bool collapsed}) {
  final labels = tester.semantics
      .simulatedAccessibilityTraversal()
      .map((n) => n.label)
      .toList();
  final link = labels.indexOf('Acme');
  final chevron = labels.indexOf(
    collapsed ? 'Expand sidebar' : 'Collapse sidebar',
  );
  final row = labels.indexOf('Colors');
  expect(link, isNonNegative, reason: '$labels');
  expect(link < chevron && chevron < row, isTrue, reason: '$labels');
}

/// Presses Tab once per finder and asserts each lands focus on it in turn.
Future<void> _expectTabs(WidgetTester tester, List<Finder> stops) async {
  for (final (i, stop) in stops.indexed) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.getSemantics(stop).flagsCollection.isFocused,
      Tristate.isTrue,
      reason: 'Tab ${i + 1}',
    );
  }
}

/// The web's shell: the rail, then a page whose header holds controls level
/// with the head, its title under them and a body action below.
Widget _pageApp(
  Widget rail, {
  TargetPlatform platform = TargetPlatform.macOS,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) {
    final app = Directionality(
      textDirection: direction,
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    );
    return platform == TargetPlatform.android
        ? CloudyHitAreaRouter(child: app)
        : app;
  },
  home: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      rail,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TextButton(onPressed: () {}, child: const Text('Search')),
                TextButton(onPressed: () {}, child: const Text('Account')),
              ],
            ),
            const Text('Page title'),
            TextButton(onPressed: () {}, child: const Text('Body action')),
          ],
        ),
      ),
    ],
  ),
);

/// The focused node's label as a platform reads it, or null.
String? _focusedLabel(WidgetTester tester) {
  var root = tester.getSemantics(find.byType(CloudyNavRail));
  while (root.parent != null) {
    root = root.parent!;
  }
  String? out;
  void walk(SemanticsNode n) {
    final data = n.getSemanticsData();
    if (data.flagsCollection.isFocused == Tristate.isTrue) out = data.label;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(root);
  return out;
}

/// Presses each key in turn and records where focus went.
Future<List<String?>> _press(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
) async {
  final out = <String?>[];
  for (final key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pump();
    out.add(_focusedLabel(tester));
  }
  return out;
}

/// Puts focus on the chevron directly, as a click or a reader would.
Future<void> _focusChevron(WidgetTester tester) async {
  tester
      .widget<Focus>(
        find.descendant(of: _collapse, matching: find.byType(Focus)).first,
      )
      .focusNode!
      .requestFocus();
  // The focus manager applies a request in a microtask, after this frame.
  await tester.pump();
  await tester.pump();
}

void main() {
  for (final collapsed in [false, true]) {
    group('collapsed $collapsed', () {
      testWidgets('right to left: the reader and Tab keep the link first', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(_rail(collapsed: collapsed), direction: TextDirection.rtl),
        );
        await tester.pumpAndSettle();
        _expectReadOrder(tester, collapsed: collapsed);
        await _expectTabs(tester, [_link, _collapse, _firstRow]);
        handle.dispose();
      });

      testWidgets('android under the router: the reader and Tab keep the link '
          'first', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            _rail(collapsed: collapsed),
            platform: TargetPlatform.android,
            router: true,
          ),
        );
        await tester.pumpAndSettle();
        _expectReadOrder(tester, collapsed: collapsed);
        await _expectTabs(tester, [_link, _collapse, _firstRow]);
        handle.dispose();
      });

      testWidgets('android under the router: the node holding the chevron '
          'covers its 48 ring', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            _rail(collapsed: collapsed),
            platform: TargetPlatform.android,
            router: true,
          ),
        );
        await tester.pumpAndSettle();
        final chevron = tester.getSemantics(_collapse);
        final ring = semanticsRectInView(tester, chevron);
        expect(ring.size, const Size.square(androidTarget));
        final holder = semanticsRectInView(tester, chevron.parent!);
        expect(
          holder.contains(ring.topLeft) &&
              holder.contains(ring.bottomRight - const Offset(0.01, 0.01)),
          isTrue,
          reason: 'holder $holder, ring $ring',
        );
        // Every node up to the head's level holds at least the ring, the one
        // keeping the chevron's place where a page's nodes sort included.
        for (var n = chevron.parent; n != null; n = n.parent) {
          final rect = semanticsRectInView(tester, n);
          expect(
            rect.contains(ring.topLeft) &&
                rect.contains(ring.bottomRight - const Offset(0.01, 0.01)),
            isTrue,
            reason: 'node #${n.id} $rect, ring $ring',
          );
        }
        handle.dispose();
      });

      testWidgets('a page node level with the folded chevron never comes '
          'between the link and the chevron', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _rail(collapsed: collapsed),
                // 4..44: level with the folded chevron (16..42), clear of
                // the folded mark (50..78), so a reader sorting the page by
                // geometry alone puts it between the two.
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 16),
                  child: Semantics(
                    container: true,
                    label: 'Page bar',
                    child: const SizedBox(width: 200, height: 40),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        _expectReadOrder(tester, collapsed: collapsed);
        final labels = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((n) => n.label)
            .toList();
        final chevron = labels.indexOf(
          collapsed ? 'Expand sidebar' : 'Collapse sidebar',
        );
        expect(chevron, labels.indexOf('Acme') + 1, reason: '$labels');
        handle.dispose();
      });
    });
  }

  group('beside a page', () {
    for (final platform in [
      TargetPlatform.macOS,
      TargetPlatform.android,
      TargetPlatform.iOS,
    ]) {
      testWidgets('Tab takes one sequence open and folded, '
          '${platform.name}', (tester) async {
        final handle = tester.ensureSemantics();
        Future<List<String?>> tabs({required bool collapsed}) async {
          await tester.pumpWidget(
            _pageApp(_rail(collapsed: collapsed), platform: platform),
          );
          await tester.pumpAndSettle();
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          return await _press(tester, List.filled(7, LogicalKeyboardKey.tab));
        }

        final open = await tabs(collapsed: false);
        expect(open, [
          'Acme',
          'Collapse sidebar',
          'Colors',
          'Inputs',
          'Search',
          'Account',
          'Body action',
        ]);
        final folded = await tabs(collapsed: true);
        expect(folded, [
          'Acme',
          'Expand sidebar',
          'Colors',
          'Inputs',
          'Search',
          'Account',
          'Body action',
        ]);
        handle.dispose();
      });
    }

    // The page's own reading order, measured on f0b8437 with the same page:
    // the rail must not move a page node, whatever the geometry makes of it.
    const baseOrders = <(TargetPlatform, TextDirection, bool), List<String>>{
      (TargetPlatform.macOS, TextDirection.ltr, false): [
        'Search', 'Account', 'Body action', 'Page title', //
      ],
      (TargetPlatform.macOS, TextDirection.ltr, true): [
        'Search', 'Account', 'Page title', 'Body action', //
      ],
      (TargetPlatform.macOS, TextDirection.rtl, false): [
        'Account', 'Page title', 'Search', 'Body action', //
      ],
      (TargetPlatform.macOS, TextDirection.rtl, true): [
        'Account', 'Search', 'Page title', 'Body action', //
      ],
      (TargetPlatform.android, TextDirection.ltr, false): [
        'Search', 'Account', 'Body action', 'Page title', //
      ],
      (TargetPlatform.android, TextDirection.ltr, true): [
        'Search', 'Account', 'Body action', 'Page title', //
      ],
      (TargetPlatform.android, TextDirection.rtl, false): [
        'Account', 'Page title', 'Search', 'Body action', //
      ],
      (TargetPlatform.android, TextDirection.rtl, true): [
        'Account', 'Page title', 'Search', 'Body action', //
      ],
      (TargetPlatform.iOS, TextDirection.ltr, false): [
        'Search', 'Account', 'Body action', 'Page title', //
      ],
      (TargetPlatform.iOS, TextDirection.ltr, true): [
        'Search', 'Account', 'Body action', 'Page title', //
      ],
      (TargetPlatform.iOS, TextDirection.rtl, false): [
        'Account', 'Page title', 'Search', 'Body action', //
      ],
      (TargetPlatform.iOS, TextDirection.rtl, true): [
        'Account', 'Page title', 'Search', 'Body action', //
      ],
    };
    for (final MapEntry(key: (platform, direction, collapsed), value: page)
        in baseOrders.entries) {
      testWidgets('the reader keeps the page order and the head together, '
          '${platform.name} ${direction.name} collapsed $collapsed', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _pageApp(
            _rail(collapsed: collapsed),
            platform: platform,
            direction: direction,
          ),
        );
        await tester.pumpAndSettle();
        final labels = [
          for (final n in tester.semantics.simulatedAccessibilityTraversal())
            n.getSemanticsData().label,
        ];
        expect(labels.where(page.contains).toList(), page, reason: '$labels');
        final link = labels.indexOf('Acme');
        expect(link, isNonNegative, reason: '$labels');
        expect(
          labels[link + 1],
          collapsed ? 'Expand sidebar' : 'Collapse sidebar',
          reason: '$labels',
        );
        handle.dispose();
      });
    }

    testWidgets('a plain wordmark keeps its own box', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _pageApp(
          CloudyNavRail(
            groups: _groups,
            selectedIndex: 0,
            onSelected: (_) {},
            brand: const CloudyNavBrand(name: 'Acme'),
            onCollapsedChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final wordmark = tester.semantics
          .simulatedAccessibilityTraversal()
          .firstWhere((n) => n.getSemanticsData().label == 'Acme');
      // Measured: the Acme wordmark's own text box (41.5 wide), clear of the
      // chevron.
      expect(
        semanticsRectInView(tester, wordmark),
        rectMoreOrLessEquals(
          const Rect.fromLTWH(60, 24, 41.5, 20),
          epsilon: 0.1,
        ),
      );
      handle.dispose();
    });
  });

  group('arrow keys', () {
    // Each sequence's landing spots measured on f0b8437 with this page.
    testWidgets('chevron, Right, Left, Left reaches the link, open', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_pageApp(_rail(collapsed: false)));
      await tester.pumpAndSettle();
      await _focusChevron(tester);
      expect(_focusedLabel(tester), 'Collapse sidebar');
      expect(
        await _press(tester, [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowLeft,
        ]),
        ['Search', 'Collapse sidebar', 'Acme'],
      );
      handle.dispose();
    });

    testWidgets('chevron, Down, Down, Up, Up comes back to the chevron, '
        'folded', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_pageApp(_rail(collapsed: true)));
      await tester.pumpAndSettle();
      await _focusChevron(tester);
      expect(_focusedLabel(tester), 'Expand sidebar');
      expect(
        await _press(tester, [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowUp,
        ]),
        ['Acme', 'Colors', 'Acme', 'Expand sidebar'],
      );
      handle.dispose();
    });

    testWidgets('the rail keeps one traversal policy through a fold', (
      tester,
    ) async {
      await tester.pumpWidget(_pageApp(const _Folding()));
      await tester.pumpAndSettle();
      FocusTraversalPolicy? policy() =>
          FocusTraversalGroup.maybeOf(tester.element(_link));
      final before = policy();
      expect(before, isNotNull);
      await tester.tap(_collapse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(identical(policy(), before), isTrue);
      await tester.pumpAndSettle();
      expect(identical(policy(), before), isTrue);
    });
  });
}

/// A rail holding its own fold.
class _Folding extends StatefulWidget {
  // A named type reads as the rest of the package's widgets do.
  // ignore: unnecessary_type_name_in_constructor
  const _Folding();

  @override
  State<_Folding> createState() => _FoldingState();
}

class _FoldingState extends State<_Folding> {
  bool collapsed = false;

  @override
  Widget build(BuildContext context) => CloudyNavRail(
    groups: _groups,
    selectedIndex: 0,
    onSelected: (_) {},
    collapsed: collapsed,
    brand: CloudyNavBrand(name: 'Acme', onPressed: () {}),
    onCollapsedChanged: (v) => setState(() => collapsed = v),
  );
}
