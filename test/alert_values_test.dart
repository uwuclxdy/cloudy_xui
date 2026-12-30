// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An alert without a cancel action whose action holds null or false reports
// an error in debug, once per place, with the way out: a close without a pick
// cannot be told from that action.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/alert.dart';

Future<BuildContext> _mount(WidgetTester tester) async {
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
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  return context;
}

void main() {
  testWidgets('an alert with no cancel action and a null or false value '
      'reports once per place, naming the way out', (tester) async {
    final context = await _mount(tester);

    void nullValue() {
      unawaited(
        showCloudyAlert<bool?>(
          context: context,
          title: 'Delete project?',
          actions: const [
            CloudyAlertAction(label: 'Delete', value: null),
            CloudyAlertAction(label: 'Archive', value: true),
          ],
        ),
      );
    }

    void falseValue() {
      unawaited(
        showCloudyAlert<bool>(
          context: context,
          title: 'Keep draft?',
          actions: const [
            CloudyAlertAction(label: 'Keep', value: false),
            CloudyAlertAction(label: 'Discard', value: true),
          ],
        ),
      );
    }

    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      nullValue();
      nullValue();
      falseValue();
      falseValue();
    } finally {
      FlutterError.onError = previous;
    }
    expect(reported, hasLength(2));
    final first = reported.first.exception.toString();
    expect(first, contains('Delete'));
    expect(first, contains('null'));
    expect(first, contains('CloudyAlertRole.cancel'));
    final second = reported.last.exception.toString();
    expect(second, contains('Keep'));
    expect(second, contains('false'));
    expect(second, contains('CloudyAlertRole.cancel'));
  });

  testWidgets('an alert with a cancel action, or values other than null and '
      'false, reports nothing', (tester) async {
    final context = await _mount(tester);

    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      unawaited(
        showCloudyAlert<bool>(
          context: context,
          title: 'Delete project?',
          actions: const [
            CloudyAlertAction(
              label: 'Cancel',
              value: false,
              role: CloudyAlertRole.cancel,
            ),
            CloudyAlertAction(
              label: 'Delete',
              value: true,
              role: CloudyAlertRole.destructive,
            ),
          ],
        ),
      );
      unawaited(
        showCloudyAlert<String?>(
          context: context,
          title: 'Open where?',
          actions: const [
            CloudyAlertAction(label: 'Here', value: 'here'),
            CloudyAlertAction(label: 'There', value: 'there'),
          ],
        ),
      );
    } finally {
      FlutterError.onError = previous;
    }
    expect(reported, isEmpty);
  });

  testWidgets("an app's own file named alert.dart keeps its places apart", (
    tester,
  ) async {
    final context = await _mount(tester);
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      for (final show in [showFromA, showFromB]) {
        show(context);
      }
    } finally {
      FlutterError.onError = previous;
    }
    expect(reported, hasLength(2));
  });
}
