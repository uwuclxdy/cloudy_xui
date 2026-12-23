// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: an alert taller than its cap scrolls, so Cancel stays
// reachable on a landscape phone at a large text size; right-to-left mirrors
// the row and keeps the stack's cancel last.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is CloudyButton && w.label == label);

Future<List<String?>> _show(
  WidgetTester tester, {
  required List<CloudyAlertAction<String>> actions,
  String title = 'Delete project?',
  String? message = 'Its 12 files go too.',
  Size window = const Size(390, 844),
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = window
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  final results = <String?>[];
  unawaited(
    showCloudyAlert<String>(
      context: context,
      title: title,
      message: message,
      actions: actions,
    ).then(results.add),
  );
  await tester.pumpAndSettle();
  return results;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final message in <String?>[null, 'Its 12 files go too.']) {
    testWidgets(
      'past its height cap the alert scrolls and Cancel stays reachable '
      '(message: ${message != null})',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = errors.add;
        final results = await _show(
          tester,
          actions: _four,
          title: 'Delete the project "Quarterly report 2026"?',
          message: message,
          window: const Size(844, 390),
          scale: 3.1,
        );
        FlutterError.onError = previous;
        expect(errors, isEmpty);
        await tester.ensureVisible(_button('Cancel'));
        await tester.pumpAndSettle();
        final cancel = tester.getRect(_button('Cancel'));
        final panel = tester.getRect(find.byType(CloudyModal));
        expect(cancel.bottom, lessThanOrEqualTo(panel.bottom));
        expect(panel.bottom, lessThanOrEqualTo(390));
        await tester.tap(_button('Cancel'));
        await tester.pumpAndSettle();
        expect(results, ['cancel']);
      },
    );
  }

  testWidgets('a message taller than the cap scrolls, the title and the '
      'actions stay in view', (tester) async {
    final long = List.filled(
      60,
      'Every file, share link and comment in this project goes too.',
    ).join(' ');
    await _show(tester, actions: _two, message: long);
    final panel = tester.getRect(find.byType(CloudyModal));
    for (final label in ['Cancel', 'Delete']) {
      expect(
        tester.getRect(_button(label)).bottom,
        lessThanOrEqualTo(panel.bottom),
      );
    }
    expect(
      tester.getRect(find.text('Delete project?')).top,
      greaterThanOrEqualTo(panel.top),
    );
  });

  testWidgets("an app's test finds the alert's actions as CloudyButtons", (
    tester,
  ) async {
    await _show(tester, actions: _two);
    expect(find.widgetWithText(CloudyButton, 'Delete'), findsOneWidget);
    expect(find.byType(CloudyButton), findsNWidgets(2));
  });

  testWidgets('a one-line label keeps the button height at a large text '
      'size', (tester) async {
    await _show(tester, actions: _two, scale: 2);
    final cancel = tester.getRect(_button('Cancel')).height;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Center(
          child: CloudyButton(
            label: 'Cancel',
            variant: CloudyButtonVariant.secondary,
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(cancel, tester.getRect(find.byType(CloudyButton)).height);
  });

  testWidgets('a long action label wraps inside its button', (tester) async {
    const long =
        'Delete the project, its 12 files and every share link forever';
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    await _show(
      tester,
      actions: const [
        CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(
          label: long,
          value: 'delete',
          role: CloudyAlertRole.destructive,
        ),
      ],
    );
    FlutterError.onError = previous;
    expect(errors, isEmpty);
    final button = tester.getRect(_button(long));
    final label = tester.getRect(
      find.descendant(of: _button(long), matching: find.text(long)),
    );
    expect(button.contains(label.topLeft), isTrue);
    expect(button.contains(label.bottomRight - const Offset(1, 1)), isTrue);
    expect(
      button.height,
      greaterThan(tester.getRect(_button('Cancel')).height),
    );
  });

  testWidgets('three actions stack even when a row would fit', (tester) async {
    await _show(
      tester,
      actions: const [
        CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(label: 'Save', value: 'save', preferred: true),
        CloudyAlertAction(
          label: 'Discard',
          value: 'discard',
          role: CloudyAlertRole.destructive,
        ),
      ],
      window: const Size(1280, 800),
    );
    final cancel = tester.getRect(_button('Cancel'));
    final save = tester.getRect(_button('Save'));
    final discard = tester.getRect(_button('Discard'));
    expect(save.width, cancel.width);
    expect(discard.width, cancel.width);
    expect(save.top, lessThan(discard.top));
    expect(discard.top, lessThan(cancel.top));
  });

  testWidgets('right to left, a row of two puts cancel at the start, the row '
      'against the end edge', (tester) async {
    await _show(tester, actions: _two, direction: TextDirection.rtl);
    final panel = tester.getRect(find.byType(CloudyModal));
    final cancel = tester.getRect(_button('Cancel'));
    final delete = tester.getRect(_button('Delete'));
    expect(cancel.top, delete.top, reason: 'one row');
    expect(cancel.left, greaterThan(delete.left));
    expect(delete.left - panel.left, lessThan(panel.right - cancel.right));
  });

  testWidgets('right to left, a stack keeps the full width and cancel last', (
    tester,
  ) async {
    await _show(tester, actions: _four, direction: TextDirection.rtl);
    final rects = {
      for (final label in ['Cancel', 'Archive', 'Export', 'Delete'])
        label: tester.getRect(_button(label)),
    };
    for (final rect in rects.values) {
      expect(rect.left, rects['Export']!.left);
      expect(rect.width, rects['Export']!.width);
    }
    final lowest = rects.values
        .map((r) => r.top)
        .reduce((a, b) => a > b ? a : b);
    expect(rects['Cancel']!.top, lowest);
  });
}
