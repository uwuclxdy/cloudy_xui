// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeBlock's failed copy: onCopy takes a void or Future write; a
// throw or a failed future shows the web's `.code-copy.is-failed` for the
// code block's 1200ms beat (the error glyph in danger on the failed fill,
// "Couldn't copy", the button visible off the pointer), a pending write
// refuses every press and keeps the rest look, the press keeps its own
// outcome through any rebuild, and a failed write goes to the developer log.
// The copy chip and the code block share one internal copy rule.
import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/oklab.dart';

const String _code = 'cargo build --release';
const String _couldntCopy = "Couldn't copy";
const ValueKey<String> _copyKey = ValueKey('cloudyCodeCopy');

/// The block on a page with a fine pointer, so the copy button follows
/// hover, focus and the reader rather than a touch platform's floor.
Widget _app(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness)
          .copyWith(platform: TargetPlatform.macOS),
      home: Center(child: child),
    );

/// The [icon] glyph inside the copy button.
Finder _glyph(CloudyIcons icon) => find.descendant(
  of: find.byKey(_copyKey),
  matching: find.byWidgetPredicate((w) => w is CloudyIcon && w.icon == icon),
);

/// The copy button's fade this frame.
double _buttonOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: find.byKey(_copyKey),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// [icon]'s drawn opacity: every [Opacity] above it, multiplied.
double _glyphOpacity(WidgetTester tester, CloudyIcons icon) {
  var opacity = 1.0;
  for (final o in tester.widgetList<Opacity>(
    find.ancestor(of: _glyph(icon), matching: find.byType(Opacity)),
  )) {
    opacity *= o.opacity;
  }
  return opacity;
}

/// [icon]'s drawn x scale: the pop's own [Transform] above it.
double _glyphScale(WidgetTester tester, CloudyIcons icon) {
  final transform = tester
      .element(_glyph(icon))
      .findAncestorWidgetOfExactType<Transform>();
  return transform?.transform.storage[0] ?? 1;
}

/// The copy button's accessible name.
String? _label(WidgetTester tester) => tester
    .widget<Semantics>(
      find
          .ancestor(of: find.byKey(_copyKey), matching: find.byType(Semantics))
          .first,
    )
    .properties
    .label;

/// The copy button's fill this frame.
Color? _fill(WidgetTester tester) {
  final box = tester.widget<Container>(find.byKey(_copyKey));
  return (box.decoration! as BoxDecoration).color;
}

/// The glyph's tinted colour.
Color? _glyphColour(WidgetTester tester, CloudyIcons icon) =>
    IconTheme.of(tester.element(_glyph(icon))).color;

void main() {
  testWidgets('a write that throws shows the error glyph in danger', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final reports = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    await tester.pumpWidget(
      _app(
        CloudyCodeBlock(
          code: _code,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    // The binding's handler comes back before any assertion: a failed expect
    // is itself reported through FlutterError.
    FlutterError.onError = reports.add;
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    FlutterError.onError = previous;
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_glyph(CloudyIcons.check), findsNothing);
    expect(_glyph(CloudyIcons.copy), findsNothing);
    expect(_label(tester), _couldntCopy);
    await tester.pump(CloudyMotion.tint);
    expect(_glyphColour(tester, CloudyIcons.error), cloudyMocha.danger);
    expect(_fill(tester), cloudyMocha.surface2.withValues(alpha: 0.8));
    // The hold is the check's own 1200ms beat, then the copy glyph.
    await tester.pump(
      const Duration(milliseconds: 1200) -
          CloudyMotion.tint -
          const Duration(milliseconds: 1),
    );
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_label(tester), 'Copy code');
    await tester.pumpAndSettle();
    expect(reports, isEmpty, reason: "the failure is the block's to show");
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an async write that fails shows the failed beat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final reports = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    FlutterError.onError = reports.add;
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    FlutterError.onError = previous;
    // A pending write shows nothing of its own and starts no hold.
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_glyph(CloudyIcons.check), findsNothing);
    expect(_label(tester), 'Copy code');
    expect(
      _buttonOpacity(tester),
      0,
      reason: 'a pending button looks as it does at rest',
    );
    await tester.pump(const Duration(milliseconds: 1300));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_glyph(CloudyIcons.check), findsNothing);
    expect(_label(tester), _couldntCopy);
    await tester.pump(CloudyMotion.tint);
    expect(_glyphColour(tester, CloudyIcons.error), cloudyMocha.danger);
    expect(_fill(tester), cloudyMocha.surface2.withValues(alpha: 0.8));
    await tester.pump(const Duration(milliseconds: 1201));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_glyph(CloudyIcons.error), findsNothing);
    await tester.pumpAndSettle();
    expect(_label(tester), 'Copy code');
    expect(reports, isEmpty);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a completed write shows the check and Copied for the beat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_label(tester), 'Copy code');
    expect(_buttonOpacity(tester), 0);
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    expect(_glyph(CloudyIcons.copy), findsNothing);
    expect(_label(tester), 'Copied');
    await tester.pump(CloudyMotion.tint);
    expect(
      _buttonOpacity(tester),
      1,
      reason: 'the success beat reveals the button without a pointer',
    );
    await tester.pump(const Duration(milliseconds: 1199) - CloudyMotion.tint);
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_label(tester), 'Copy code');
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('the failed fill fades in on the tint clock', (tester) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    write.completeError(StateError('clipboard refused'));
    await tester.pump();
    await tester.pump();
    await tester.pump(CloudyMotion.tint ~/ 2);
    final failed = cloudyMocha.surface2.withValues(alpha: 0.8);
    // A state-driven colour rides the preserve twin and its mid reads the
    // web's Oklab transition within a level.
    expectWithinLevel(
      _fill(tester)!,
      oklabLerp(
        const Color(0x00000000),
        failed,
        CloudyMotion.standard.transform(0.5),
        palette: cloudyMocha,
      ),
      reason: 'the fill mid-way to the failed fill',
    );
    await tester.pump(CloudyMotion.tint ~/ 2);
    expect(_fill(tester), failed);
    await tester.pumpAndSettle();
  });

  testWidgets('the failed glyph fades and pops in and out', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyCodeBlock(
          code: _code,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    // Into the beat: neither whole nor opaque on its first frame.
    expect(_glyphOpacity(tester, CloudyIcons.error), lessThan(1));
    expect(_glyphScale(tester, CloudyIcons.error), closeTo(0.6, 0.01));
    var elapsed = CloudyMotion.near ~/ 2;
    await tester.pump(elapsed);
    final mid = _glyphOpacity(tester, CloudyIcons.error);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
    final midScale = _glyphScale(tester, CloudyIcons.error);
    expect(midScale, greaterThan(0.6));
    expect(midScale, lessThan(1));
    await tester.pump(const Duration(milliseconds: 400));
    elapsed += const Duration(milliseconds: 400);
    expect(_glyphOpacity(tester, CloudyIcons.error), 1);
    expect(_glyphScale(tester, CloudyIcons.error), closeTo(1, 0.001));
    // Out of the beat: the copy glyph fades in rather than cutting.
    await tester.pump(
      const Duration(milliseconds: 1200) -
          elapsed -
          const Duration(milliseconds: 1),
    );
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_glyphOpacity(tester, CloudyIcons.copy), greaterThan(0));
    expect(_glyphOpacity(tester, CloudyIcons.copy), lessThan(1));
    await tester.pumpAndSettle();
    expect(_glyphOpacity(tester, CloudyIcons.copy), 1);
  });

  testWidgets('reduce motion snaps the failed glyph and keeps the beat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _app(
        CloudyCodeBlock(
          code: _code,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    // No fade or pop: the glyph stands whole on its first frame (the web's
    // `animation: none`).
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_glyphOpacity(tester, CloudyIcons.error), 1);
    expect(_glyphScale(tester, CloudyIcons.error), 1);
    expect(_label(tester), _couldntCopy);
    // The hold is the same 1200ms, and the copy glyph returns whole.
    await tester.pump(const Duration(milliseconds: 1199));
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_glyphOpacity(tester, CloudyIcons.copy), 1);
    expect(_label(tester), 'Copy code');
    handle.dispose();
  });

  testWidgets('a pending write refuses a tap, Enter, Space and a reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: copy)));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 1);
    // While the write is pending, a tap, Enter, Space and a screen reader's
    // activate run nothing.
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    final reader = tester.semantics
        .simulatedAccessibilityTraversal()
        .where((n) => n.getSemanticsData().label == 'Copy code')
        .toList();
    expect(reader, hasLength(1));
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: reader.single.id,
      ),
    );
    await tester.pump();
    expect(copies, 1);
    // Once it settles, the next tap copies.
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 2);
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('a copy inside the beat restarts the 1200ms hold', (
    tester,
  ) async {
    var copies = 0;
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => copies++)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 2);
    // The hold restarts at the second copy: the first would end 300ms in.
    await tester.pump(const Duration(milliseconds: 1199));
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the failed beat shows the button for the whole beat off the '
      'pointer', (tester) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    expect(_buttonOpacity(tester), 0, reason: 'hidden at rest');
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyCodeBlock)));
    await tester.pumpAndSettle();
    expect(_buttonOpacity(tester), 1, reason: 'the hover reveals it');
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    // The pointer leaves while the write is pending: the button goes back to
    // its rest look and the pending write shows nothing of its own.
    await gesture.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(_buttonOpacity(tester), 0);
    expect(_glyph(CloudyIcons.copy), findsOneWidget);
    expect(_label(tester), 'Copy code');
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 16));
    expect(
      _buttonOpacity(tester),
      1,
      reason: 'the failed beat reveals it with no pointer, focus or reader',
    );
    await tester.pump(
      const Duration(milliseconds: 1200) -
          CloudyMotion.tint -
          const Duration(milliseconds: 17),
    );
    expect(_buttonOpacity(tester), 1, reason: 'visible through the beat');
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pumpAndSettle();
    expect(_buttonOpacity(tester), 0, reason: 'the rest look fades back out');
    await gesture.removePointer();
  });

  testWidgets('the success beat shows the button with no pointer', (
    tester,
  ) async {
    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: () {})));
    expect(_buttonOpacity(tester), 0);
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 16));
    expect(_buttonOpacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(_buttonOpacity(tester), 1, reason: 'visible through the beat');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(_buttonOpacity(tester), 0);
  });

  testWidgets('an app rebuilding before a failed write shows it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_RebuildingBlockApp(write: () => write.future));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pump();
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_label(tester), _couldntCopy);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an app rebuilding before a successful write shows it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_RebuildingBlockApp(write: () => write.future));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pump();
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    expect(_label(tester), 'Copied');
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an app rebuilding every 100ms shows its outcome', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_TickingBlockApp(write: () => write.future));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_label(tester), _couldntCopy);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    handle.dispose();
  });

  testWidgets('a block moved with a global key keeps its outcome', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    final key = GlobalKey();
    // Another parent, so the block's element leaves the tree and rejoins it.
    Widget tree({required bool moved}) {
      final block = CloudyCodeBlock(
        key: key,
        code: _code,
        onCopy: () => write.future,
      );
      return _app(moved ? Align(child: block) : block);
    }

    await tester.pumpWidget(tree(moved: false));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pumpWidget(tree(moved: true));
    expect(find.byKey(_copyKey), findsOneWidget);
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_label(tester), _couldntCopy);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('onCopy leaving mid-write takes the button and throws nothing', (
    tester,
  ) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pumpWidget(_app(const CloudyCodeBlock(code: _code)));
    expect(find.byKey(_copyKey), findsNothing);
    write.completeError(StateError('clipboard refused'));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    // The block stays mounted with no button: its beat runs out unseen.
    await tester.pump(const Duration(milliseconds: 1300));
  });

  testWidgets('onCopy leaving mid-write and returning keeps the outcome', (
    tester,
  ) async {
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: copy)));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pumpWidget(_app(const CloudyCodeBlock(code: _code)));
    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: copy)));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 1, reason: 'the first write is still pending');
    write.completeError(StateError('clipboard refused'));
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_label(tester), _couldntCopy);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the copy glyph fades back in after the check', (tester) async {
    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: () {})));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1201));
    expect(_glyphOpacity(tester, CloudyIcons.copy), 0);
    await tester.pump(CloudyMotion.near ~/ 2);
    expect(
      _glyphOpacity(tester, CloudyIcons.copy),
      closeTo(CloudyMotion.easeOut.transform(0.5), 1e-9),
    );
    await tester.pump(CloudyMotion.near);
    expect(_glyphOpacity(tester, CloudyIcons.copy), 1);
  });

  testWidgets('danger on the failed fill clears 3:1 in both themes', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        _app(
          CloudyCodeBlock(
            code: _code,
            onCopy: () => throw StateError('clipboard refused'),
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_copyKey));
      await tester.pump();
      await tester.pump(CloudyMotion.near + CloudyMotion.tint);
      final colour = _glyphColour(tester, CloudyIcons.error)!;
      final pre = tester.widget<Container>(
        find.byKey(const ValueKey('cloudyCodePre')),
      );
      final well = (pre.decoration! as BoxDecoration).color!;
      final ground = Color.alphaBlend(_fill(tester)!, well);
      expect(
        contrastRatio(colour, ground),
        greaterThanOrEqualTo(3),
        reason: '${brightness.name}: $colour on $ground',
      );
      await tester.pump(const Duration(seconds: 2));
    }
  });

  testWidgets('a block disposed while a write is pending settles silently', (
    tester,
  ) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(const SizedBox());
    write.completeError(StateError('clipboard refused'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a null onCopy leaves no copy button', (tester) async {
    await tester.pumpWidget(_app(const CloudyCodeBlock(code: _code)));
    expect(find.byKey(_copyKey), findsNothing);
  });

  testWidgets('a synchronous future settles on the press', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyCodeBlock(
          code: _code,
          onCopy: () => SynchronousFuture<void>(null),
        ),
      ),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(_glyph(CloudyIcons.check), findsOneWidget);
    expect(_label(tester), 'Copied');
    await tester.pump(const Duration(seconds: 2));
    handle.dispose();
  });

  testWidgets('a write that never settles keeps refusing', (tester) async {
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: copy)));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 1);
    // A minute later the write still holds the press.
    await tester.pump(const Duration(seconds: 60));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    expect(copies, 1);
  });

  testWidgets('a code change mid-write keeps the pending write', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    Widget build(String code) =>
        _app(CloudyCodeBlock(code: code, onCopy: () => write.future));
    await tester.pumpWidget(build('cargo build --release'));
    await tester.tap(find.byKey(_copyKey));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(build('cargo build --release --locked'));
    expect(find.text('cargo build --release --locked'), findsOneWidget);
    // The rebuilt block still holds the first press's write.
    await tester.tap(find.byKey(_copyKey));
    await tester.pump();
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(_glyph(CloudyIcons.error), findsOneWidget);
    expect(_label(tester), _couldntCopy);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a successful settle after dispose shows nothing', (
    tester,
  ) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _app(CloudyCodeBlock(code: _code, onCopy: () => write.future)),
    );
    await tester.tap(find.byKey(_copyKey));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(const SizedBox());
    write.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('the copy chip and the code block share one copy rule', () {
    for (final (path, name) in [
      ('lib/src/copy_chip.dart', 'CloudyCopyChip'),
      ('lib/src/code_block.dart', 'CloudyCodeBlock'),
    ]) {
      final source = File(path).readAsStringSync();
      expect(
        source,
        contains('void _copy() => _beat.copy(widget.onCopy);'),
        reason: '$path runs its write through the shared beat',
      );
      expect(
        source,
        contains("logName: 'cloudy_xui.$name'"),
        reason: '$path logs under its own name',
      );
      expect(
        source,
        contains('CloudyCopyGlyph(state: _beat.state)'),
        reason: '$path shows the shared glyph',
      );
      for (final own in ['Timer(', 'developer.log(', 'print(']) {
        expect(source, isNot(contains(own)), reason: '$path has its own $own');
      }
    }
    final beat = File('lib/src/copy_beat.dart').readAsStringSync();
    expect(
      'Duration(milliseconds: 1200)'.allMatches(beat),
      hasLength(1),
      reason: 'one 1200ms hold',
    );
  });

  test('the example hands both copy affordances their write future', () {
    final gallery = File('example/lib/gallery_content.dart').readAsStringSync();
    final joined = gallery
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('//'))
        .join(' ');
    expect(
      RegExp(
        r'Future<void> _copy\(String text\) => '
        r'Clipboard\.setData\(ClipboardData\(text: text\)\);',
      ).allMatches(joined),
      hasLength(1),
      reason: 'the gallery write returns its future',
    );
    expect(
      RegExp(r'onCopy: \(\) => _copy\([^)]*\),').allMatches(joined),
      hasLength(3),
      reason: 'every gallery copy callback hands the write on',
    );
    expect(
      RegExp(r'onCopy: \(\) \{').allMatches(joined),
      isEmpty,
      reason: 'no gallery callback drops the write result',
    );
  });
}

/// An app whose `onCopy`, a new closure on every build, marks a rebuild
/// before its write settles, as a screen that sets state from its own copy
/// handler does.
class _RebuildingBlockApp extends StatefulWidget {
  /// Constructs the app around [write].
  // ignore: unnecessary_type_name_in_constructor
  const _RebuildingBlockApp({required this.write});

  final Future<void> Function() write;

  @override
  State<_RebuildingBlockApp> createState() => _RebuildingBlockAppState();
}

class _RebuildingBlockAppState extends State<_RebuildingBlockApp> {
  int _rebuilds = 0;

  @override
  Widget build(BuildContext context) {
    Future<void> copy() {
      setState(() => _rebuilds++);
      return widget.write();
    }

    return _app(CloudyCodeBlock(code: _code, onCopy: copy));
  }
}

/// An app that rebuilds every 100ms, its `onCopy` an inline closure rebuilt
/// with it.
class _TickingBlockApp extends StatefulWidget {
  /// Constructs the app around [write].
  // ignore: unnecessary_type_name_in_constructor
  const _TickingBlockApp({required this.write});

  final Future<void> Function() write;

  @override
  State<_TickingBlockApp> createState() => _TickingBlockAppState();
}

class _TickingBlockAppState extends State<_TickingBlockApp> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _app(CloudyCodeBlock(code: _code, onCopy: () => widget.write()));
}
