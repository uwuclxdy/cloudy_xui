// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn alert's layout: actions that do not fit one row stack at the
// alert's full width; cancel sits leftmost in a row and last in a stack
// whatever order the app passes; no message drops the body; any role may be the
// preferred action, which native marks and the drawn path fills only for a
// normal action.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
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
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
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

  testWidgets('a stack of actions takes the full width, cancel last', (
    tester,
  ) async {
    await _show(tester, actions: _four);
    final rects = {
      for (final label in ['Cancel', 'Archive', 'Export', 'Delete'])
        label: tester.getRect(_button(label)),
    };
    final width = rects['Export']!.width;
    for (final rect in rects.values) {
      expect(rect.width, width);
      expect(rect.left, rects['Export']!.left);
    }
    expect(width, greaterThan(200));
    final lowest = rects.values
        .map((r) => r.top)
        .reduce((a, b) => a > b ? a : b);
    expect(rects['Cancel']!.top, lowest);
  }, variant: _drawn);

  testWidgets('a row of two puts cancel on the left, whatever the order '
      'passed', (tester) async {
    await _show(tester, actions: _two);
    final cancel = tester.getRect(_button('Cancel'));
    final delete = tester.getRect(_button('Delete'));
    expect(cancel.top, delete.top, reason: 'one row');
    expect(cancel.left, lessThan(delete.left));
  }, variant: _drawn);

  testWidgets('no message drops the body', (tester) async {
    await _show(tester, actions: _two);
    final withMessage = tester.getSize(find.byType(CloudyModal)).height;
    final line = tester.getSize(find.text('Its 12 files go too.')).height;
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, actions: _two, message: null);
    final without = tester.getSize(find.byType(CloudyModal)).height;
    // The body is the message line plus its padding and hairline: an empty
    // body would leave the padding behind.
    expect(withMessage - without, greaterThan(line + 30));
  }, variant: _drawn);

  testWidgets('a preferred cancel keeps its secondary tier on the drawn path', (
    tester,
  ) async {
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
