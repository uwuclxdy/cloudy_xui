// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: a hardware PageDown on a drawn alert whose message
// outgrows the height cap scrolls the message and reports nothing, as on
// CloudyModal, on Android and on iOS without Liquid Glass; an empty message
// is no message on both paths ("with no message the alert shows the title,
// one hairline and the actions"); an empty title fails in every build mode.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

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

final String _long = List.filled(
  60,
  'Every file, share link and comment in this project goes too.',
).join(' ');

/// The drawn alert's card.
final Finder _dialog = find.byKey(const ValueKey('cloudyModalPanel'));

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({TargetPlatform.android});

Future<BuildContext> _mount(WidgetTester tester) async {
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
  return context;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('PageDown on a drawn alert with a long message scrolls it and '
      'reports nothing', (tester) async {
    final context = await _mount(tester);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: _long,
        actions: _two,
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getRect(find.text('Delete project?')).top;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(errors, isEmpty);
    expect(tester.getRect(find.text('Delete project?')).top, lessThan(before));
  }, variant: _drawn);

  testWidgets('PageDown on the drawn alert on iOS without Liquid Glass '
      'scrolls it and reports nothing', (tester) async {
    CloudyGlassSupport.debugOverride(available: false);
    final context = await _mount(tester);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: _long,
        actions: _two,
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getRect(find.text('Delete project?')).top;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(errors, isEmpty);
    expect(tester.getRect(find.text('Delete project?')).top, lessThan(before));
  }, variant: _iOS);

  testWidgets('an empty title fails in every build mode', (tester) async {
    final context = await _mount(tester);
    // Thrown at the call, as for an empty action list; the block returns no
    // future, so the matcher never waits on an alert left open.
    expect(() {
      unawaited(
        showCloudyAlert<String>(
          context: context,
          title: '',
          message: 'Saved.',
          actions: _two,
        ),
      );
    }, throwsArgumentError);
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
  }, variant: _drawn);

  testWidgets('an empty message draws no body, as no message does', (
    tester,
  ) async {
    final context = await _mount(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: '',
        actions: _two,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cloudyModalBody')), findsNothing);
    final empty = tester.getSize(_dialog).height;
    await tester.pumpWidget(const SizedBox.shrink());
    final again = await _mount(tester);
    unawaited(
      showCloudyAlert<String>(
        context: again,
        title: 'Delete project?',
        actions: _two,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_dialog).height, empty);
  }, variant: _drawn);

  testWidgets("an empty message reaches Apple's alert as no message", (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..alertReply = Completer<Object?>()
      ..install();
    final context = await _mount(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: '',
        actions: _two,
      ),
    );
    await tester.pumpAndSettle();
    final args =
        native.supportCalls
                .where((c) => c.method == 'presentAlert')
                .single
                .arguments
            as Map<Object?, Object?>;
    expect(args.containsKey('message') ? args['message'] : null, isNull);
    native.alertReply!.complete(1);
    await tester.pumpAndSettle();
  }, variant: _iOS);
}
