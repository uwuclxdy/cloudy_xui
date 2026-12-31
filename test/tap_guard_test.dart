// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The guard for controls whose place can change under a finger: no tap gets
// through before the control has stood still in sight for half a second, and
// one after that does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/tap_guard.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Duration _frame = Duration(milliseconds: 16);
const Size _button = Size(80, 48);

class _Card extends StatefulWidget {
  const _Card();

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  final ScrollController scroll = ScrollController();
  int allowed = 0;
  int opened = 0;
  double top = 200;
  bool there = true;
  bool holds = false;
  int request = 1;

  void change(VoidCallback what) => setState(what);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Material(
      child: SingleChildScrollView(
        controller: scroll,
        child: Column(
          children: [
            SizedBox(height: top),
            if (there)
              CloudyBlockRow.pressable(
                onPressed: () => opened++,
                semanticLabel: 'The request',
                child: CloudyTapGuard(
                  key: ValueKey(request),
                  holds: holds,
                  child: CloudyPressable(
                    onPressed: () => allowed++,
                    semanticLabel: 'Allow',
                    child: SizedBox.fromSize(size: _button),
                  ),
                ),
              ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    ),
  );
}

Future<_CardState> _pump(WidgetTester tester) async {
  await tester.pumpWidget(const _Card());
  return tester.state(find.byType(_Card));
}

/// Taps [times] on the button, one a frame, wherever it is by then.
Future<void> _taps(WidgetTester tester, int times, [VoidCallback? each]) async {
  for (var i = 0; i < times; i++) {
    each?.call();
    await tester.pump(_frame);
    await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
  }
}

void main() {
  for (final (name, change) in <(String, void Function(_CardState, int))>[
    ('it moves', (card, i) => card.change(() => card.top += i.isEven ? 3 : -2)),
    ('the list scrolls', (card, i) => card.scroll.jumpTo(i * 2 + 2)),
    (
      'another request takes its place',
      (card, i) {
        if (i % 20 == 0) card.change(() => card.request++);
      },
    ),
  ]) {
    testWidgets('40 quick taps while $name never reach it, one after it has '
        'stood still does', (tester) async {
      final card = await _pump(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      var i = 0;
      await _taps(tester, 40, () => change(card, i++));
      expect((card.allowed, card.opened), (0, 0));
      // Once more, and from then on nothing happens to it.
      change(card, 40);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 490));
      await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
      expect((card.allowed, card.opened), (0, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
      expect((card.allowed, card.opened), (1, 0));
    });
  }

  testWidgets('what has just come waits, and so does what something covered', (
    tester,
  ) async {
    final card = await _pump(tester);
    await _taps(tester, 25);
    expect(card.allowed, 0);
    await tester.pump(const Duration(milliseconds: 600));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator))
      ..push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) => const IgnorePointer(),
        ),
      ).ignore();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
    expect(card.allowed, 0);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
    expect(card.allowed, 1);
  });

  testWidgets('one that holds takes no tap however long it stands, and waits '
      'from the end of that on', (tester) async {
    final card = await _pump(tester);
    card.change(() => card.holds = true);
    await _taps(tester, 60);
    expect(card.allowed, 0);
    card.change(() => card.holds = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 490));
    await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
    expect(card.allowed, 0);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tapAt(tester.getCenter(find.byType(CloudyTapGuard)));
    expect((card.allowed, card.opened), (1, 0));
  });

  testWidgets('a finger that starts on it still scrolls', (tester) async {
    final card = await _pump(tester);
    await tester.drag(find.byType(CloudyTapGuard), const Offset(0, -120));
    expect(card.scroll.offset, greaterThan(90));
    await tester.pumpAndSettle();
  });
}
