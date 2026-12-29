// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// An alert's answer that takes a while: nothing closes the alert or starts the
// work a second time until it is through, a failure is said and leaves every
// answer open, and Apple's alert, which closes at the tap, comes again.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final Finder _card = find.byKey(const ValueKey('cloudyModalPanel'));

class _Asked {
  /// The work that was started, in order.
  final List<Completer<String?>> works = [];

  /// What the alert resolved to.
  final List<String?> answers = [];
}

Future<_Asked> _ask(WidgetTester tester) async {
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
  final asked = _Asked();
  unawaited(
    showCloudyAlert<String>(
      context: context,
      title: 'Delete it?',
      message: 'Its files go too.',
      actions: [
        const CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(
          label: 'Delete',
          value: 'delete',
          role: CloudyAlertRole.destructive,
          work: () {
            asked.works.add(Completer());
            return asked.works.last.future;
          },
        ),
      ],
    ).then(asked.answers.add),
  );
  await tester.pumpAndSettle();
  // An answer that destroys takes no tap before it has stood for a while.
  await tester.pump(CloudyMotion.steady);
  return asked;
}

// The mark of an answer at work turns for as long as it runs.
Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('while an answer is at work nothing closes the alert or answers '
      'it again, and it closes once the work is through', (tester) async {
    final asked = await _ask(tester);
    // Twice before the next frame shows that it is at work.
    await tester.tap(find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await _wait(tester);
    final delete = find.widgetWithText(CloudyButton, 'Delete');
    await tester.tap(delete);
    await tester.tap(find.text('Cancel'), warnIfMissed: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.binding.handlePopRoute();
    await _wait(tester);
    expect(asked.works, hasLength(1));
    expect(asked.answers, isEmpty);
    expect(_card, findsOneWidget);
    asked.works.single.complete();
    await tester.pumpAndSettle();
    expect(asked.answers, ['delete']);
    expect(_card, findsNothing);
  });

  testWidgets('work that did not go through is said, one that throws is '
      'reported, and either way the alert can be answered', (tester) async {
    final asked = await _ask(tester);
    await tester.tap(find.text('Delete'));
    await _wait(tester);
    asked.works.last.complete('studio-pc is unreachable.');
    await tester.pumpAndSettle();
    expect(
      find.text('studio-pc is unreachable.').hitTestable(),
      findsOneWidget,
    );
    expect(asked.answers, isEmpty);

    await tester.tap(find.text('Delete'));
    await _wait(tester);
    asked.works.last.completeError(StateError('a bug of the app'));
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pumpAndSettle();
    expect(asked.answers, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(asked.works, hasLength(2));
    expect(asked.answers, ['cancel']);
  });

  testWidgets("Apple's alert comes again with the reason until the work goes "
      'through', (tester) async {
    final native = GlassNative(tester)
      ..install()
      ..alertReply = (Completer<Object?>()..complete(1));
    final asked = await _ask(tester);
    asked.works.single.complete('studio-pc is unreachable.');
    await tester.pumpAndSettle();
    asked.works.last.complete();
    await tester.pumpAndSettle();
    expect(
      [
        for (final call in native.supportCalls)
          if (call.method == 'presentAlert')
            (call.arguments as Map<Object?, Object?>)['message'],
      ],
      ['Its files go too.', 'studio-pc is unreachable.'],
    );
    expect(asked.works, hasLength(2));
    expect(asked.answers, ['delete']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
