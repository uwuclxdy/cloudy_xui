// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// iOS Reduce Motion reaches the package. The engine raises it only as
// `AccessibilityFeatures.reduceMotion`, which sets no `MediaQuery`
// `disableAnimations`, so a family reading `MediaQuery` alone plays every
// move under it. Reduce Motion always reduces; an
// app forcing `MediaQuery(disableAnimations: false)` cannot turn it off.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Inside every package move (the shortest, `outNear`, 108 ms) and past
/// every snap.
const Duration _probe = Duration(milliseconds: 25);

void _reduceMotion(WidgetTester tester, {required bool on}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(reduceMotion: on);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// An iOS app with no Liquid Glass, so every family draws its own; with
/// [forceMotion] the app forces `MediaQuery(disableAnimations: false)`.
Widget _app(Widget child, {bool forceMotion = false}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.iOS),
  builder: forceMotion
      ? (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        )
      : null,
  home: Scaffold(
    body: Center(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    ),
  ),
);

Widget _segmented(int i) => CloudySegmented(
  segments: const ['Day', 'Week'],
  selectedIndex: i,
  onSelected: (_) {},
);

Widget _tabs(int i) => CloudyTabs(
  tabs: const [CloudyTab('One'), CloudyTab('Two')],
  selectedIndex: i,
  onSelected: (_) {},
);

Widget _rail({required bool collapsed}) => SizedBox(
  height: 240,
  child: CloudyNavRail(
    groups: const [
      CloudyNavGroup(
        items: [CloudyNavItem('Overview'), CloudyNavItem('Deploys')],
      ),
    ],
    selectedIndex: 0,
    collapsed: collapsed,
    onSelected: (_) {},
  ),
);

/// A move under test: its name, the family at its two rests, and the
/// position the move travels.
typedef _Move = ({
  String name,
  Widget Function({required bool on}) build,
  double Function(WidgetTester tester) read,
});

final List<_Move> _moves = [
  (
    name: 'segmented ink slide',
    build: ({required on}) => _segmented(on ? 1 : 0),
    read: (tester) =>
        tester.getRect(find.byKey(const ValueKey('cloudySegmentedInk'))).left,
  ),
  (
    name: 'tabs ink slide',
    build: ({required on}) => _tabs(on ? 1 : 0),
    read: (tester) =>
        tester.getRect(find.byKey(const ValueKey('cloudyTabsInk'))).left,
  ),
  (
    name: 'nav rail fold',
    build: ({required on}) => _rail(collapsed: on),
    read: (tester) => tester.getSize(find.byType(CloudyNavRail)).width,
  ),
];

/// Mounts [m] at rest, flips it, and returns the position [_probe] in
/// beside both rests.
Future<({double start, double mid, double end})> _run(
  WidgetTester tester,
  _Move m, {
  bool forceMotion = false,
}) async {
  await tester.pumpWidget(_app(m.build(on: true), forceMotion: forceMotion));
  await tester.pumpAndSettle();
  final end = m.read(tester);
  await tester.pumpWidget(_app(m.build(on: false), forceMotion: forceMotion));
  await tester.pumpAndSettle();
  final start = m.read(tester);
  expect(end, isNot(start), reason: 'the two rests differ');
  await tester.pumpWidget(_app(m.build(on: true), forceMotion: forceMotion));
  await tester.pump();
  await tester.pump(_probe);
  final mid = m.read(tester);
  await tester.pumpAndSettle();
  return (start: start, mid: mid, end: end);
}

/// Every `lib/src` file reading `MediaQuery`'s animation flag in [sources]:
/// one helper reads it, beside Reduce Motion, for every family.
List<String> _flagReaders(Map<String, String> sources) => [
  for (final e in sources.entries)
    if (RegExp(
      r'disableAnimationsOf\(|maybeDisableAnimationsOf\(|\.disableAnimations\b',
    ).hasMatch(
      e.value
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n'),
    ))
      e.key,
];

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  // The control: with Reduce Motion off, each move is mid-flight at the
  // probe, so a snap below is the flag's doing.
  for (final m in _moves) {
    testWidgets('${m.name} moves with Reduce Motion off', (tester) async {
      _reduceMotion(tester, on: false);
      final r = await _run(tester, m);
      expect(r.mid, isNot(r.start));
      expect(r.mid, isNot(r.end));
    });
  }

  group('Reduce Motion on', () {
    for (final m in _moves) {
      testWidgets('${m.name} snaps', (tester) async {
        _reduceMotion(tester, on: true);
        final r = await _run(tester, m);
        expect(r.mid, r.end);
      });

      testWidgets('${m.name} snaps in an app forcing motion on', (
        tester,
      ) async {
        _reduceMotion(tester, on: true);
        final r = await _run(tester, m, forceMotion: true);
        expect(r.mid, r.end);
      });
    }

    testWidgets('switched on while the app runs, the next move snaps', (
      tester,
    ) async {
      _reduceMotion(tester, on: false);
      final m = _moves.first;
      await tester.pumpWidget(_app(m.build(on: true)));
      await tester.pumpAndSettle();
      final end = m.read(tester);
      await tester.pumpWidget(_app(m.build(on: false)));
      await tester.pumpAndSettle();
      _reduceMotion(tester, on: true);
      await tester.pump();
      await tester.pumpWidget(_app(m.build(on: true)));
      await tester.pump();
      await tester.pump(_probe);
      expect(m.read(tester), end);
      await tester.pumpAndSettle();
    });
  });

  group("an app's own motion reads the package's answer", () {
    Future<(bool, bool)> read(
      WidgetTester tester, {
      bool disableAnimations = false,
    }) async {
      late bool reduce;
      late bool maybe;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Builder(
            builder: (context) {
              reduce = cloudyReduceMotion(context);
              maybe = cloudyMaybeReduceMotion(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return (reduce, maybe);
    }

    testWidgets('both read false with neither flag set', (tester) async {
      _reduceMotion(tester, on: false);
      expect(await read(tester), (false, false));
    });

    testWidgets("both read MediaQuery's disable-animations flag", (
      tester,
    ) async {
      _reduceMotion(tester, on: false);
      expect(await read(tester, disableAnimations: true), (true, true));
    });

    testWidgets('both read iOS Reduce Motion', (tester) async {
      _reduceMotion(tester, on: true);
      expect(await read(tester), (true, true));
    });
  });

  group('one reader of the animation flag', () {
    test('the scan flags a direct read and passes a comment', () {
      expect(
        _flagReaders({
          'a.dart': 'final r = MediaQuery.disableAnimationsOf(context);',
          'b.dart': '// MediaQuery.disableAnimationsOf(context) is not read',
          'c.dart': 'reduce: media.disableAnimations,',
        }),
        ['a.dart', 'c.dart'],
      );
    });

    test('at most one lib/src file reads MediaQuery directly', () {
      final sources = {
        for (final f in Directory('lib/src').listSync(recursive: true))
          if (f is File && f.path.endsWith('.dart'))
            f.path: f.readAsStringSync(),
      };
      expect(sources, isNotEmpty);
      final readers = _flagReaders(sources);
      expect(
        readers.length,
        lessThanOrEqualTo(1),
        reason: 'every family reads the shared helper: $readers',
      );
    });
  });
}
