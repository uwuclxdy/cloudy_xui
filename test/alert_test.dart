// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: resolves to the picked action's typed value. On iOS with
// Liquid Glass it presents Apple's UIAlertController through the plugin's
// `cloudy_xui` channel (`presentAlert`, the reply the picked action's index);
// everywhere else it is the package's own,its actions mapped by role (cancel
// = primary, destructive = danger, the one preferred = fill, other normals =
// primary). No scrim tap dismisses it; Escape and back run the cancel action.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const List<CloudyAlertAction<String>> _actions = [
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

const List<CloudyAlertAction<String>> _noCancel = [
  CloudyAlertAction(label: 'Archive', value: 'archive'),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

/// The drawn alert's card.
final Finder _dialog = find.byKey(const ValueKey('cloudyModalPanel'));

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.macOS,
});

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
  return context;
}

/// Opens the alert and returns what it resolved to so far.
Future<List<String?>> _show(
  WidgetTester tester, {
  List<CloudyAlertAction<String>> actions = _actions,
}) async {
  final context = await _mount(tester);
  final results = <String?>[];
  unawaited(
    showCloudyAlert<String>(
      context: context,
      title: 'Delete project?',
      message: 'Its 12 files go too.',
      actions: actions,
    ).then(results.add),
  );
  await tester.pumpAndSettle();
  // An answer that destroys takes no tap before it has stood for a while.
  await tester.pump(CloudyMotion.steady);
  return results;
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is CloudyButton && w.label == label);

Iterable<MethodCall> _presents(GlassNative native) =>
    native.supportCalls.where((c) => c.method == 'presentAlert');

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('drawn', () {
    testWidgets('shows the title, the message and every action by role', (
      tester,
    ) async {
      await _show(tester);
      expect(_dialog, findsOneWidget);
      expect(find.text('Delete project?'), findsOneWidget);
      expect(find.text('Its 12 files go too.'), findsOneWidget);
      CloudyButtonVariant variant(String label) =>
          tester.widget<CloudyButton>(_button(label)).variant;
      expect(variant('Cancel'), CloudyButtonVariant.primary);
      expect(variant('Archive'), CloudyButtonVariant.primary);
      expect(variant('Export'), CloudyButtonVariant.fill);
      expect(variant('Delete'), CloudyButtonVariant.danger);
    }, variant: _drawn);

    testWidgets('a tap on an action resolves to its value and closes', (
      tester,
    ) async {
      final results = await _show(tester);
      await tester.tap(_button('Delete'));
      await tester.pumpAndSettle();
      expect(results, ['delete']);
      expect(_dialog, findsNothing);
    }, variant: _drawn);

    testWidgets('Escape runs the cancel action', (tester) async {
      final results = await _show(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(results, ['cancel']);
      expect(_dialog, findsNothing);
    }, variant: _drawn);

    testWidgets('back runs the cancel action', (tester) async {
      final results = await _show(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(results, ['cancel']);
      expect(_dialog, findsNothing);
    }, variant: _drawn);

    testWidgets('a tap on the scrim closes nothing', (tester) async {
      final results = await _show(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      expect(_dialog, findsOneWidget);
    }, variant: _drawn);

    testWidgets('with no cancel action, Escape and back close nothing', (
      tester,
    ) async {
      final results = await _show(tester, actions: _noCancel);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      expect(_dialog, findsOneWidget);
    }, variant: _drawn);

    testWidgets('two preferred actions fail the debug assert', (tester) async {
      final context = await _mount(tester);
      await expectLater(
        () => showCloudyAlert<String>(
          context: context,
          title: 'Delete project?',
          actions: const [
            CloudyAlertAction(label: 'Archive', value: 'a', preferred: true),
            CloudyAlertAction(label: 'Export', value: 'e', preferred: true),
          ],
        ),
        throwsAssertionError,
      );
    }, variant: _drawn);
  });

  group('native', () {
    testWidgets(
      "iOS with Liquid Glass presents Apple's alert, the actions as data",
      (tester) async {
        final native = GlassNative(tester)
          ..install()
          ..alertReply = Completer<Object?>();
        await _show(tester);
        expect(_presents(native), hasLength(1));
        final args =
            _presents(native).single.arguments as Map<Object?, Object?>;
        expect(args, containsPair('title', 'Delete project?'));
        expect(args, containsPair('message', 'Its 12 files go too.'));
        expect(args['actions'], [
          {'label': 'Cancel', 'role': 'cancel'},
          {'label': 'Archive', 'role': 'normal'},
          {'label': 'Export', 'role': 'normal'},
          {'label': 'Delete', 'role': 'destructive'},
        ]);
        expect(args, containsPair('preferred', 2));
        expect(_dialog, findsNothing);
        native.alertReply!.complete(0);
        await tester.pumpAndSettle();
      },
      variant: _iOS,
    );

    testWidgets("a pick on Apple's alert resolves to its action's value", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final reply = native.alertReply = Completer<Object?>();
      final results = await _show(tester);
      expect(results, isEmpty);
      reply.complete(3);
      await tester.pumpAndSettle();
      expect(results, ['delete']);
    }, variant: _iOS);

    for (final bad in <Object>[
      4,
      -1,
      '1',
      1.0,
      {'index': 1},
    ]) {
      testWidgets(
        'a reply naming no action (${bad.runtimeType} $bad) reports one error '
        'and resolves null',
        (tester) async {
          final native = GlassNative(tester)..install();
          final reply = native.alertReply = Completer<Object?>();
          final results = await _show(tester);
          final reported = <FlutterErrorDetails>[];
          final previous = FlutterError.onError;
          FlutterError.onError = reported.add;
          reply.complete(bad);
          await tester.pumpAndSettle();
          FlutterError.onError = previous;
          expect(results, [null]);
          expect(reported, hasLength(1));
          expect(reported.single.library, 'cloudy_xui');
        },
        variant: _iOS,
      );
    }

    testWidgets("Reduce Transparency keeps Apple's alert", (tester) async {
      final native = GlassNative(tester)
        ..support = {'available': true, 'reduceTransparency': true}
        ..install()
        ..alertReply = Completer<Object?>();
      await _show(tester);
      expect(_presents(native), hasLength(1));
      expect(_dialog, findsNothing);
      native.alertReply!.complete(0);
      await tester.pumpAndSettle();
    }, variant: _iOS);

    testWidgets('no Liquid Glass (iOS under 26) draws ours', (tester) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await _show(tester);
      expect(_presents(native), isEmpty);
      expect(_dialog, findsOneWidget);
    }, variant: _iOS);
  });
}
