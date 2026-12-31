// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyUnavailable: a control that cannot be used now never runs, however it
// is pressed, says why each time, and loses neither its place, its words nor
// the keyboard when it stops working and works again.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

const String _why = 'desktop is offline.';

void main() {
  testWidgets('a tap in the control, in the ring a finger reaches it by, a '
      'key and a screen reader say why and never run it', (tester) async {
    final handle = tester.ensureSemantics();
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      CloudyGlassSupport.debugOverride(available: false);
      addTearDown(CloudyGlassSupport.debugReset);
      final said = <String?>[];
      var ran = 0;
      Widget app({required bool off}) => routedApp(
        platform,
        CloudyUnavailable(
          why: off ? _why : null,
          onWhy: said.add,
          child: CloudyButton(
            icon: CloudyIcons.refresh,
            size: CloudyButtonSize.sm,
            semanticLabel: 'Restart',
            onPressed: () => ran++,
          ),
        ),
      );
      await tester.pumpWidget(app(off: true));
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(CloudyButton));
      expect(box.size, const Size.square(36));
      final points = [
        box.center,
        ...insideTargetPoints(
          box,
          platform == TargetPlatform.android ? androidTarget : iosTarget,
        ),
      ];
      for (final point in points) {
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(
        said,
        List<String?>.filled(points.length, _why),
        reason: platform.name,
      );
      said.clear();

      final node = tester.getSemantics(find.bySemanticsLabel('Restart'));
      expect(
        node,
        isSemantics(
          label: 'Restart',
          hint: _why,
          isButton: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(
        find.semantics.byPredicate((node) => node.hint == _why),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(said, [_why, _why, _why]);
      expect(ran, 0);

      await tester.pumpWidget(app(off: false));
      await tester.pumpAndSettle();
      expect(said, [_why, _why, _why, null]);
      for (final point in points) {
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(ran, points.length, reason: 'it works again');
      expect(said, hasLength(4));
    }
    handle.dispose();
  });

  testWidgets('a field keeps its text and gets its focus and its cursor back, '
      'and a drag on a slider under it scrolls the list', (tester) async {
    late StateSetter set;
    var off = false;
    final field = FocusNode();
    final text = TextEditingController(text: 'half a sen');
    addTearDown(field.dispose);
    addTearDown(text.dispose);
    final moved = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              Widget wrap(Widget child) => CloudyUnavailable(
                why: off ? _why : null,
                onWhy: (_) {},
                child: child,
              );
              return ListView(
                children: [
                  wrap(TextField(focusNode: field, controller: text)),
                  wrap(CloudySlider(value: 50, onChanged: moved.add)),
                  const SizedBox(height: 2000),
                ],
              );
            },
          ),
        ),
      ),
    );
    field.requestFocus();
    await tester.pump();
    text.selection = const TextSelection.collapsed(offset: 4);
    set(() => off = true);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isFalse);
    await tester.drag(find.byType(CloudySlider), const Offset(60, 0));
    expect(moved, isEmpty);
    await tester.drag(find.byType(CloudySlider), const Offset(0, -30));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      greaterThan(0),
    );
    set(() => off = false);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isTrue);
    expect(text.text, 'half a sen');
    expect(text.selection.baseOffset, 4);
  });

  testWidgets('a reason that is over hears null, never while the app builds', (
    tester,
  ) async {
    final said = <String?>[];
    var other = false;
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudyUnavailable(
                why: other ? 'desktop is offline.' : 'Pick a folder first.',
                onWhy: said.add,
                child: const CloudyButton(label: 'Go'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(said, ['Pick a folder first.']);
    set(() => other = true);
    await tester.pump();
    expect(said, ['Pick a folder first.', null]);
    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(said, ['Pick a folder first.', null, 'desktop is offline.']);
  });
}
