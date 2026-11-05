// The Android hit area pins ("44 look, 48 hit on Android"): under the root
// router a 44px box keeps its layout and takes a tap anywhere in the 48x48
// rect centred on it, in a tight row, a card's form column and a list row; a
// tap on a neighbour's own box, on anything painted over the ring, or near a
// hidden box never routes, and a surface painted under the control does not
// stop it; the semantics rect is the ring only where a router makes it real;
// iOS, macOS and an app without the router keep the box as the target.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

void main() {
  late Map<String, int> taps;
  setUp(() => taps = {});
  void tap(String label) => taps[label] = (taps[label] ?? 0) + 1;
  int count() => taps.values.fold(0, (a, b) => a + b);
  final a = find.byKey(const ValueKey('A'));
  final b = find.byKey(const ValueKey('B'));

  /// A 44px box that is its own labelled button.
  Widget box(String label) => CloudyHitArea(
    child: Semantics(
      label: label,
      button: true,
      onTap: () => tap(label),
      child: GestureDetector(
        key: ValueKey(label),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () => tap(label),
        child: const SizedBox.square(dimension: 44),
      ),
    ),
  );

  /// Two boxes in a tight row, 8px apart.
  Widget row() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [box('A'), const SizedBox(width: 8), box('B')],
  );

  /// A sliver holding A 20px from its left and [top] px from its top, as tall
  /// as A plus [top].
  Widget sliverA({double top = 0}) => SliverToBoxAdapter(
    child: Padding(
      padding: EdgeInsets.only(left: 20, top: top),
      child: Align(alignment: Alignment.topLeft, child: box('A')),
    ),
  );

  /// A sliver of a plain [height]px box keyed [key], which takes no tap.
  Widget fillSliver(String key, {double height = 200}) => SliverToBoxAdapter(
    child: ColoredBox(
      key: ValueKey(key),
      color: const Color(0xFF000000),
      child: SizedBox(height: height),
    ),
  );

  /// A 200x300 scroll view of [slivers].
  Widget scroll(
    List<Widget> slivers, {
    SliverPaintOrder paintOrder = SliverPaintOrder.firstIsTop,
    bool reverse = false,
    ScrollController? controller,
  }) => SizedBox(
    width: 200,
    height: 300,
    child: CustomScrollView(
      controller: controller,
      paintOrder: paintOrder,
      reverse: reverse,
      slivers: slivers,
    ),
  );

  Future<void> tapExpect(
    WidgetTester tester,
    Offset point,
    Map<String, int> expected,
  ) async {
    taps = {};
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(taps, expected, reason: '$point');
  }

  testWidgets('android: the box keeps 44 and the 48 ring takes a tap', (
    tester,
  ) async {
    Future<void> pump() =>
        tester.pumpWidget(routedApp(TargetPlatform.android, box('A')));
    await pump();
    expect(tester.getSize(a), const Size(44, 44));
    final rect = tester.getRect(a);
    expect(
      await countTaps(tester, ringPoints(rect), pump: pump, count: count),
      4,
    );
    expect(
      await countTaps(
        tester,
        [rect.topLeft - const Offset(1.5, 1.5)],
        pump: pump,
        count: count,
      ),
      1,
    );
    expect(
      await countTaps(tester, pastRingPoints(rect), pump: pump, count: count),
      0,
    );
  });

  testWidgets('android: in a tight row a tap 1px off a box fires it', (
    tester,
  ) async {
    await tester.pumpWidget(routedApp(TargetPlatform.android, row()));
    final left = tester.getRect(a);
    final right = tester.getRect(b);
    await tapExpect(tester, Offset(left.center.dx, left.top - 1), {'A': 1});
    await tapExpect(tester, Offset(right.center.dx, right.bottom + 1), {
      'B': 1,
    });
    // In the 8px gap the nearer box takes it.
    await tapExpect(tester, Offset(left.right + 1, left.center.dy), {'A': 1});
    await tapExpect(tester, Offset(right.left - 1, right.center.dy), {'B': 1});
  });

  testWidgets("android: a card's form column routes each ring to its box", (
    tester,
  ) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [box('A'), const SizedBox(height: 8), box('B')],
          ),
        ),
      ),
    );
    final top = tester.getRect(a);
    final bottom = tester.getRect(b);
    await tapExpect(tester, Offset(top.center.dx, top.top - 1), {'A': 1});
    await tapExpect(tester, Offset(top.center.dx, top.bottom + 1), {'A': 1});
    await tapExpect(tester, Offset(bottom.center.dx, bottom.top - 1), {'B': 1});
    await tapExpect(tester, Offset(bottom.center.dx, bottom.bottom + 1), {
      'B': 1,
    });
  });

  testWidgets('android: in a list row a ring tap fires the box and a drag '
      'still scrolls the list', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 200,
          height: 300,
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.all(20),
            children: [box('A'), const SizedBox(height: 2000)],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    await tapExpect(tester, Offset(rect.center.dx, rect.top - 1), {'A': 1});
    taps = {};
    await tester.dragFrom(
      Offset(rect.center.dx, rect.bottom + 1),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
    expect(controller.offset, greaterThan(0));
  });

  testWidgets("a tap on a neighbour's own box stays the neighbour's", (
    tester,
  ) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        Column(mainAxisSize: MainAxisSize.min, children: [box('A'), box('B')]),
      ),
    );
    final top = tester.getRect(a);
    final bottom = tester.getRect(b);
    expect(top.bottom, bottom.top);
    await tapExpect(tester, Offset(top.center.dx, top.bottom - 1), {'A': 1});
    await tapExpect(tester, Offset(bottom.center.dx, bottom.top + 1), {'B': 1});
  });

  testWidgets('a ring never reaches under something painted over it', (
    tester,
  ) async {
    // A plain box painted over the ring above A, stopping at A's top edge.
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            children: [
              Positioned(left: 20, top: 20, child: box('A')),
              const Positioned(
                left: 0,
                top: 0,
                width: 100,
                height: 20,
                child: ColoredBox(
                  key: ValueKey('cover'),
                  color: Color(0xFF000000),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    expect(
      rect.top,
      tester.getRect(find.byKey(const ValueKey('cover'))).bottom,
    );
    await tapExpect(tester, Offset(rect.center.dx, rect.top - 1), {});
    // The open side still routes.
    await tapExpect(tester, Offset(rect.center.dx, rect.bottom + 1), {'A': 1});
  });

  testWidgets('a ring reaches over a surface painted under it', (tester) async {
    // The control sits on a plain surface, the way the code copy sits on its
    // pre; the surface is painted first, so the ring is on top of it.
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(
                  key: ValueKey('surface'),
                  color: Color(0xFF000000),
                ),
              ),
              Positioned(left: 20, top: 20, child: box('A')),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    await tapExpect(tester, Offset(rect.center.dx, rect.top - 1), {'A': 1});
    await tapExpect(tester, Offset(rect.right + 1, rect.center.dy), {'A': 1});
  });

  testWidgets('a hidden box takes no ring tap', (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            children: [
              Positioned(left: 20, top: 20, child: Offstage(child: box('A'))),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(
      find.byType(CloudyHitArea, skipOffstage: false),
    );
    await tapExpect(tester, Offset(rect.center.dx, rect.top - 1), {});
  });

  testWidgets('the semantics rect is the ring only under a router', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(routedApp(TargetPlatform.android, row()));
    expect(
      tester.getSemantics(find.bySemanticsLabel('A')).rect,
      const Rect.fromLTRB(-2, -2, 46, 46),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    await tester.pumpWidget(
      routedApp(TargetPlatform.android, row(), router: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('A')).rect,
      const Rect.fromLTRB(0, 0, 44, 44),
    );
    handle.dispose();
  });

  testWidgets('in a scroll view a ring reaches over a later sliver, which '
      'paints under the one before it', (tester) async {
    // A viewport paints its slivers last to first
    // (`SliverPaintOrder.firstIsTop`, the default), so the second sliver's box
    // is painted before (under) the first one's control.
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 200,
          height: 300,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(left: 20, top: 20),
                  child: Align(alignment: Alignment.topLeft, child: box('A')),
                ),
              ),
              const SliverToBoxAdapter(
                child: ColoredBox(
                  key: ValueKey('below'),
                  color: Color(0xFF000000),
                  child: SizedBox(height: 200),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final below = Offset(rect.center.dx, rect.bottom + 1);
    expect(
      tester.getRect(find.byKey(const ValueKey('below'))).contains(below),
      isTrue,
    );
    await tapExpect(tester, below, {'A': 1});
  });

  testWidgets('in a main-axis sliver group a ring reaches over a later '
      'sliver, which paints under the one before it', (tester) async {
    // The group paints its last sliver first, so the second sliver's box is
    // painted before (under) the first one's control.
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 200,
          height: 300,
          child: CustomScrollView(
            slivers: [
              SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 20, top: 20),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: box('A'),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: ColoredBox(
                      key: ValueKey('below'),
                      color: Color(0xFF000000),
                      child: SizedBox(height: 200),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final below = Offset(rect.center.dx, rect.bottom + 1);
    expect(
      tester.getRect(find.byKey(const ValueKey('below'))).contains(below),
      isTrue,
    );
    await tapExpect(tester, below, {'A': 1});
  });

  /// Taps [point], which must lie on the box keyed [cover], expecting [taps].
  Future<void> tapOver(
    WidgetTester tester,
    String cover,
    Offset point,
    Map<String, int> expected,
  ) async {
    expect(
      tester.getRect(find.byKey(ValueKey(cover))).contains(point),
      isTrue,
      reason: '$point on $cover',
    );
    await tapExpect(tester, point, expected);
  }

  testWidgets('in a scroll view a ring never reaches under an earlier sliver, '
      'which paints over the one after it', (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        scroll([fillSliver('above', height: 100), sliverA(), fillSliver('x')]),
      ),
    );
    final rect = tester.getRect(a);
    await tapOver(tester, 'above', Offset(rect.center.dx, rect.top - 1), {});
  });

  testWidgets('under SliverPaintOrder.lastIsTop a ring never reaches under a '
      'later sliver, and reaches over an earlier one', (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        scroll([
          fillSliver('above', height: 100),
          sliverA(),
          fillSliver('below'),
        ], paintOrder: SliverPaintOrder.lastIsTop),
      ),
    );
    final rect = tester.getRect(a);
    await tapOver(tester, 'below', Offset(rect.center.dx, rect.bottom + 1), {});
    await tapOver(tester, 'above', Offset(rect.center.dx, rect.top - 1), {
      'A': 1,
    });
  });

  for (final appBar in [false, true]) {
    testWidgets('a ring never reaches under a pinned '
        '${appBar ? 'SliverAppBar' : 'SliverPersistentHeader'} over it', (
      tester,
    ) async {
      // Scrolled so A's top sits 1px below the 56px header's bottom edge.
      final controller = ScrollController(initialScrollOffset: 99);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.android,
          scroll(controller: controller, [
            if (appBar)
              const SliverAppBar(
                pinned: true,
                flexibleSpace: SizedBox.expand(key: ValueKey('header')),
              )
            else
              SliverPersistentHeader(pinned: true, delegate: _Header()),
            fillSliver('gap', height: 100),
            sliverA(),
            fillSliver('rest', height: 1000),
          ]),
        ),
      );
      final rect = tester.getRect(a);
      await tapOver(
        tester,
        'header',
        Offset(rect.center.dx, rect.top - 1.5),
        {},
      );
    });
  }

  testWidgets('in a nested main-axis sliver group a ring never reaches under '
      'an earlier sliver of the outer group', (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        scroll([
          SliverMainAxisGroup(
            slivers: [
              fillSliver('above', height: 100),
              SliverMainAxisGroup(slivers: [sliverA()]),
              fillSliver('below'),
            ],
          ),
        ]),
      ),
    );
    final rect = tester.getRect(a);
    await tapOver(tester, 'above', Offset(rect.center.dx, rect.top - 1), {});
    await tapOver(tester, 'below', Offset(rect.center.dx, rect.bottom + 1), {
      'A': 1,
    });
  });

  testWidgets('in a reversed scroll view a ring reaches past the visual top '
      "of a control flush with its sliver's edge", (tester) async {
    // Reversed, a sliver's visual top is its main-axis far end, which its own
    // hit test leaves out; the later sliver above paints under A.
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        scroll(reverse: true, [sliverA(), fillSliver('later')]),
      ),
    );
    final rect = tester.getRect(a);
    await tapOver(tester, 'later', Offset(rect.center.dx, rect.top - 1), {
      'A': 1,
    });
  });

  testWidgets('in a reversed horizontal scroll view a ring reaches past the '
      "visual left of a control flush with its sliver's edge", (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        SizedBox(
          width: 300,
          height: 200,
          child: CustomScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Align(alignment: Alignment.topLeft, child: box('A')),
                ),
              ),
              const SliverToBoxAdapter(
                child: ColoredBox(
                  key: ValueKey('later'),
                  color: Color(0xFF000000),
                  child: SizedBox(width: 200),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    await tapOver(tester, 'later', Offset(rect.left - 1, rect.center.dy), {
      'A': 1,
    });
  });

  testWidgets('a box under 1px on an axis still takes a ring tap', (
    tester,
  ) async {
    // One frame of a size reveal can hold a control thinner than the routed
    // point's inset from both edges.
    for (final extent in [0.6, 0.4]) {
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.android,
          CloudyHitArea(
            child: GestureDetector(
              key: const ValueKey('A'),
              behavior: HitTestBehavior.opaque,
              onTap: () => tap('A'),
              child: SizedBox(width: extent, height: 44),
            ),
          ),
        ),
      );
      final rect = tester.getRect(a);
      expect(rect.width, moreOrLessEquals(extent));
      await tapExpect(tester, Offset(rect.left - 10, rect.center.dy), {'A': 1});
    }
  });

  testWidgets('iOS, macOS and an app without the router: the box is the '
      'target', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (name, platform, router) in [
      ('iOS', TargetPlatform.iOS, true),
      ('macOS', TargetPlatform.macOS, true),
      ('android without router', TargetPlatform.android, false),
    ]) {
      // Settled: MaterialApp animates a theme change, platform included.
      Future<void> pump() async {
        await tester.pumpWidget(routedApp(platform, row(), router: router));
        await tester.pumpAndSettle();
      }

      await pump();
      expect(tester.getSize(a), const Size(44, 44), reason: name);
      expect(
        tester.getSemantics(find.bySemanticsLabel('A')).rect,
        const Rect.fromLTRB(0, 0, 44, 44),
        reason: name,
      );
      expect(
        await countTaps(
          tester,
          ringPoints(tester.getRect(a)),
          pump: pump,
          count: count,
        ),
        0,
        reason: name,
      );
    }
    handle.dispose();
  });

  testWidgets('the theme builder installs the router', (tester) async {
    await tester.pumpWidget(
      CloudyThemeBuilder(
        builder: (context, theme) => MaterialApp(
          theme: theme.copyWith(platform: TargetPlatform.android),
          home: Center(child: row()),
        ),
      ),
    );
    final left = tester.getRect(a);
    await tapExpect(tester, Offset(left.center.dx, left.top - 1), {'A': 1});
  });
}

/// A 56px pinned header box keyed `header`, which takes no tap.
class _Header extends SliverPersistentHeaderDelegate {
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const ColoredBox(
        key: ValueKey('header'),
        color: Color(0xFF000000),
        child: SizedBox.expand(),
      );

  @override
  double get maxExtent => 56;

  @override
  double get minExtent => 56;

  @override
  bool shouldRebuild(_Header oldDelegate) => false;
}
