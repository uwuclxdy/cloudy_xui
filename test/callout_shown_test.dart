// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A notice on its way: it turns round from where it stands, it never fires
// something the person did not press or fires it twice, and it is neither
// heard nor in the way once it is gone. What it does to the list round it is in
// callout_in_list_test.dart.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/hit_ring.dart' show expectTouchRing;
import 'helpers/os_flags.dart';

const Duration _frame = Duration(milliseconds: 16);

/// An app that shows a notice, hides it, and takes it away when it is
/// dismissed.
class _Host extends StatefulWidget {
  const new({super.key});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool shown = true;
  int retries = 0;
  int dismissals = 0;

  void show({required bool value}) => setState(() => shown = value);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CloudyCallout(
        title: 'Not saved',
        body: 'The computer did not answer.',
        shown: shown,
        pageNotice: true,
        actions: [
          CloudyPressable(
            key: const ValueKey('retry'),
            onPressed: () => retries++,
            semanticLabel: 'Retry',
            child: const SizedBox(width: 60, height: 30),
          ),
        ],
        onDismiss: () => setState(() {
          dismissals++;
          shown = false;
        }),
        dismissLabel: 'Dismiss',
      ),
      const Text('below'),
    ],
  );
}

Future<_HostState> _pump(WidgetTester tester, {bool reduce = false}) async {
  final key = GlobalKey<_HostState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: CloudyHitAreaRouter(child: child!),
      ),
      home: Scaffold(body: _Host(key: key)),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

/// The room the notice takes.
double _room(WidgetTester tester) => tester.getTopLeft(find.text('below')).dy;

final Finder _retry = find.byKey(const ValueKey('retry'));
final Finder _dismiss = find.byKey(const ValueKey('cloudyCalloutClose'));

/// The labels a screen reader meets.
List<String> _heard(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.label,
];

void main() {
  testWidgets('turned round at any moment it goes on from its place at its '
      'speed', (tester) async {
    for (final turn in [1, 4, 9]) {
      final host = await _pump(tester);
      final full = _room(tester);
      host.show(value: false);
      await tester.pump();
      for (var i = 0; i < turn; i++) {
        await tester.pump(_frame);
      }
      final gone = glideFrom(travelSpring, 1, 0, 0, _frame * turn);
      expect(_room(tester), closeTo(full * gone.at, 0.1));
      host.show(value: true);
      await tester.pump();
      for (var i = 1; i <= 8; i++) {
        await tester.pump(_frame);
        final back = glideFrom(
          travelSpring,
          gone.at,
          1,
          gone.speed,
          _frame * i,
        );
        expect(
          _room(tester),
          closeTo(full * back.at, 0.1),
          reason: 'turned after $turn, frame $i',
        );
      }
      await tester.pumpAndSettle();
      expect(_room(tester), full);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('under reduced motion it gives its room at once and only fades', (
    tester,
  ) async {
    for (final os in [false, true]) {
      if (os) osRemoveAnimations(tester);
      final host = await _pump(tester, reduce: true);
      final full = _room(tester);
      host.show(value: false);
      await tester.pump();
      final rooms = <double>{};
      var frames = 0;
      while (_room(tester) > 0) {
        await tester.pump(_frame);
        rooms.add(_room(tester));
        expect(++frames, lessThan(60));
      }
      expect(rooms, {full, 0});
      expect(frames, greaterThan(4), reason: 'the fade has its time');
      host.show(value: true);
      await tester.pump();
      await tester.pump(_frame);
      expect(_room(tester), full);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('gone, it is neither seen nor heard; shown again it is a new '
      'announcement', (tester) async {
    final handle = tester.ensureSemantics();
    final host = await _pump(tester);
    int region() => tester.semantics
        .simulatedAccessibilityTraversal()
        .firstWhere((node) => node.label.startsWith('Not saved'))
        .id;
    final first = region();
    host.show(value: false);
    await tester.pumpAndSettle();
    expect(_room(tester), 0);
    expect(_heard(tester), ['below']);
    host.show(value: true);
    await tester.pumpAndSettle();
    expect(region(), isNot(first));
    handle.dispose();
  });

  testWidgets('from the frame it leaves in no tap, key or reader reaches its '
      'button; a finger already down ends its press, once', (tester) async {
    final handle = tester.ensureSemantics();
    final host = await _pump(tester);
    final at = tester.getCenter(_retry);
    final id = tester.getSemantics(find.bySemanticsLabel('Retry')).id;
    final focus = Focus.of(
      tester.element(
        find.descendant(of: _retry, matching: find.byType(Focus)).last,
      ),
    )..requestFocus();
    await tester.pump();
    host.show(value: false);
    await tester.pump();
    await tester.tapAt(at);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    focus.requestFocus();
    await tester.pump(_frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: id,
      ),
    );
    await tester.pump(_frame);
    expect(host.retries, 0);
    host.show(value: true);
    await tester.pumpAndSettle();

    for (final (frames, runs) in [(2, 1), (100, 0)]) {
      host.retries = 0;
      final press = await tester.startGesture(tester.getCenter(_retry));
      await tester.pump(_frame);
      host.show(value: false);
      for (var i = 0; i <= frames; i++) {
        await tester.pump(_frame);
      }
      await press.up();
      await tester.pumpAndSettle();
      expect(host.retries, runs, reason: 'released $frames frames in');
      host.show(value: true);
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });

  testWidgets('a dismissal is told once, when the notice is gone, whatever '
      'happens on the way', (tester) async {
    // Dismissed, and dismissed again while it leaves.
    var host = await _pump(tester);
    await tester.tap(_dismiss);
    await tester.pump(_frame);
    expect(host.dismissals, 0);
    await tester.tap(_dismiss, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect((host.dismissals, _room(tester)), (1, 0));
    // Shown again it stays.
    host.show(value: true);
    await tester.pumpAndSettle();
    expect(host.dismissals, 1);
    expect(_room(tester), greaterThan(0));

    // The app hides it while the finger is still on the cross.
    for (final (frames, told) in [(0, 1), (6, 1), (100, 0)]) {
      await tester.pumpWidget(const SizedBox());
      host = await _pump(tester);
      final press = await tester.startGesture(tester.getCenter(_dismiss));
      await tester.pump(_frame);
      host.show(value: false);
      for (var i = 0; i <= frames; i++) {
        await tester.pump(_frame);
      }
      await press.up();
      await tester.pumpAndSettle();
      expect(host.dismissals, told, reason: 'released $frames frames in');
    }
  });

  testWidgets('a finger reaches the cross at its full target', (tester) async {
    var dismissals = 0;
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await expectTouchRing(
        tester,
        platform: platform,
        build: () => SizedBox(
          key: UniqueKey(),
          width: 360,
          child: CloudyCallout(
            title: 'Not saved',
            body: 'The computer did not answer. It will be tried again.',
            onDismiss: () => dismissals++,
            dismissLabel: 'Dismiss',
          ),
        ),
        box: _dismiss,
        size: const Size(36, 36),
        count: () => dismissals,
      );
    }
  });
}
