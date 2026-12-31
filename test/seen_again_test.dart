// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A control behind the seen gate that was out of sight and comes back: a tap
// meant for what stood there until now must not allow anything, however the
// control was hidden.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);
const _fast = Duration(milliseconds: 200);
const _slow = Duration(milliseconds: 600);
const _gone = SizedBox(width: 200, height: 48);

/// One way to hide the two answers and to show them again, which takes [takes].
class _Way {
  const _Way({
    this.around,
    this.turn,
    this.over,
    this.takes = Duration.zero,
    this.off = false,
  });

  /// Holds the answers and hides them by itself.
  final Widget Function(Widget answers, {required bool shown})? around;

  /// Hides them from outside the page.
  final void Function(WidgetTester tester, {required bool shown})? turn;

  /// Covers them with a page, which goes to show them.
  final Route<void> Function()? over;

  final Duration takes;

  /// Whether both are off for as long as they are hidden.
  final bool off;
}

// It goes upwards, so what lies near the top shows last.
Route<void> _page({bool opaque = true}) => PageRouteBuilder<void>(
  opaque: opaque,
  transitionDuration: _slow,
  reverseTransitionDuration: _slow,
  transitionsBuilder: (_, way, _, child) => SlideTransition(
    position: Tween(begin: const Offset(0, -1), end: Offset.zero).animate(way),
    child: child,
  ),
  pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
);

final Map<String, _Way> _ways = {
  'a fold': _Way(
    around: (it, {required shown}) => CloudyFold(open: shown, child: it),
    takes: const Duration(milliseconds: 300),
  ),
  'a clip that opens': _Way(
    around: (it, {required shown}) => ClipRect(
      child: AnimatedAlign(
        alignment: Alignment.topCenter,
        heightFactor: shown ? 1 : 0,
        duration: _fast,
        child: it,
      ),
    ),
    takes: _fast,
  ),
  'a size that grows': _Way(
    around: (it, {required shown}) => AnimatedSize(
      alignment: Alignment.topCenter,
      duration: _fast,
      child: SizedBox(
        height: shown ? 48 : 0,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 48,
          maxHeight: 48,
          child: it,
        ),
      ),
    ),
    takes: _fast,
  ),
  'an opacity': _Way(
    around: (it, {required shown}) =>
        Opacity(opacity: shown ? 1 : 0, child: it),
  ),
  'an opacity too faint to make out': _Way(
    around: (it, {required shown}) =>
        Opacity(opacity: shown ? 1 : 0.02, child: it),
  ),
  'a slow fade': _Way(
    around: (it, {required shown}) =>
        AnimatedOpacity(opacity: shown ? 1 : 0, duration: _slow, child: it),
    takes: _slow,
  ),
  'a cross-fade': _Way(
    around: (it, {required shown}) => AnimatedCrossFade(
      firstChild: _gone,
      secondChild: it,
      crossFadeState: shown
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      duration: _fast,
    ),
    takes: _fast,
  ),
  'Visibility.maintain': _Way(
    around: (it, {required shown}) =>
        Visibility.maintain(visible: shown, child: it),
  ),
  'SliverVisibility.maintain': _Way(
    around: (it, {required shown}) => SizedBox(
      width: 200,
      height: 48,
      child: CustomScrollView(
        slivers: [
          SliverVisibility.maintain(
            visible: shown,
            sliver: SliverToBoxAdapter(child: it),
          ),
        ],
      ),
    ),
  ),
  'Offstage': _Way(
    around: (it, {required shown}) => Offstage(offstage: !shown, child: it),
  ),
  'Offstage, off meanwhile': _Way(
    around: (it, {required shown}) => Offstage(offstage: !shown, child: it),
    off: true,
  ),
  'IndexedStack': _Way(
    around: (it, {required shown}) =>
        IndexedStack(index: shown ? 1 : 0, children: [_gone, it]),
  ),
  'a tab': _Way(
    around: (it, {required shown}) => SizedBox(
      height: 100,
      child: CloudyTabPages(
        selectedIndex: shown ? 1 : 0,
        children: [
          const SizedBox.expand(),
          Center(child: it),
        ],
      ),
    ),
    takes: const Duration(milliseconds: 300),
  ),
  'a cover that takes the touch': _Way(
    around: (it, {required shown}) => Stack(
      children: [
        it,
        if (!shown) const Positioned.fill(child: AbsorbPointer(child: _gone)),
      ],
    ),
  ),
  'a page over it': const _Way(over: _page, takes: _slow),
  'a page over it that is see-through': _Way(
    over: () => _page(opaque: false),
    takes: _slow,
  ),
  'a page over the navigator it stands in': _Way(
    around: (it, {required shown}) => SizedBox(
      height: 100,
      child: Navigator(
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) =>
              CloudySeenScope(child: Column(children: [_words, it])),
        ),
      ),
    ),
    over: () => _page(opaque: false),
    takes: _slow,
  ),
  'the keyboard': _Way(
    turn: (tester, {required shown}) => tester.view.viewInsets = shown
        ? FakeViewPadding.zero
        : const FakeViewPadding(bottom: 830),
  ),
  'the list': _Way(
    turn: (tester, {required shown}) => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(shown ? 0 : 900),
  ),
  'the background': _Way(
    // Away it draws no frame that could tell.
    turn: (tester, {required shown}) =>
        tester.binding.handleAppLifecycleStateChanged(
          shown ? AppLifecycleState.resumed : AppLifecycleState.hidden,
        ),
  ),
};

const Widget _words = CloudySeenTarget(
  child: SizedBox(height: 24, child: Text('rm -rf build')),
);

class _Asks extends StatefulWidget {
  const _Asks(this.way);

  final _Way way;

  @override
  State<_Asks> createState() => _AsksState();
}

class _AsksState extends State<_Asks> {
  bool _shown = true;
  int allowed = 0;
  int denied = 0;

  void show({required bool shown}) => setState(() => _shown = shown);

  Widget _gate(String name, VoidCallback runs, {required bool sight}) =>
      CloudySeenGate(
        sight: sight,
        onPressed: widget.way.off && !_shown ? null : runs,
        builder: (context, _, press) => CloudyPressable(
          onPressed: press,
          semanticLabel: name,
          child: SizedBox(key: ValueKey(name), width: 100, height: 48),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final answers = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _gate('Allow', () => allowed++, sight: true),
        _gate('Deny', () => denied++, sight: false),
      ],
    );
    return CloudySeenScope(
      child: ListView(
        children: [
          _words,
          Align(
            alignment: Alignment.topLeft,
            child: widget.way.around?.call(answers, shown: _shown) ?? answers,
          ),
          const SizedBox(height: 2000),
        ],
      ),
    );
  }
}

/// Lets the clock run in frames, as a screen that moves does.
Future<void> _run(WidgetTester tester, Duration time) async {
  for (var at = Duration.zero; at < time; at += _frame) {
    await tester.pump(_frame);
  }
}

void main() {
  // It takes a few seconds: each way needs its own page and three seconds of
  // frames, as the gate reads the screen once a frame.
  testWidgets('hidden in whichever way neither answer takes a key, shown again '
      'none takes a tap in the first 100 ms, and both do after 600', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final went = <String, (int, int, int, int)>{};
    for (final MapEntry(key: name, value: way) in _ways.entries) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(name),
          theme: buildCloudyTheme(),
          home: Material(child: _Asks(way)),
        ),
      );
      final asks = tester.state<_AsksState>(find.byType(_Asks));
      await _run(tester, const Duration(seconds: 1));
      final (allow, deny) = (
        tester.getCenter(find.byKey(const ValueKey('Allow'))),
        tester.getCenter(find.byKey(const ValueKey('Deny'))),
      );
      Future<void> turn({required bool shown}) async {
        if (way.over case final page?) {
          final navigator = Navigator.of(asks.context);
          shown ? navigator.pop() : navigator.push(page()).ignore();
        } else if (way.turn case final turn?) {
          turn(tester, shown: shown);
        } else {
          asks.show(shown: shown);
        }
        await tester.pump();
      }

      await turn(shown: false);
      await _run(tester, const Duration(seconds: 1));
      // Out of sight a key that still has the focus on one does nothing either,
      // also while something is to be built again.
      final hidden = find.byWidgetPredicate(
        (at) => at is CloudyPressable,
        skipOffstage: false,
      );
      for (final builds in [false, true]) {
        if (builds) asks.show(shown: asks._shown);
        for (final at in tester.widgetList<CloudyPressable>(hidden)) {
          at.onPressed?.call();
        }
      }
      await tester.pump();
      await turn(shown: true);
      await _run(tester, way.takes);
      for (var at = 0; at < 6; at++) {
        await tester.tapAt(allow);
        await tester.tapAt(deny);
        await tester.pump(_frame);
      }
      final early = (asks.allowed, asks.denied);
      await _run(tester, _slow);
      await tester.tapAt(allow);
      await tester.tapAt(deny);
      went[name] = (early.$1, early.$2, asks.allowed, asks.denied);
    }
    expect(went, {for (final name in _ways.keys) name: (0, 0, 1, 1)});
  });

  testWidgets('with something over a part of it Allow works beside that, and '
      'where that lay only 500 ms after it has gone', (tester) async {
    // What lies over it: the lower 40 percent, the lower 70 with its middle, a
    // thin line. Each with a place beside it.
    for (final (top, height, beside) in [
      (29.0, 19.0, 6.0),
      (14.0, 34.0, 6.0),
      (8.0, 6.0, 30.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(top),
          theme: buildCloudyTheme(),
          home: Material(
            child: _Asks(
              _Way(
                around: (it, {required shown}) => Stack(
                  children: [
                    it,
                    if (!shown)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: top,
                        height: height,
                        child: const AbsorbPointer(child: _gone),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final asks = tester.state<_AsksState>(find.byType(_Asks))
        ..show(shown: false);
      await _run(tester, _slow);
      final allow = tester.getTopLeft(find.byKey(const ValueKey('Allow')));
      await tester.tapAt(allow + Offset(50, beside));
      await _run(tester, _slow);
      expect(asks.allowed, 1, reason: 'beside $height px');

      asks.show(shown: true);
      await tester.pump();
      await _run(tester, const Duration(milliseconds: 400));
      await tester.tapAt(allow + Offset(50, top + height / 2));
      expect(asks.allowed, 1, reason: 'early, where $height px lay');
      await _run(tester, _slow);
      await tester.tapAt(allow + Offset(50, top + height / 2));
      expect(asks.allowed, 2, reason: 'where $height px lay');
    }
  });
}
