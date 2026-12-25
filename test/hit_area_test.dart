// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hit area pins: under the root
// router a 44px box keeps its layout and takes a tap from every pointer but a
// mouse and a trackpad anywhere in the 48x48 rect centred on it, in a tight
// row, a card's form column and a list row, while no pointer hovers it from
// there; a
// tap on a neighbour's own box, on anything painted over the ring, or near a
// hidden box never routes, and a surface painted under the control does not
// stop it; the semantics rect is the ring only where a router makes it real;
// macOS and an app without the router keep the box as the target, and so
// does iOS outside the small controls, whose ring reaches 44 there.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, TapGestureRecognizer;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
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

  // The small control is a filter chip: its ring band lies 10pt above its box
  // on iOS and 12dp on Android, so a neighbour flush above it holds those
  // pixels. The chip stands for every family with a ring band: the rule is
  // the router's, not a family's.
  Widget chip() => CloudyTag(
    'degraded',
    variant: CloudyTagVariant.info,
    dot: true,
    onRemove: () => tap('chip'),
    removeLabel: 'Remove the degraded filter',
  );

  final chipBody = find.byKey(const ValueKey('cloudyTagBody'));

  /// A neighbour flush above the chip.
  Widget chipUnder(Widget neighbour) => Material(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [neighbour, chip()],
    ),
  );

  /// The neighbour's bottom pixels reach the neighbour, never the chip, and
  /// the chip still takes its own box.
  Future<void> expectNeighbourOwnBox(
    WidgetTester tester, {
    required TargetPlatform platform,
    required Widget neighbour,
    required Finder box,
  }) async {
    await tester.pumpWidget(routedApp(platform, chipUnder(neighbour)));
    final neighbourRect = tester.getRect(box);
    final chipRect = tester.getRect(chipBody);
    expect(chipRect.top, neighbourRect.bottom, reason: '$platform flush');
    for (final dy in [1.0, 5.0, 9.0]) {
      await tapExpect(
        tester,
        Offset(neighbourRect.center.dx, neighbourRect.bottom - dy),
        {'neighbour': 1},
      );
    }
    await tapExpect(tester, Offset(chipRect.center.dx, chipRect.center.dy), {
      'chip': 1,
    });
  }

  testWidgets("the ring never takes a tap on a tappable neighbour kind's "
      'own pixels', (tester) async {
    const well = Color(0xFF202020);
    final kinds = <(String, Widget, Finder)>[
      (
        'list tile',
        ListTile(
          key: const ValueKey('N'),
          onTap: () => tap('neighbour'),
          title: const Text('row'),
        ),
        find.byKey(const ValueKey('N')),
      ),
      (
        'text button',
        TextButton(
          key: const ValueKey('N'),
          onPressed: () => tap('neighbour'),
          child: const Text('skip'),
        ),
        find.byKey(const ValueKey('N')),
      ),
      (
        'ink well',
        InkWell(
          key: const ValueKey('N'),
          onTap: () => tap('neighbour'),
          child: const ColoredBox(
            color: well,
            child: SizedBox.square(dimension: 40),
          ),
        ),
        find.byKey(const ValueKey('N')),
      ),
      (
        'tap detector',
        GestureDetector(
          key: const ValueKey('N'),
          behavior: HitTestBehavior.opaque,
          onTap: () => tap('neighbour'),
          child: const ColoredBox(
            color: well,
            child: SizedBox.square(dimension: 40),
          ),
        ),
        find.byKey(const ValueKey('N')),
      ),
      (
        'interactive card',
        CloudyCard(
          key: const ValueKey('N'),
          onTap: () => tap('neighbour'),
          child: const SizedBox(width: 120, height: 40),
        ),
        find.byKey(const ValueKey('N')),
      ),
      (
        'table row',
        SizedBox(
          key: const ValueKey('N'),
          width: 760,
          child: CloudyDataTable(
            columns: const [
              CloudyTableColumn(label: 'Service'),
              CloudyTableColumn(label: 'Region'),
            ],
            rows: const [
              CloudyTableRow(
                key: 'r',
                selectLabel: 'Select the row',
                cells: [Text('api-gateway'), Text('us-east-1')],
              ),
            ],
            onSelectionChanged: (_) => tap('neighbour'),
          ),
        ),
        find.byKey(const ValueKey('N')),
      ),
    ];
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final (_, neighbour, box) in kinds) {
        await expectNeighbourOwnBox(
          tester,
          platform: platform,
          neighbour: neighbour,
          box: box,
        );
      }
    }
  });

  // Linked text flush above the chip, start-aligned so the taps sit inside
  // the chip's ring band: a tap 5 or 9px above the paragraph's bottom edge
  // lands on the span's own glyphs.
  testWidgets("the ring never takes a tap on an inline link's own pixels", (
    tester,
  ) async {
    final link = TapGestureRecognizer()..onTap = () => tap('link');
    addTearDown(link.dispose);
    Widget paragraph() => SizedBox(
      key: const ValueKey('N'),
      width: 300,
      child: Text.rich(
        TextSpan(text: 'more about filters ' * 8, recognizer: link),
        maxLines: 3,
        overflow: TextOverflow.clip,
      ),
    );
    Widget tree() => Material(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [paragraph(), chip()],
      ),
    );
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(routedApp(platform, tree()));
      await tester.pumpAndSettle();
      final linkRect = tester.getRect(find.byKey(const ValueKey('N')));
      final chipRect = tester.getRect(chipBody);
      expect(chipRect.top, linkRect.bottom, reason: '$platform flush');
      for (final dy in [5.0, 9.0]) {
        await tapExpect(
          tester,
          Offset(linkRect.left + 30, linkRect.bottom - dy),
          {'link': 1},
        );
      }
      await tapExpect(tester, Offset(chipRect.center.dx, chipRect.center.dy), {
        'chip': 1,
      });
    }
  });

  testWidgets('the ring routes over a text span with no recognizer', (
    tester,
  ) async {
    Widget paragraph() => SizedBox(
      key: const ValueKey('N'),
      width: 300,
      child: Text.rich(
        TextSpan(text: 'more about filters ' * 8),
        maxLines: 3,
        overflow: TextOverflow.clip,
      ),
    );
    Widget tree() => Material(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [paragraph(), chip()],
      ),
    );
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(routedApp(platform, tree()));
      await tester.pumpAndSettle();
      final textRect = tester.getRect(find.byKey(const ValueKey('N')));
      for (final dy in [2.0, 3.0]) {
        await tapExpect(
          tester,
          Offset(textRect.left + 30, textRect.bottom - dy),
          {'chip': 1},
        );
      }
    }
  });

  testWidgets('the ring never takes a tap on a beside neighbour of a narrow '
      'control', (tester) async {
    // The chip's box is wider than the touch floor, so its ring has no side
    // band; a narrow marked control has one, and the rule is the router's.
    Widget neighbour() => GestureDetector(
      key: const ValueKey('N'),
      behavior: HitTestBehavior.opaque,
      onTap: () => tap('neighbour'),
      child: const ColoredBox(
        color: Color(0xFF202020),
        child: SizedBox(width: 60, height: 40),
      ),
    );

    Widget narrow() => CloudySmallTargets(
      child: CloudyHitArea(
        child: Semantics(
          label: 'narrow',
          button: true,
          onTap: () => tap('chip'),
          child: GestureDetector(
            key: const ValueKey('C'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () => tap('chip'),
            child: const SizedBox.square(dimension: 20),
          ),
        ),
      ),
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          Material(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [neighbour(), narrow()],
            ),
          ),
        ),
      );
      final neighbourRect = tester.getRect(find.byKey(const ValueKey('N')));
      final controlRect = tester.getRect(find.byKey(const ValueKey('C')));
      expect(controlRect.width, 20, reason: '$platform narrow box');
      expect(controlRect.left, neighbourRect.right, reason: '$platform flush');
      for (final dx in [1.0, 5.0, 9.0]) {
        await tapExpect(
          tester,
          Offset(controlRect.left - dx, controlRect.center.dy),
          {'neighbour': 1},
        );
      }
      await tapExpect(tester, controlRect.center, {'chip': 1});
    }
  });

  testWidgets("the ring never takes a tap on a text field's own pixels", (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    focus.addListener(() => tap('neighbour'));
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          chipUnder(
            TextField(
              key: const ValueKey('N'),
              controller: controller,
              focusNode: focus,
            ),
          ),
        ),
      );
      final field = tester.getRect(find.byKey(const ValueKey('N')));
      final chipRect = tester.getRect(chipBody);
      expect(chipRect.top, field.bottom, reason: '$platform flush');
      // The field's caret blinks once focused: bounded pumps, never a settle.
      for (final dy in [1.0, 5.0, 9.0]) {
        taps = {};
        await tester.tapAt(Offset(field.center.dx, field.bottom - dy));
        await tester.pump(const Duration(milliseconds: 100));
        expect(taps, {'neighbour': 1}, reason: '$platform $dy');
        focus.unfocus();
        await tester.pump(const Duration(milliseconds: 100));
      }
      taps = {};
      await tester.tapAt(Offset(chipRect.center.dx, chipRect.center.dy));
      await tester.pump(const Duration(milliseconds: 100));
      expect(taps, {'chip': 1}, reason: '$platform chip own box');
    }
  });

  testWidgets("the ring never takes a tap on a native control's own pixels", (
    tester,
  ) async {
    await CloudyGlassSupport.debugReset();
    GlassNative(tester).install();
    addTearDown(CloudyGlassSupport.debugReset);
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.iOS,
        chipUnder(
          CloudyButton(
            key: const ValueKey('N'),
            label: 'Save',
            onPressed: () => tap('neighbour'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget, reason: 'native button');
    final button = tester.getRect(find.byKey(const ValueKey('N')));
    final chipRect = tester.getRect(chipBody);
    expect(chipRect.top, button.bottom, reason: 'flush');
    // The button's own response is UIKit's, unreadable here: the pin is the
    // chip never taking the tap.
    for (final dy in [1.0, 5.0, 9.0]) {
      await tapExpect(tester, Offset(button.center.dx, button.bottom - dy), {});
    }
    await tapExpect(tester, Offset(chipRect.center.dx, chipRect.center.dy), {
      'chip': 1,
    });
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("the ring never takes a tap on a disabled native control's own "
      'pixels', (tester) async {
    // A disabled button answers nothing, so the pin is the chip never
    // taking the tap; its pixels are its own regardless.
    await CloudyGlassSupport.debugReset();
    GlassNative(tester).install();
    addTearDown(CloudyGlassSupport.debugReset);
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.iOS,
        chipUnder(
          const CloudyButton(
            key: ValueKey('N'),
            label: 'Save',
            onPressed: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget, reason: 'disabled button');
    final button = tester.getRect(find.byKey(const ValueKey('N')));
    final chipRect = tester.getRect(chipBody);
    expect(chipRect.top, button.bottom, reason: 'flush');
    for (final dy in [1.0, 5.0, 9.0]) {
      await tapExpect(tester, Offset(button.center.dx, button.bottom - dy), {});
    }
    await tapExpect(tester, Offset(chipRect.center.dx, chipRect.center.dy), {
      'chip': 1,
    });
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the ring never takes a tap on a neighbour painted after the '
      'chip', (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                chip(),
                ListTile(
                  key: const ValueKey('N'),
                  onTap: () => tap('neighbour'),
                  title: const Text('row'),
                ),
              ],
            ),
          ),
        ),
      );
      final tile = tester.getRect(find.byKey(const ValueKey('N')));
      final chipRect = tester.getRect(chipBody);
      expect(tile.top, chipRect.bottom, reason: '$platform flush');
      for (final dy in [1.0, 5.0, 9.0]) {
        await tapExpect(tester, Offset(tile.center.dx, tile.top + dy), {
          'neighbour': 1,
        });
      }
      await tapExpect(tester, Offset(chipRect.center.dx, chipRect.center.dy), {
        'chip': 1,
      });
    }
  });

  testWidgets('the ring still routes over ground painted before the chip', (
    tester,
  ) async {
    final grounds = <(String, Widget)>[
      (
        'static card',
        const CloudyCard(
          key: ValueKey('N'),
          child: SizedBox(width: 120, height: 40),
        ),
      ),
      (
        'scroller',
        SizedBox(
          key: const ValueKey('N'),
          width: 200,
          height: 120,
          child: ListView(
            padding: EdgeInsets.zero,
            children: const [SizedBox(height: 100)],
          ),
        ),
      ),
      (
        'divider',
        const SizedBox(key: ValueKey('N'), width: 200, child: Divider()),
      ),
    ];
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final (name, ground) in grounds) {
        await tester.pumpWidget(
          routedApp(
            platform,
            Material(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [ground, chip()],
              ),
            ),
          ),
        );
        final groundRect = tester.getRect(find.byKey(const ValueKey('N')));
        final chipRect = tester.getRect(chipBody);
        expect(chipRect.top, groundRect.bottom, reason: '$platform $name');
        for (final dy in [1.0, 2.0, 3.0]) {
          await tapExpect(
            tester,
            Offset(groundRect.center.dx, groundRect.bottom - dy),
            {'chip': 1},
          );
        }
      }
    }
  });

  testWidgets('a tappable ancestor still routes the ring to the chip', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          CloudyCard(onTap: () => tap('card'), child: chip()),
        ),
      );
      final chipRect = tester.getRect(chipBody);
      for (final dy in [1.0, 2.0, 3.0]) {
        await tapExpect(tester, Offset(chipRect.center.dx, chipRect.top - dy), {
          'chip': 1,
        });
        await tapExpect(
          tester,
          Offset(chipRect.center.dx, chipRect.bottom + dy),
          {'chip': 1},
        );
      }
    }
  });

  testWidgets('a ring tap inside a modal routes to the chip, never the '
      'barrier', (tester) async {
    CloudyGlassSupport.debugOverride(available: false);
    addTearDown(CloudyGlassSupport.debugReset);
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showCloudyModal<void>(
                context: context,
                builder: (_) => Material(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [const SizedBox(height: 40), chip()],
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final chipRect = tester.getRect(chipBody);
      for (final dy in [1.0, 2.0, 3.0]) {
        await tapExpect(tester, Offset(chipRect.center.dx, chipRect.top - dy), {
          'chip': 1,
        });
      }
      expect(chipBody, findsOneWidget, reason: 'the modal stays open');
      // The barrier's own tap, outside every ring: the panel closes and the
      // next platform pumps a page with nothing on it.
      await tester.tapAt(const Offset(10, 570));
      await tester.pumpAndSettle();
      expect(chipBody, findsNothing, reason: '$platform the modal closed');
    }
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

  testWidgets('iOS: a box under 44 takes a tap in its 44 ring only under '
      'CloudySmallTargets', (tester) async {
    final handle = tester.ensureSemantics();
    Widget small() => CloudyHitArea(
      child: Semantics(
        label: 'A',
        button: true,
        onTap: () => tap('A'),
        child: GestureDetector(
          key: const ValueKey('A'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => tap('A'),
          child: const SizedBox.square(dimension: 20),
        ),
      ),
    );
    for (final (marked, expected) in [(false, 0), (true, 1)]) {
      Future<void> pump() async {
        await tester.pumpWidget(
          routedApp(
            TargetPlatform.iOS,
            marked ? CloudySmallTargets(child: small()) : small(),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump();
      final rect = tester.getRect(a);
      expect(
        tester.getSemantics(find.bySemanticsLabel('A')).rect,
        marked
            ? const Rect.fromLTRB(-12, -12, 32, 32)
            : const Rect.fromLTRB(0, 0, 20, 20),
        reason: 'marked: $marked',
      );
      for (final point in [
        rect.topLeft - const Offset(11.5, 11.5),
        Offset(rect.center.dx, rect.bottom + 11.5),
      ]) {
        expect(
          await countTaps(tester, [point], pump: pump, count: count),
          expected,
          reason: 'marked: $marked $point',
        );
      }
      expect(
        await countTaps(
          tester,
          pastTargetPoints(rect, iosTarget),
          pump: pump,
          count: count,
        ),
        0,
        reason: 'marked: $marked past the 44 ring',
      );
    }
    handle.dispose();
  });

  testWidgets('android: a mouse 1px outside a box hovers nothing; inside it '
      'hovers the box', (tester) async {
    final entered = <String>[];
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyHitArea(
          child: MouseRegion(
            onEnter: (_) => entered.add('A'),
            child: GestureDetector(
              key: const ValueKey('A'),
              behavior: HitTestBehavior.opaque,
              onTap: () => tap('A'),
              child: const SizedBox.square(dimension: 44),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(Offset(rect.center.dx, rect.top - 1));
    await tester.pump();
    expect(entered, isEmpty);
    await mouse.moveTo(rect.center);
    await tester.pump();
    expect(entered, ['A']);
  });

  testWidgets("android: a mouse 1px outside a box keeps the page's cursor; "
      "inside it shows the box's", (tester) async {
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyHitArea(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('A'),
              behavior: HitTestBehavior.opaque,
              onTap: () => tap('A'),
              child: const SizedBox.square(dimension: 44),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    MouseCursor? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
    await mouse.moveTo(Offset(rect.center.dx, rect.top - 1));
    await tester.pump();
    expect(cursor(), SystemMouseCursors.basic);
    await mouse.moveTo(rect.center);
    await tester.pump();
    expect(cursor(), SystemMouseCursors.click);
  });

  testWidgets('android: a mouse or trackpad click 1px outside a box does '
      'nothing, while a touch, a stylus either end or an unknown tool there '
      'fires it', (tester) async {
    await tester.pumpWidget(routedApp(TargetPlatform.android, box('A')));
    final rect = tester.getRect(a);
    final above = Offset(rect.center.dx, rect.top - 1);
    for (final (kind, expected) in [
      (PointerDeviceKind.mouse, <String, int>{}),
      (PointerDeviceKind.trackpad, <String, int>{}),
      (PointerDeviceKind.touch, {'A': 1}),
      (PointerDeviceKind.stylus, {'A': 1}),
      (PointerDeviceKind.invertedStylus, {'A': 1}),
      (PointerDeviceKind.unknown, {'A': 1}),
    ]) {
      taps = {};
      await tester.tapAt(above, kind: kind);
      await tester.pumpAndSettle();
      expect(taps, expected, reason: '$kind');
    }
    taps = {};
    await tester.tapAt(rect.center, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(taps, {'A': 1}, reason: 'a mouse click on the box');
  });

  testWidgets('android: a stylus hovering 1px outside a box hovers nothing', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyHitArea(
          child: MouseRegion(
            onEnter: (_) => log.add('enter'),
            onHover: (_) => log.add('hover'),
            onExit: (_) => log.add('exit'),
            child: GestureDetector(
              key: const ValueKey('A'),
              behavior: HitTestBehavior.opaque,
              onTap: () => tap('A'),
              child: const SizedBox.square(dimension: 44),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final stylus = await tester.createGesture(kind: PointerDeviceKind.stylus);
    await stylus.addPointer(location: Offset.zero);
    addTearDown(stylus.removePointer);
    await stylus.moveTo(Offset(rect.center.dx, rect.top - 1));
    await tester.pump();
    await stylus.moveTo(Offset(rect.center.dx + 2, rect.top - 1));
    await tester.pump();
    expect(log, isEmpty);
    await stylus.moveTo(rect.center);
    await tester.pump();
    expect(log, ['enter', 'hover']);
  });

  testWidgets('android: a ring tap finds a TapRegion and a MetaData inside the '
      'box on its path; a touch reads inside and fires the box, a mouse '
      'click reads inside and fires nothing', (tester) async {
    final log = <String>[];
    const meta = 'meta';
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyHitArea(
          child: TapRegion(
            onTapInside: (_) => log.add('inside'),
            onTapOutside: (_) => log.add('outside'),
            child: MetaData(
              metaData: meta,
              child: GestureDetector(
                key: const ValueKey('A'),
                behavior: HitTestBehavior.opaque,
                onTap: () => log.add('tap'),
                child: const SizedBox.square(dimension: 44),
              ),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(a);
    final above = Offset(rect.center.dx, rect.top - 1);
    final targets = [
      for (final entry in tester.hitTestOnBinding(above).path) entry.target,
    ];
    expect(
      targets,
      containsAll([
        tester.renderObject(find.byType(TapRegion)),
        tester.renderObject(find.byType(MetaData)),
      ]),
    );
    await tester.tapAt(above);
    await tester.pumpAndSettle();
    expect(log, ['inside', 'tap']);
    log.clear();
    await tester.tapAt(above, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(log, ['inside']);
  });

  testWidgets("android: a ring tap reaches the box's leaf at its true "
      'position', (tester) async {
    Offset? down;
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudyHitArea(
          child: SizedBox.square(
            dimension: 44,
            child: Align(
              alignment: Alignment.bottomRight,
              child: GestureDetector(
                key: const ValueKey('A'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => down = details.localPosition,
                child: const SizedBox(width: 44, height: 22),
              ),
            ),
          ),
        ),
      ),
    );
    // The leaf is the box's bottom half, 22px below the box's top.
    final rect = tester.getRect(a);
    await tester.tapAt(Offset(rect.left + 10, rect.bottom + 1));
    await tester.pumpAndSettle();
    expect(down, const Offset(10, 23));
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
