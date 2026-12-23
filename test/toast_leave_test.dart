// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToast.show's onLeave: it runs once, when the toast is gone from the
// screen, whichever way it leaves (its 5000ms life, the returned dismiss, its
// close, or a dismiss before it ever showed); never while its exit still
// plays, never twice.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

/// The app with the stack installed, and the context to show from.
Future<BuildContext> _mount(WidgetTester tester) async {
  late BuildContext page;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      builder: (context, child) => CloudyToastStack(child: child!),
      home: Builder(
        builder: (context) {
          page = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  return page;
}

VoidCallback _show(BuildContext context, VoidCallback onLeave) =>
    CloudyToast.show(
      context,
      title: 'Busy',
      message: 'Switching account.',
      onLeave: onLeave,
    );

void main() {
  testWidgets('a toast that lives out its 5000ms leaves once, after its exit', (
    tester,
  ) async {
    final page = await _mount(tester);
    var left = 0;
    _show(page, () => left++);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 4990));
    expect(left, 0, reason: 'still showing before its life ends');
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CloudyToast), findsOneWidget);
    expect(left, 0, reason: 'its exit is still on screen');
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsNothing);
    expect(left, 1);
    await tester.pump(const Duration(seconds: 6));
    expect(left, 1, reason: 'never twice');
  });

  testWidgets('the returned dismiss leaves once, after the exit; a second '
      'dismiss adds nothing', (tester) async {
    final page = await _mount(tester);
    var left = 0;
    final dismiss = _show(page, () => left++);
    await tester.pumpAndSettle();
    dismiss();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CloudyToast), findsOneWidget);
    expect(left, 0, reason: 'its exit is still on screen');
    await tester.pumpAndSettle();
    expect(left, 1);
    dismiss();
    await tester.pump(const Duration(seconds: 6));
    expect(left, 1);
  });

  testWidgets('the close leaves once, after the exit', (tester) async {
    final page = await _mount(tester);
    var left = 0;
    _show(page, () => left++);
    await tester.pumpAndSettle();
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsNothing);
    expect(left, 1);
    await tester.pump(const Duration(seconds: 6));
    expect(left, 1);
  });

  testWidgets('a dismiss before the toast shows leaves once, with no exit', (
    tester,
  ) async {
    final page = await _mount(tester);
    var left = 0;
    _show(page, () => left++)();
    await tester.pump();
    expect(find.byType(CloudyToast), findsNothing);
    expect(left, 1);
    await tester.pump(const Duration(seconds: 6));
    expect(left, 1);
  });
}
