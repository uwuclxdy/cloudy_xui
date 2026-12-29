// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: an alert taller than its cap scrolls, so Cancel stays
// reachable on a landscape phone at a large text size.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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
        child: child!,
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
        final panel = tester.getRect(
          find.byKey(const ValueKey('cloudyModalPanel')),
        );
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
    final panel = tester.getRect(
      find.byKey(const ValueKey('cloudyModalPanel')),
    );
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
            size: CloudyButtonSize.lg,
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
}
