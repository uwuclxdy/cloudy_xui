// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An empty page: its buttons stand at the page's foot while nothing is beside
// it, in the very frame that turns so, and nowhere else.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _go = Key('go');

const Widget _empty = CloudyEmptyState(
  title: 'No shares yet',
  lede: 'They show up here.',
  action: SizedBox(key: _go, height: 48),
);

const Widget _notice = CloudyCallout(
  variant: CloudyCalloutVariant.warning,
  body: 'No connection.',
);

const Widget _row = SizedBox(height: 40, child: Text('A share'));

/// Calls [seen] in every picture it is in.
class _Seen extends CustomPainter {
  const _Seen(this.seen);

  final VoidCallback seen;

  @override
  void paint(Canvas canvas, Size size) => seen();

  @override
  bool shouldRepaint(_Seen oldDelegate) => true;
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    CloudyScreenBody body, {
    Size size = const Size(393, 852),
    Widget? foot,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyScreen(body: body, foot: foot),
      ),
    );
  }

  double low(WidgetTester tester) => tester.getBottomLeft(find.byKey(_go)).dy;

  double scrolls(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .maxScrollExtent;

  // The page's own 8 under the last row, and the 20 an empty state keeps.
  const under = 8.0 + 20;

  testWidgets('alone in any scroll view of the body its buttons stand at the '
      'foot, over a keyboard, a foot and in a turned window', (tester) async {
    final bodies = <String, CloudyScreenBody>{
      'list': (_, padding) =>
          ListView(padding: padding, children: const [_empty]),
      'nothing beside it to see': (_, padding) => ListView(
        padding: padding,
        children: const [
          Column(children: [SizedBox.shrink(), _empty]),
        ],
      ),
      'a notice and a gap': (_, padding) => ListView(
        padding: padding,
        children: const [_notice, SizedBox(height: 12), _empty],
      ),
      'under a head, with scrolling of its own': (_, padding) => Column(
        children: [
          const Text('Shares'),
          Expanded(
            child: ScrollConfiguration(
              behavior: const ScrollBehavior(),
              child: ListView(padding: padding, children: const [_empty]),
            ),
          ),
        ],
      ),
      'scroll view': (_, padding) =>
          SingleChildScrollView(padding: padding, child: _empty),
      'slivers': (_, padding) => CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(),
          SliverPadding(
            padding: const EdgeInsets.only(top: 8),
            sliver: SliverList.list(children: const []),
          ),
          SliverPadding(
            padding: padding,
            sliver: const SliverToBoxAdapter(child: _empty),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: 8),
            sliver: SliverList.list(children: const []),
          ),
        ],
      ),
    };
    for (final MapEntry(:key, value: body) in bodies.entries) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, body);
      expect(low(tester), closeTo(852 - under, 1e-6), reason: key);
      expect(scrolls(tester), 0, reason: key);
      for (final up in [40.0, 180.0, 300.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: up);
        await tester.pump();
        expect(low(tester), closeTo(852 - up - under, 1e-6), reason: key);
        expect(scrolls(tester), 0, reason: key);
      }
      await pump(tester, body, size: const Size(852, 393));
      expect(low(tester), closeTo(393 - under, 1e-6), reason: key);
      await pump(tester, body, foot: const SizedBox(height: 100));
      expect(low(tester), closeTo(852 - 116 - 20, 1e-6), reason: key);
    }
  });

  testWidgets('beside anything, on a block and in what the app made high '
      'itself it is as high as its words', (tester) async {
    await pump(tester, (_, _) => const Column(children: [_empty]));
    final words = tester.getSize(find.byType(CloudyEmptyState)).height;
    final bodies = <String, (double, CloudyScreenBody)>{
      'a line over it': (
        words,
        (_, _) => ListView(children: const [Text('Offline'), _empty]),
      ),
      'a row under it': (
        words,
        (_, _) => ListView(children: const [_empty, _row]),
      ),
      'a mark next to it': (
        words,
        (_, _) => ListView(
          children: const [
            Row(
              children: [
                ColoredBox(
                  color: Colors.red,
                  child: SizedBox(width: 1, height: 20),
                ),
                Expanded(child: _empty),
              ],
            ),
          ],
        ),
      ),
      'a sliver under it': (
        words,
        (_, _) => const CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _empty),
            SliverToBoxAdapter(child: _row),
          ],
        ),
      ),
      'a card': (
        words,
        (_, _) => ListView(
          children: const [CloudyCard(padding: EdgeInsets.zero, child: _empty)],
        ),
      ),
      'a list in the page': (
        words,
        (_, _) => ListView(
          children: [
            SizedBox(height: 600, child: ListView(children: const [_empty])),
          ],
        ),
      ),
      'a list as high as what is in it': (
        words,
        (_, _) => const Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: SingleChildScrollView(
                child: Column(children: [_empty, SizedBox.shrink()]),
              ),
            ),
          ],
        ),
      ),
      'a least height': (
        500,
        (_, _) => ListView(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 500),
              child: _empty,
            ),
          ],
        ),
      ),
    };
    for (final MapEntry(:key, value: (high, body)) in bodies.entries) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, body);
      final size = tester.getSize(find.byType(CloudyEmptyState));
      expect(size.height, high, reason: key);
    }
  });

  testWidgets('where a placeholder makes room for it, it stands in its place '
      'the whole way', (tester) async {
    var read = false;
    late StateSetter change;
    await pump(
      tester,
      (_, padding) => StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ListView(
            padding: padding,
            children: [
              CloudyLoadingSwap(
                waiting: const SizedBox(height: 300),
                child: read ? _empty : null,
              ),
            ],
          );
        },
      ),
    );
    change(() => read = true);
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(low(tester), closeTo(852 - under, 1e-6), reason: '$i');
    }
    expect(scrolls(tester), 0);
  });

  testWidgets('a notice that unfolds over it, and folds away again, leaves its '
      'buttons where they stand', (tester) async {
    var offline = false;
    late StateSetter change;
    await pump(
      tester,
      (_, padding) => StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ListView(
            padding: padding,
            children: [
              CloudyNotices(
                notices: [
                  if (offline)
                    const CloudyCallout(
                      variant: CloudyCalloutVariant.warning,
                      body: 'No connection.',
                    ),
                ],
              ),
              _empty,
            ],
          );
        },
      ),
    );
    for (final now in [true, false]) {
      change(() => offline = now);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(low(tester), closeTo(852 - under, 1e-6), reason: '$now $i');
      }
      expect(find.text('No connection.'), now ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('one that a list brings later, with a gap and a notice after it, '
      'is seen at the foot from its first picture on', (tester) async {
    final places = <double>[];
    final mark = CustomPaint(
      size: const Size.square(18),
      painter: _Seen(
        () => places.addAll([
          low(tester),
          tester.getBottomLeft(find.text('No connection.')).dy,
        ]),
      ),
    );
    final after = [
      const SizedBox(height: 12),
      CloudyCallout(
        variant: CloudyCalloutVariant.warning,
        body: 'No connection.',
        icon: mark,
      ),
    ];
    for (final before in [
      const <Widget>[],
      const [Center(child: Text('Loading')), SizedBox(height: 12)],
      [for (var i = 0; i < 40; i++) _row],
    ]) {
      final shown = ValueNotifier(before);
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        (_, padding) => ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, children, _) =>
              ListView(padding: padding, children: children),
        ),
      );
      places.clear();
      shown.value = [_empty, ...after];
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(places, isNotEmpty);
      await tester.pumpAndSettle();
      final foot = low(tester);
      final notice = tester.getBottomLeft(find.text('No connection.')).dy;
      expect(foot, greaterThan(700));
      expect(places.toSet(), {foot, notice}, reason: '${before.length}');
    }
  });

  testWidgets('it takes the room in the frame the last row goes, and gives it '
      'back in one move', (tester) async {
    var rows = 3;
    late StateSetter change;
    await pump(
      tester,
      (_, padding) => StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ListView(
            padding: padding,
            children: [
              for (var i = 0; i < rows; i++) _row,
              if (rows < 2)
                const KeyedSubtree(key: Key('empty'), child: _empty),
            ],
          );
        },
      ),
    );
    change(() => rows = 0);
    await tester.pump();
    expect(low(tester), closeTo(852 - under, 1e-6));
    change(() => rows = 1);
    await tester.pump();
    var last = low(tester);
    expect(last, closeTo(852 - under, 1e-6));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = low(tester);
      expect(last - now, inInclusiveRange(0, 120), reason: '$i');
      last = now;
    }
    expect(last, lessThan(300));
  });
}
