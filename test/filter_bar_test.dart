// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFilterBar pins, against the installed web kit (components.css
// "---- Filter bar ----", components.md §Table patterns):
//  - `.filter-bar`: a wrapping row, gap 8, items centred on their line
//  - `.filter-search`: the shipped input with its leading search glyph,
//    `flex: 1 1 220px` capped at 320
//  - the chips: `.tag-info` with a dot and a remove named `Remove <filter>
//    filter`; removing one reports the filter
//  - `chip-in` (opacity 0 -> 1, scale 0.85 -> 1 over --dur-near, ease-out)
//    and the `.closing` costume (`chip-out`, back to 0 / 0.85 over
//    --dur-out-near, the 0.6x exit) before the chip leaves; reduced motion
//    keeps the fades and drops the scale
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 760,
  bool reduceMotion = false,
  bool router = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: router
      ? (context, child) => CloudyHitAreaRouter(child: child!)
      : null,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

const _live = CloudyFilter(id: 'live', label: 'live');
const _pending = CloudyFilter(id: 'pending', label: 'pending');
const _failed = CloudyFilter(id: 'failed', label: 'failed');

CloudyFilterBar _bar(
  List<CloudyFilter> filters, {
  ValueChanged<CloudyFilter>? onRemove,
  ValueChanged<String>? onSearchChanged,
}) => CloudyFilterBar(
  filters: filters,
  onRemove: onRemove ?? (_) {},
  onSearchChanged: onSearchChanged,
  searchPlaceholder: 'search services',
  searchLabel: 'Search services',
);

final Finder _search = find.byKey(const ValueKey('cloudyFilterSearch'));
Finder _chip(Object id) => find.byKey(ValueKey(('cloudyFilterChip', id)));
Finder _chipBody(Object id) => find.descendant(
  of: _chip(id),
  matching: find.byKey(const ValueKey('cloudyTagBody')),
);

/// The chip's entrance or exit costume: its opacity and its scale.
(double, double) _costume(WidgetTester tester, Object id) {
  final fade = tester.widget<Opacity>(
    find.descendant(of: _chip(id), matching: find.byType(Opacity)).first,
  );
  final scale = tester.widget<Transform>(
    find.descendant(of: _chip(id), matching: find.byType(Transform)).first,
  );
  return (fade.opacity, scale.transform.storage[0]);
}

void main() {
  group('the search field', () {
    testWidgets('is the shipped input with the search glyph and its name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_bar(const [])));
      final input = tester.widget<CloudyInput>(
        find.descendant(of: _search, matching: find.byType(CloudyInput)),
      );
      expect(input.placeholder, 'search services');
      expect(input.semanticLabel, 'Search services');
      expect((input.leading! as CloudyIcon).icon, CloudyIcons.search);
      handle.dispose();
    });

    for (final (bar, want) in [
      (760.0, 320.0),
      (300.0, 300.0),
      (240.0, 240.0),
      (200.0, 200.0),
    ]) {
      testWidgets('flex 1 1 220 capped at 320: a $bar bar gives $want', (
        tester,
      ) async {
        await tester.pumpWidget(_app(_bar(const []), width: bar));
        expect(tester.getSize(_search).width, want);
      });
    }

    testWidgets(
      'a chip on its line takes the room the search would grow into',
      (tester) async {
        await tester.pumpWidget(_app(_bar(const [_live]), width: 300));
        await tester.pumpAndSettle();
        final chip = tester.getSize(_chipBody('live')).width;
        // 300 = search + 8 + chip, the search at least its 220 basis
        expect(tester.getSize(_search).width, closeTo(300 - 8 - chip, 0.01));
        expect(tester.getRect(_chip('live')).right, closeTo(300, 0.01));
      },
    );

    testWidgets('typing reports the query', (tester) async {
      final seen = <String>[];
      await tester.pumpWidget(_app(_bar(const [], onSearchChanged: seen.add)));
      await tester.enterText(find.byType(TextField), 'api');
      expect(seen, ['api']);
    });
  });

  group('the chips', () {
    testWidgets('an info tag with a dot and a named remove', (tester) async {
      await tester.pumpWidget(_app(_bar(const [_live])));
      await tester.pumpAndSettle();
      final tag = tester.widget<CloudyTag>(
        find.descendant(of: _chip('live'), matching: find.byType(CloudyTag)),
      );
      expect(tag.label, 'live');
      expect(tag.variant, CloudyTagVariant.info);
      expect(tag.dot, isTrue);
      expect(tag.removeLabel, 'Remove live filter');
    });

    testWidgets('the remove reports its filter', (tester) async {
      final removed = <CloudyFilter>[];
      await tester.pumpWidget(
        _app(_bar(const [_live, _pending], onRemove: removed.add)),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: _chip('pending'),
          matching: find.byKey(const ValueKey('cloudyTagClose')),
        ),
      );
      expect(removed, [_pending]);
    });

    testWidgets('chips sit 8px apart on the search line, centred on it', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_bar(const [_live, _pending])));
      await tester.pumpAndSettle();
      final search = tester.getRect(_search);
      final live = tester.getRect(_chip('live'));
      final pending = tester.getRect(_chip('pending'));
      expect(live.left - search.right, 8);
      expect(pending.left - live.right, 8);
      expect(live.center.dy, closeTo(search.center.dy, 0.01));
    });

    testWidgets('a chip that does not fit wraps to the next line, 8px down', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(_bar(const [_live, _pending, _failed]), width: 330),
      );
      await tester.pumpAndSettle();
      // 220 + 8 + live fits 330; pending does not, so it opens line two
      final search = tester.getRect(_search);
      final pending = tester.getRect(_chip('pending'));
      final failed = tester.getRect(_chip('failed'));
      expect(tester.getRect(_chip('live')).top, lessThan(search.bottom));
      expect(pending.left, 0);
      expect(pending.top, closeTo(search.bottom + 8, 0.01));
      expect(failed.left - pending.right, 8);
    });

    testWidgets('touch: 24 chips centred beside a 36 search', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(_bar(const [_live]), platform: TargetPlatform.iOS, router: true),
      );
      await tester.pumpAndSettle();
      final chip = tester.getRect(_chipBody('live'));
      final search = tester.getRect(_search);
      expect(chip.height, 24);
      expect(search.height, 36);
      expect(chip.center.dy, closeTo(search.center.dy, 0.01));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });
  });

  group('the entrance and the closing costume', () {
    testWidgets('a new chip pops in over --dur-near', (tester) async {
      await tester.pumpWidget(_app(_bar(const [_live])));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(_bar(const [_live, _pending])));
      expect(_costume(tester, 'pending'), (0.0, 0.85));
      await tester.pump(CloudyMotion.near ~/ 2);
      final (opacity, scale) = _costume(tester, 'pending');
      expect(opacity, inExclusiveRange(0, 1));
      expect(scale, inExclusiveRange(0.85, 1));
      await tester.pump(CloudyMotion.near ~/ 2);
      expect(_costume(tester, 'pending'), (1.0, 1.0));
      expect(_costume(tester, 'live'), (1.0, 1.0));
    });

    testWidgets('android: a new chip scales on the fast spring and fades over '
        '--dur-near; a removed one keeps the web exit', (tester) async {
      const android = TargetPlatform.android;
      await tester.pumpWidget(_app(_bar(const [_live]), platform: android));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _app(_bar(const [_live, _pending]), platform: android),
      );
      var elapsed = Duration.zero;
      for (final step in const [30, 30, 60, 60]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final ms = elapsed.inMilliseconds;
        final (opacity, scale) = _costume(tester, 'pending');
        expect(
          opacity,
          closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-9),
          reason: 'fade at ${ms}ms',
        );
        expect(
          scale,
          closeTo(0.85 + 0.15 * springAt(m3Fast, elapsed), 1e-9),
          reason: 'scale at ${ms}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_costume(tester, 'pending'), (1.0, 1.0));
      await tester.pumpWidget(_app(_bar(const [_live]), platform: android));
      await tester.pump(const Duration(milliseconds: 54));
      final e = 1 - webStandard.transform(0.5);
      final (opacity, scale) = _costume(tester, 'pending');
      expect(opacity, closeTo(e, 1e-9));
      expect(scale, closeTo(0.85 + 0.15 * e, 1e-9));
    });

    testWidgets('a removed chip rides the closing costume out at 0.6x, '
        'then leaves', (tester) async {
      await tester.pumpWidget(_app(_bar(const [_live, _pending])));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(_bar(const [_live])));
      expect(_chip('pending'), findsOneWidget);
      await tester.pump(CloudyMotion.outNear ~/ 2);
      final (opacity, scale) = _costume(tester, 'pending');
      expect(opacity, inExclusiveRange(0, 1));
      expect(scale, inExclusiveRange(0.85, 1));
      // one frame past the exit clock: the chip leaves once its exit ends
      await tester.pump(CloudyMotion.outNear ~/ 2);
      await tester.pump(const Duration(milliseconds: 1));
      expect(_chip('pending'), findsNothing);
      expect(_chip('live'), findsOneWidget);
    });

    testWidgets('a closing chip takes no press', (tester) async {
      final removed = <CloudyFilter>[];
      await tester.pumpWidget(
        _app(_bar(const [_live, _pending], onRemove: removed.add)),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(_bar(const [_live], onRemove: removed.add)));
      await tester.tap(
        find.descendant(
          of: _chip('pending'),
          matching: find.byKey(const ValueKey('cloudyTagClose')),
        ),
        warnIfMissed: false,
      );
      expect(removed, isEmpty);
    });

    testWidgets('a chip re-added mid-exit comes back instead of leaving', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_bar(const [_live, _pending])));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(_bar(const [_live])));
      await tester.pump(CloudyMotion.outNear ~/ 2);
      await tester.pumpWidget(_app(_bar(const [_live, _pending])));
      await tester.pumpAndSettle();
      expect(_costume(tester, 'pending'), (1.0, 1.0));
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion keeps the fade and drops the scale'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(_bar(const []), reduceMotion: true));
        await tester.pumpWidget(_app(_bar(const [_live]), reduceMotion: true));
        expect(_costume(tester, 'live'), (0.0, 1.0));
        await tester.pump(CloudyMotion.near ~/ 2);
        final (opacity, scale) = _costume(tester, 'live');
        expect(opacity, inExclusiveRange(0, 1));
        expect(scale, 1);
      });
    }
  });
}
