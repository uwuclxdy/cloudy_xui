// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The stack shows at most three toasts: a fourth arriving sends the oldest
// still up out through its normal exit in that frame, its onLeave once it is
// gone, while the others keep their own poses and glide without a jump; a
// burst in one frame keeps the newest three, each surplus leaving through its
// exit or, never shown, never mounting.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pose.dart';

const _message = 'Production updated to v3.2.1.';
const _frame = Duration(milliseconds: 16);

const Map<String, double> _rest = {'opacity': 1, 'dy': 0, 'scale': 1};

/// popover-out: 4px up at 0.98, faded out.
const Map<String, double> _gone = {'opacity': 0, 'dy': -4, 'scale': 0.98};

Widget _app() => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: const SizedBox.expand(key: ValueKey('page')),
);

Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

Finder _part(String title, String key) =>
    find.descendant(of: _toast(title), matching: find.byKey(ValueKey(key)));

/// The toast's own pose: its fade, its move and its scale.
Map<String, double> _pose(WidgetTester tester, String title) => {
  'opacity': tester.widget<Opacity>(_part(title, 'cloudyPanelOpacity')).opacity,
  'dy': tester
      .widget<Transform>(_part(title, 'cloudyPanelTranslate'))
      .transform
      .storage[13],
  'scale': tester
      .widget<Transform>(_part(title, 'cloudyPanelScale'))
      .transform
      .storage[0],
};

bool _atRest(Map<String, double> pose) =>
    pose['opacity'] == 1 && pose['dy'] == 0 && pose['scale'] == 1;

/// The toasts of [titles] mounted now.
List<String> _mounted(List<String> titles) => [
  for (final t in titles)
    if (_toast(t).evaluate().isNotEmpty) t,
];

/// Shows toasts off the page, counting each one's onLeave.
class _Shows {
  new(this.tester);

  final WidgetTester tester;
  final Map<String, int> left = {};

  void call(String title) => CloudyToast.show(
    tester.element(find.byKey(const ValueKey('page'))),
    title: title,
    message: _message,
    onLeave: () => left[title] = (left[title] ?? 0) + 1,
  );
}

void main() {
  testWidgets('a 4th show sends the oldest out on its exit in that '
      'frame, its onLeave once it is gone; never more than three at rest, '
      'the other two keep their poses and glide without a jump', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final show = _Shows(tester);
    for (final t in ['A', 'B', 'C']) {
      show(t);
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    final titles = ['A', 'B', 'C', 'D'];
    final slot = tester.getSize(_toast('B')).height + 8;
    show('D');
    await tester.pump();
    // The frame D joins: A starts its exit from the rest pose.
    expectSamePose(_pose(tester, 'A'), _rest, when: 'on the frame D joins');
    expect(_pose(tester, 'D')['opacity'], 0);
    var tops = {
      for (final t in ['B', 'C']) t: tester.getRect(_toast(t)).top,
    };
    var elapsed = Duration.zero;
    var goneAt = -1;
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
      elapsed += _frame;
      final up = _mounted(titles);
      final resting = [
        for (final t in up)
          if (_atRest(_pose(tester, t))) t,
      ];
      expect(
        resting.length,
        lessThanOrEqualTo(3),
        reason: '${elapsed.inMilliseconds}ms: $resting at rest',
      );
      if (up.contains('A')) {
        if (elapsed < CloudyMotion.outNear) {
          expectSamePose(
            _pose(tester, 'A'),
            lerpPose(_rest, _gone, (key) => exitShare(key, elapsed)),
            when: '${elapsed.inMilliseconds}ms into the exit',
            tolerance: 1e-3,
          );
        }
        expect(show.left['A'], isNull, reason: 'A still mounted');
      } else if (goneAt < 0) {
        goneAt = i;
      }
      for (final t in ['B', 'C']) {
        expectSamePose(
          _pose(tester, t),
          _rest,
          when: '$t at ${elapsed.inMilliseconds}ms',
        );
        final top = tester.getRect(_toast(t)).top;
        // The column rises for D: each frame moves up, by under half a slot.
        expect(
          top,
          lessThanOrEqualTo(tops[t]! + 0.01),
          reason: '$t drops at ${elapsed.inMilliseconds}ms',
        );
        expect(
          tops[t]! - top,
          lessThan(slot / 2),
          reason: '$t jumps at ${elapsed.inMilliseconds}ms',
        );
      }
      tops = {
        for (final t in ['B', 'C']) t: tester.getRect(_toast(t)).top,
      };
    }
    expect(goneAt, greaterThan(0), reason: 'A never left the tree');
    expect(show.left, {'A': 1});
    expect(_mounted(titles), ['B', 'C', 'D']);
    await tester.pumpAndSettle();
    for (final t in ['B', 'C', 'D']) {
      expectSamePose(_pose(tester, t), _rest, when: '$t settled');
    }
    expect(show.left, {'A': 1});
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('six shows in one frame keep the newest three; with '
      'none up the first three never mount', (tester) async {
    await tester.pumpWidget(_app());
    final show = _Shows(tester);
    final titles = [for (var i = 0; i < 6; i++) 'N$i']..forEach(show.call);
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
      expect(_mounted(titles), ['N3', 'N4', 'N5'], reason: 'frame $i');
    }
    expect(show.left, {'N0': 1, 'N1': 1, 'N2': 1});
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('six shows in one frame over three shown: the three '
      'leave through their exits, the first three of the burst never mount', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final show = _Shows(tester);
    final old = ['A', 'B', 'C'];
    for (final t in old) {
      show(t);
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    final burst = [for (var i = 0; i < 6; i++) 'N$i'];
    final titles = [...old, ...burst];
    burst.forEach(show.call);
    await tester.pump();
    for (final t in old) {
      expectSamePose(_pose(tester, t), _rest, when: '$t on the burst frame');
    }
    expect(_mounted(titles), ['A', 'B', 'C', 'N3', 'N4', 'N5']);
    var elapsed = Duration.zero;
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
      elapsed += _frame;
      final up = _mounted(titles);
      expect(up.where((t) => t.startsWith('N')), [
        'N3',
        'N4',
        'N5',
      ], reason: '${elapsed.inMilliseconds}ms');
      final resting = [
        for (final t in up)
          if (_atRest(_pose(tester, t))) t,
      ];
      expect(
        resting.length,
        lessThanOrEqualTo(3),
        reason: '${elapsed.inMilliseconds}ms: $resting at rest',
      );
      if (elapsed < CloudyMotion.outNear) {
        for (final t in old) {
          expectSamePose(
            _pose(tester, t),
            lerpPose(_rest, _gone, (key) => exitShare(key, elapsed)),
            when: '$t ${elapsed.inMilliseconds}ms into the exit',
            tolerance: 1e-3,
          );
        }
      }
    }
    expect(_mounted(titles), ['N3', 'N4', 'N5']);
    expect(show.left, {'N0': 1, 'N1': 1, 'N2': 1, 'A': 1, 'B': 1, 'C': 1});
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
