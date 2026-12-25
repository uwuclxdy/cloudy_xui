// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What draws itself once waits until a person can see it: never under the
// fold, never in a tab that is not shown, and never for ever where no list can
// bring it up.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/first_sight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A thing 100 high that is waited for, on a screen 600 high: its middle counts
/// above 540.
class _Waited extends StatefulWidget {
  const _Waited(this.seen);

  final ValueNotifier<int> seen;

  @override
  State<_Waited> createState() => _WaitedState();
}

class _WaitedState extends State<_Waited> {
  bool _armed = true;

  @override
  Widget build(BuildContext context) => CloudyFirstSight(
    armed: _armed,
    onSeen: () => setState(() {
      _armed = false;
      widget.seen.value++;
    }),
    child: const SizedBox(height: 100, width: 300),
  );
}

void main() {
  late ValueNotifier<int> seen;
  setUp(() => seen = ValueNotifier(0));
  tearDown(() => seen.dispose());

  Widget page(Widget child) => MaterialApp(home: child);

  Future<int> after(WidgetTester tester, [VoidCallback? change]) async {
    change?.call();
    await tester.pump();
    await tester.pump();
    return seen.value;
  }

  testWidgets('it is seen once its middle is up on the screen, and once only', (
    tester,
  ) async {
    final list = ScrollController();
    addTearDown(list.dispose);
    await tester.pumpWidget(
      page(
        ListView(
          controller: list,
          children: [
            const SizedBox(height: 700),
            // What moves is not painted anew.
            RepaintBoundary(child: RepaintBoundary(child: _Waited(seen))),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );
    expect(await after(tester), 0);
    // The middle at 550, and at 530.
    expect(await after(tester, () => list.jumpTo(200)), 0);
    expect(await after(tester, () => list.jumpTo(220)), 1);
    await after(tester, () => list.jumpTo(0));
    expect(await after(tester, () => list.jumpTo(300)), 1);
  });

  testWidgets('what is behind the edge of a list is not seen, however high up '
      'the list stands', (tester) async {
    final list = ScrollController();
    addTearDown(list.dispose);
    await tester.pumpWidget(
      page(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: 300,
            child: ListView(
              controller: list,
              children: [
                const SizedBox(height: 270),
                _Waited(seen),
                const SizedBox(height: 1200),
              ],
            ),
          ),
        ),
      ),
    );
    expect(await after(tester), 0);
    expect(await after(tester, () => list.jumpTo(30)), 1);
  });

  testWidgets('a layout that brings it up shows it with no scroll', (
    tester,
  ) async {
    final over = ValueNotifier<double>(700);
    addTearDown(over.dispose);
    await tester.pumpWidget(
      page(
        ValueListenableBuilder(
          valueListenable: over,
          builder: (context, over, _) => ListView(
            children: [
              SizedBox(height: over),
              _Waited(seen),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    expect(await after(tester), 0);
    expect(await after(tester, () => over.value = 100), 1);
  });

  // A list counts as at its end within a pixel of it.
  for (final (short, shown) in [(1.0, 1), (2.0, 0)]) {
    testWidgets('at the foot of a page ${short}px short of its end it is seen '
        '$shown times', (tester) async {
      final list = ScrollController();
      addTearDown(list.dispose);
      await tester.pumpWidget(
        page(
          ListView(
            controller: list,
            children: [
              const SizedBox(height: 700),
              _Waited(seen),
              // Its middle can never come above 550.
            ],
          ),
        ),
      );
      expect(await after(tester), 0);
      expect(
        await after(
          tester,
          () => list.jumpTo(list.position.maxScrollExtent - short),
        ),
        shown,
      );
    });
  }

  testWidgets('one that no list can bring up is seen where it stands', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(
        Align(
          alignment: Alignment.bottomLeft,
          child: SizedBox(
            height: 100,
            // Off its end, but it goes sideways.
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [_Waited(seen), const SizedBox(width: 2000)],
            ),
          ),
        ),
      ),
    );
    expect(await after(tester), 1);
  });

  testWidgets('a list inside a list under the fold waits for the outer one, '
      'also once that has another position', (tester) async {
    final outer = ScrollController();
    addTearDown(outer.dispose);
    final physics = ValueNotifier<ScrollPhysics>(const ClampingScrollPhysics());
    addTearDown(physics.dispose);
    final inner = SizedBox(
      height: 300,
      child: ListView(children: [_Waited(seen), const SizedBox(height: 900)]),
    );
    await tester.pumpWidget(
      page(
        ValueListenableBuilder(
          valueListenable: physics,
          builder: (context, physics, _) => ListView(
            controller: outer,
            physics: physics,
            children: [
              const SizedBox(height: 700),
              inner,
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    expect(await after(tester), 0);
    // Another kind of physics makes the list build a new position.
    physics.value = const BouncingScrollPhysics();
    expect(await after(tester), 0);
    expect(await after(tester, () => outer.jumpTo(300)), 1);
  });

  testWidgets('one that is hidden or stands still waits until it is not', (
    tester,
  ) async {
    for (final wrap in <Widget Function(Widget, {required bool hidden})>[
      (child, {required hidden}) => Offstage(offstage: hidden, child: child),
      (child, {required hidden}) => TickerMode(enabled: !hidden, child: child),
    ]) {
      seen.value = 0;
      await tester.pumpWidget(const SizedBox());
      final child = _Waited(seen);
      await tester.pumpWidget(page(Center(child: wrap(child, hidden: true))));
      expect(await after(tester), 0);
      await tester.pumpWidget(page(Center(child: wrap(child, hidden: false))));
      expect(await after(tester), 1);
    }
  });

  testWidgets('it looks only while it waits and is on the screen', (
    tester,
  ) async {
    final list = ScrollController();
    addTearDown(list.dispose);
    await tester.pumpWidget(
      page(
        ListView(
          controller: list,
          children: [
            const SizedBox(height: 700),
            _Waited(seen),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );
    debugCloudyFirstSightLooks = 0;
    list.jumpTo(10);
    await tester.pump();
    expect(debugCloudyFirstSightLooks, 0);
    expect(await after(tester, () => list.jumpTo(300)), 1);
    final looks = debugCloudyFirstSightLooks;
    for (final at in [310.0, 320.0, 330.0]) {
      list.jumpTo(at);
      await tester.pump();
    }
    expect(debugCloudyFirstSightLooks, looks);
  });
}
