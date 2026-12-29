// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn alert's layout: two actions whose words fit share a row, cancel at
// its start, else every action has a line of its own at the alert's full width,
// cancel the lowest, whatever order the app passes; no message drops
// the body; any role may be the preferred action, which native marks and the
// drawn path fills only for a normal action.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const List<CloudyAlertAction<String>> _four = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(label: 'Archive', value: 'archive'),
  CloudyAlertAction(label: 'Export', value: 'export', preferred: true),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

const List<CloudyAlertAction<String>> _two = [
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
];

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.macOS,
});

Future<void> _show(
  WidgetTester tester, {
  required List<CloudyAlertAction<String>> actions,
  String? message = 'Its 12 files go too.',
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  unawaited(
    showCloudyAlert<String>(
      context: context,
      title: 'Delete project?',
      message: message,
      actions: actions,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is CloudyButton && w.label == label);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('two whose words fit share a row that is read from cancel to the '
      'other, whatever the order passed', (tester) async {
    const plain = [
      CloudyAlertAction(label: 'Later', value: 'later'),
      CloudyAlertAction(label: 'Now', value: 'now', preferred: true),
    ];
    final semantics = tester.ensureSemantics();
    for (final (actions, order) in [
      (_two, ['Cancel', 'Delete']),
      (_two.reversed.toList(), ['Cancel', 'Delete']),
      (plain, ['Later', 'Now']),
    ]) {
      for (final direction in TextDirection.values) {
        await _show(tester, actions: actions, direction: direction);
        final [start, end] = [
          for (final l in order) tester.getRect(_button(l)),
        ];
        // By hand: 390 less 8 to the screen's edge and 6 to the card's, twice,
        // and 6 between them.
        final (left, right) = direction == TextDirection.ltr
            ? (start, end)
            : (end, start);
        expect((left.left, left.width), (14.0, 178.0));
        expect((right.left, right.width), (198.0, 178.0));
        expect((left.top, left.height), (right.top, 48.0));
        expect([
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (order.contains(node.label)) node.label,
        ], order);
        final tabbed = <String>[];
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          tabbed.addAll([
            for (final label in order)
              if (Focus.of(
                tester.element(
                  find.descendant(
                    of: _button(label),
                    matching: find.text(label),
                  ),
                ),
              ).hasPrimaryFocus)
                label,
          ]);
        }
        expect(tabbed, order);
        await tester.pumpWidget(const SizedBox());
      }
    }
    semantics.dispose();
  }, variant: _drawn);

  testWidgets('else each has the whole width, cancel is the lowest, whatever '
      'the order passed', (tester) async {
    const long = [
      CloudyAlertAction(
        label: 'Not until tomorrow',
        value: 'cancel',
        role: CloudyAlertRole.cancel,
      ),
      CloudyAlertAction(label: 'Publish it for everybody', value: 'publish'),
    ];
    const longOrder = ['Publish it for everybody', 'Not until tomorrow'];
    for (final (actions, order) in [
      (_four, ['Archive', 'Export', 'Delete', 'Cancel']),
      (long, longOrder),
      (long.reversed.toList(), longOrder),
    ]) {
      await _show(tester, actions: actions);
      final rects = [for (final l in order) tester.getRect(_button(l))];
      // By hand: 390 less 8 to the screen's edge and 6 to the card's, twice.
      expect(
        [for (final r in rects) (r.left, r.width)],
        [for (final _ in order) (14.0, 362.0)],
      );
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].top, rects[i - 1].bottom + 6);
      }
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _drawn);

  testWidgets('no message drops the body', (tester) async {
    await _show(tester, actions: _two);
    final withMessage = tester
        .getSize(find.byKey(const ValueKey('cloudyModalPanel')))
        .height;
    final line = tester.getSize(find.text('Its 12 files go too.')).height;
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, actions: _two, message: null);
    final without = tester
        .getSize(find.byKey(const ValueKey('cloudyModalPanel')))
        .height;
    // The body is the message line and the 6 over it: an empty body would
    // leave those behind.
    expect(withMessage - without, line + 6);
  }, variant: _drawn);

  testWidgets('a preferred cancel is not filled on the drawn path, and with '
      'nothing that destroys it steps back', (tester) async {
    await _show(
      tester,
      actions: const [
        CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
          preferred: true,
        ),
        CloudyAlertAction(label: 'Archive', value: 'archive'),
      ],
    );
    CloudyButtonVariant variant(String label) =>
        tester.widget<CloudyButton>(_button(label)).variant;
    expect(variant('Cancel'), CloudyButtonVariant.secondary);
    expect(variant('Archive'), CloudyButtonVariant.primary);
  }, variant: _drawn);

  testWidgets("a preferred destructive action is Apple's preferred action", (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..install()
      ..alertReply = Completer<Object?>();
    await _show(
      tester,
      actions: const [
        CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(
          label: 'Delete',
          value: 'delete',
          role: CloudyAlertRole.destructive,
          preferred: true,
        ),
      ],
    );
    final present = native.supportCalls.singleWhere(
      (c) => c.method == 'presentAlert',
    );
    expect((present.arguments as Map<Object?, Object?>)['preferred'], 1);
    native.alertReply!.complete(0);
    await tester.pumpAndSettle();
  }, variant: _iOS);
}
