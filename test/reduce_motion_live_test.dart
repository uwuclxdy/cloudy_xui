// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Reduce Motion flipped while the app runs: every reader follows it, however
// many flips land before the next frame, frames paused or not, and a reader
// nothing else rebuilds included.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A const reader: with [child] it drops that child under reduced motion,
/// else it shows a key naming its reading; [onBuild] runs in each build.
class _Reader extends StatelessWidget {
  /// Constructs a [_Reader].
  // ignore: unnecessary_type_name_in_constructor
  const _Reader({required this.tag, this.child, this.onBuild});

  final String tag;
  final Widget? child;
  final VoidCallback? onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild?.call();
    final reduce = cloudyReduceMotion(context);
    if (child != null) return reduce ? const SizedBox() : child!;
    return SizedBox(key: ValueKey('$tag-${reduce ? 'on' : 'off'}'));
  }
}

void _reduceMotion(WidgetTester tester, {required bool on}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(reduceMotion: on);
}

/// A nested pair (the outer one drops the inner under reduced motion) and a
/// sibling after it.
const Widget _readers = Directionality(
  textDirection: TextDirection.ltr,
  child: Column(
    children: [
      _Reader(
        tag: 'a',
        child: _Reader(tag: 'b'),
      ),
      _Reader(tag: 'c'),
    ],
  ),
);

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUp(() {
    addTearDown(
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .clearAccessibilityFeaturesTestValue,
    );
  });

  testWidgets('a reader nothing else rebuilds follows a flip', (tester) async {
    await tester.pumpWidget(_readers);
    expect(_key('c-off'), findsOneWidget);
    _reduceMotion(tester, on: true);
    await tester.pump();
    expect(_key('c-on'), findsOneWidget);
    _reduceMotion(tester, on: false);
    await tester.pump();
    expect(_key('c-off'), findsOneWidget);
    expect(_key('b-off'), findsOneWidget);
  });

  testWidgets('two flips before the next frame report nothing and leave '
      'every reader on the last one', (tester) async {
    await tester.pumpWidget(_readers);
    _reduceMotion(tester, on: true);
    _reduceMotion(tester, on: false);
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_key('b-off'), findsOneWidget);
    expect(_key('c-off'), findsOneWidget);
  });

  testWidgets('flips while frames are paused land at the resume', (
    tester,
  ) async {
    await tester.pumpWidget(_readers);
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(tester.binding.framesEnabled, isFalse);
    _reduceMotion(tester, on: true);
    _reduceMotion(tester, on: false);
    _reduceMotion(tester, on: true);
    expect(tester.takeException(), isNull);
    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_key('c-on'), findsOneWidget);
    expect(_key('b-on'), findsNothing);
  });

  testWidgets('a route entrance reduces under Reduce Motion as under the '
      'MediaQuery flag', (tester) async {
    (Duration, double, double) entrance() {
      final m = cloudyRouteEntrance(
        tester.state<NavigatorState>(find.byType(Navigator)),
      );
      return (m.duration, m.move.transform(0.3), m.fade.transform(0.3));
    }

    Widget app({required bool disable}) => MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disable),
        child: child!,
      ),
      home: const SizedBox(),
    );

    await tester.pumpWidget(app(disable: false));
    final moving = entrance();
    await tester.pumpWidget(app(disable: true));
    final reduced = entrance();
    expect(reduced, isNot(moving));
    await tester.pumpWidget(app(disable: false));
    _reduceMotion(tester, on: true);
    await tester.pump();
    expect(entrance(), reduced);
  });

  testWidgets('a flip back after a burst, then each later flip, reaches '
      'the reader', (tester) async {
    await tester.pumpWidget(_readers);
    _reduceMotion(tester, on: true);
    _reduceMotion(tester, on: false);
    await tester.pump();
    expect(_key('c-off'), findsOneWidget);
    _reduceMotion(tester, on: true);
    await tester.pump();
    expect(_key('c-on'), findsOneWidget);
    _reduceMotion(tester, on: false);
    await tester.pump();
    expect(_key('c-off'), findsOneWidget);
  });

  testWidgets('a flip landing while the readers rebuild for the last one '
      'reaches them on the next frame', (tester) async {
    var flipBack = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            _Reader(
              tag: 'a',
              onBuild: () {
                if (!flipBack) return;
                flipBack = false;
                _reduceMotion(tester, on: false);
              },
            ),
            const _Reader(tag: 'c'),
          ],
        ),
      ),
    );
    flipBack = true;
    _reduceMotion(tester, on: true);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_key('a-off'), findsOneWidget);
    expect(_key('c-off'), findsOneWidget);
  });

  testWidgets('a reader a host build left inactive is skipped, and the rest '
      'follow the flip', (tester) async {
    final drop = ValueNotifier(false);
    addTearDown(drop.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder<bool>(
          valueListenable: drop,
          builder: (_, dropped, _) => Column(
            children: [
              if (!dropped) const _Reader(tag: 'b'),
              const _Reader(tag: 'c'),
            ],
          ),
        ),
      ),
    );
    drop.value = true;
    // A build outside a frame, as a host driving its own build scope runs.
    tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
    _reduceMotion(tester, on: true);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_key('c-on'), findsOneWidget);
  });
}
