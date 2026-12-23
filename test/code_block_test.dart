// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeBlock pins: the well label strip (11px mono 500 text4, file name
// left and language right), the well pre (12px mono text2), and the 24px copy
// button that stays hidden until hover or keyboard focus reveals it with an
// opacity fade on the tint clock, copies through the callback and swaps the
// sprite's i-copy for its i-check on the check-pop keyframe. Its glyph rests
// on text-3 and paints text with the surface-2 fill under keyboard focus
// (`:focus-visible`), never under a touch focus. Hidden, it stays a named
// node a screen reader reaches, read right before its own block's code.
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appFine(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Center(child: child),
);

Widget _appPlatform(TargetPlatform platform, Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Center(child: child),
);

const _code = 'cargo build --release';

void main() {
  testWidgets('the label strip is well with mono 11px 500 text4', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyCodeBlock(
          code: _code,
          fileName: 'deploy.sh',
          language: 'bash',
        ),
      ),
    );
    final head = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyCodeHead')),
    );
    final deco = head.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.well);
    final border = deco.border! as Border;
    expect(border.top.color, cloudyMocha.lineSoft);
    expect(border.bottom, BorderSide.none);
    final name = tester.widget<Text>(find.text('deploy.sh'));
    expect(name.style!.fontFamily, CloudyType.monoFamily);
    expect(name.style!.fontSize, CloudyType.xs.fontSize);
    expect(name.style!.fontWeight, CloudyType.w500);
    expect(name.style!.color, cloudyMocha.text4);
  });

  testWidgets('the pre is well with mono 12px text2', (tester) async {
    await tester.pumpWidget(_app(const CloudyCodeBlock(code: _code)));
    final pre = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyCodePre')),
    );
    final deco = pre.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.well);
    expect((deco.border! as Border).top.color, cloudyMocha.lineSoft);
    final text = tester.widget<Text>(find.text(_code));
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.fontSize, CloudyType.data.fontSize);
    expect(text.style!.color, cloudyMocha.text2);
  });

  testWidgets('the copy button is hidden until hover and copies on tap', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _appFine(
        CloudyCodeBlock(
          code: _code,
          onCopy: () {
            calls++;
          },
        ),
      ),
    );
    double copyOpacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('cloudyCodeCopy')),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    expect(copyOpacity(), 0);

    final center = tester.getCenter(find.byType(CloudyCodeBlock));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    expect(copyOpacity(), 1);

    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 1200));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('the copy button carries the button role and label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: () {})));
    final data = tester.getSemantics(find.bySemanticsLabel('Copy code'));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Copy code');
    handle.dispose();
  });

  testWidgets('Enter and Space activate the copy button', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _appFine(
        CloudyCodeBlock(
          code: _code,
          onCopy: () {
            calls++;
          },
        ),
      ),
    );
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
    await tester.pump(const Duration(milliseconds: 1200));
  });

  testWidgets('keyboard focus paints the focus-visible fill', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    // `.code-copy`'s fill fades on the tint clock: read it settled.
    await tester.pump(CloudyMotion.tint);
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyCodeCopy')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface2.withValues(alpha: 0.8));
  });

  testWidgets('keyboard focus paints the copy glyph text, text-3 at rest', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    Color? glyph() => IconTheme.of(
      tester.element(
        find.descendant(
          of: find.byKey(const ValueKey('cloudyCodeCopy')),
          matching: find.byType(CloudyIcon),
        ),
      ),
    ).color;
    // `.code-copy` rests on `--text-3`; `.code-copy:focus-visible` paints
    // `--text`.
    expect(glyph(), cloudyMocha.text3);
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    // `.code-copy`'s glyph colour fades on the tint clock: read it settled.
    await tester.pump(CloudyMotion.tint);
    expect(glyph(), cloudyMocha.text);
  });

  testWidgets('focus in touch highlight mode keeps the copy glyph text-3', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    expect(focus.focusNode!.hasFocus, isTrue);
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
    // `:focus-visible` never matches a touch focus: the glyph keeps
    // `--text-3`.
    expect(
      IconTheme.of(
        tester.element(
          find.descendant(
            of: find.byKey(const ValueKey('cloudyCodeCopy')),
            matching: find.byType(CloudyIcon),
          ),
        ),
      ).color,
      cloudyMocha.text3,
    );
  });

  testWidgets('the copy button says Copied for the 1200ms hold', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    Semantics copySemantics() => tester.widget<Semantics>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('cloudyCodeCopy')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    expect(copySemantics().properties.label, 'Copied');
    await tester.pump(const Duration(milliseconds: 1300));
    expect(copySemantics().properties.label, 'Copy code');
  });

  testWidgets('a block disposed mid-hold leaves no timer behind', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    // 600ms into the 1200ms hold, the block leaves the tree; an app's widget
    // test ending here fails `A Timer is still pending` unless the hold is
    // cancelled with the block.
    await tester.pump(const Duration(milliseconds: 600));
    // The assertion is the binding's own end-of-test pending-timer check,
    // which runs once this body returns with the block gone.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the copy target is 44px on a coarse platform', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.iOS,
        CloudyCodeBlock(code: _code, onCopy: () {}),
      ),
    );
    final size = tester.getSize(find.byKey(const ValueKey('cloudyCodeCopy')));
    expect(size.width, 44);
    expect(size.height, 44);
  });

  testWidgets('the code text is selectable', (tester) async {
    await tester.pumpWidget(_app(const CloudyCodeBlock(code: _code)));
    expect(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a lone file name pins to the strip right', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyCodeBlock(code: _code, fileName: 'deploy.sh')),
    );
    final name = tester.getRect(find.text('deploy.sh'));
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    expect(name.right, closeTo(head.right - CloudySpace.s4, 1));
  });

  testWidgets('the copy glyph is the sprite i-copy, swapping to i-check', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    final glyph = find.descendant(
      of: find.byKey(const ValueKey('cloudyCodeCopy')),
      matching: find.byType(CloudyIcon),
    );
    expect(tester.widget<CloudyIcon>(glyph).icon, CloudyIcons.copy);
    expect(tester.getSize(glyph), const Size(14, 14));
    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    expect(tester.widget<CloudyIcon>(glyph).icon, CloudyIcons.check);
    expect(tester.getSize(glyph), const Size(14, 14));
    await tester.pump(const Duration(milliseconds: 1300));
    expect(tester.widget<CloudyIcon>(glyph).icon, CloudyIcons.copy);
  });

  for (final reduce in [false, true]) {
    testWidgets(
      reduce
          ? 'reduced motion lands the check at rest'
          : 'the check pops in from 0.6 and transparent',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduce),
              child: Center(
                child: CloudyCodeBlock(code: _code, onCopy: () {}),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
        await tester.pump();
        final check = find.byWidgetPredicate(
          (w) => w is CloudyIcon && w.icon == CloudyIcons.check,
        );
        double opacity() => tester
            .widget<Opacity>(
              find.ancestor(of: check, matching: find.byType(Opacity)).first,
            )
            .opacity;
        double scale() => tester
            .widget<Transform>(
              find.ancestor(of: check, matching: find.byType(Transform)).first,
            )
            .transform
            .storage[0];
        // check-pop: `from { transform: scale(0.6); opacity: 0 }`, and
        // `animation: none` under reduced motion.
        expect(opacity(), reduce ? 1 : 0);
        expect(scale(), reduce ? 1 : closeTo(0.6, 1e-9));
        await tester.pump(CloudyMotion.near);
        expect(opacity(), 1);
        expect(scale(), 1);
        await tester.pump(const Duration(milliseconds: 1300));
      },
    );
  }

  testWidgets('android: the check pops on the fast spring and fades over '
      '--dur-near', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.android,
        CloudyCodeBlock(code: _code, onCopy: () {}),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    final check = find.byWidgetPredicate(
      (w) => w is CloudyIcon && w.icon == CloudyIcons.check,
    );
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final ms = elapsed.inMilliseconds;
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(of: check, matching: find.byType(Opacity)).first,
            )
            .opacity,
        closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-9),
        reason: 'fade at ${ms}ms',
      );
      expect(
        tester
            .widget<Transform>(
              find.ancestor(of: check, matching: find.byType(Transform)).first,
            )
            .transform
            .storage[0],
        closeTo(0.6 + 0.4 * springAt(m3Fast, elapsed), 1e-9),
        reason: 'scale at ${ms}ms',
      );
    }
    await tester.pump(const Duration(milliseconds: 1300));
  });

  testWidgets('the copy is one named button node, no unnamed tap under it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(CloudyCodeBlock(code: _code, onCopy: () {})));
    final copy = tester.getSemantics(find.bySemanticsLabel('Copy code'));
    expect(copy.flagsCollection.isButton, isTrue);
    expect(copy.childrenCount, 0);
    handle.dispose();
  });

  testWidgets('android: the copy takes a tap in its 48 ring under the '
      'router; iOS keeps the box', (tester) async {
    var copies = 0;
    // Three lines, so the block is taller than the copy and its ring.
    await expectAndroidRing(
      tester,
      build: () => SizedBox(
        width: 400,
        child: CloudyCodeBlock(
          code: '$_code\n$_code\n$_code',
          onCopy: () => copies++,
        ),
      ),
      box: find.byKey(const ValueKey('cloudyCodeCopy')),
      width: 44,
      height: 44,
      count: () => copies,
    );
    // The copy waits out its 1200ms check before the test ends.
    await tester.pump(const Duration(milliseconds: 1200));
  });

  // Hover fades the copy button in and out on the tint clock, sampled on
  // consecutive frames.
  testWidgets('hover fades the copy button in and out', (tester) async {
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    double copyOpacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('cloudyCodeCopy')),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    expect(copyOpacity(), 0);

    final center = tester.getCenter(find.byType(CloudyCodeBlock));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    // The flip frame still holds the button hidden.
    await tester.pump();
    expect(copyOpacity(), 0);
    var elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      expect(
        copyOpacity(),
        closeTo(
          CloudyMotion.standard.transform(math.min(1, elapsed / 120)),
          1e-9,
        ),
        reason: 'fade-in at ${elapsed}ms',
      );
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyOpacity(), 1);

    await gesture.removePointer();
    // The flip frame still holds the button shown.
    await tester.pump();
    expect(copyOpacity(), 1);
    elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      expect(
        copyOpacity(),
        closeTo(
          1 - CloudyMotion.standard.transform(math.min(1, elapsed / 120)),
          1e-9,
        ),
        reason: 'fade-out at ${elapsed}ms',
      );
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyOpacity(), 0);
  });

  testWidgets(
    'keyboard focus reaching the copy button fades it in, and Tab out fades '
    'it out',
    (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      await tester.pumpWidget(
        _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
      );
      double copyOpacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('cloudyCodeCopy')),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      final focus = tester.widget<Focus>(
        find.descendant(
          of: find.byType(CloudyCodeBlock),
          matching: find.byType(Focus),
        ),
      );
      // Real Tab traversal reaches the copy button on the second Tab (the
      // block's selection focus goes first); the focus manager applies it in
      // a microtask, so the rebuild and the fade's start frame land on the
      // next pump.
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(
        focus.focusNode!.hasFocus,
        isTrue,
        reason: 'the second Tab lands on the copy button',
      );
      expect(copyOpacity(), 0);
      var elapsed = 0;
      for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += step;
        expect(
          copyOpacity(),
          closeTo(
            CloudyMotion.standard.transform(math.min(1, elapsed / 120)),
            1e-9,
          ),
          reason: 'fade-in at ${elapsed}ms',
        );
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(copyOpacity(), 1);

      // Tab out fades it back out on the same clock.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focus.focusNode!.hasFocus, isFalse);
      expect(copyOpacity(), 1);
      elapsed = 0;
      for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += step;
        expect(
          copyOpacity(),
          closeTo(
            1 - CloudyMotion.standard.transform(math.min(1, elapsed / 120)),
            1e-9,
          ),
          reason: 'fade-out at ${elapsed}ms',
        );
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(copyOpacity(), 0);
    },
  );

  // Leaving mid-fade carries the fade on from the pose on screen, never from
  // rest.
  testWidgets('leaving mid-fade carries the copy fade on from the pose', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    double copyOpacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('cloudyCodeCopy')),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyCodeBlock)));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final pose = copyOpacity();
    expect(pose, closeTo(CloudyMotion.standard.transform(64 / 120), 1e-9));
    await gesture.removePointer();
    await tester.pump();
    expect(copyOpacity(), pose, reason: 'the flip frame holds the pose');
    var elapsed = 0;
    for (final step in const [16, 32, 48]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        copyOpacity(),
        closeTo(pose * (1 - t), 1e-9),
        reason: '${elapsed}ms after leaving',
      );
    }
    await tester.pump(const Duration(milliseconds: 48));
    expect(copyOpacity(), 0);
  });

  // The package keeps fades under reduced motion, and under the OS
  // remove-animations flag the preserved clock runs the fade's whole length —
  // the second run, as an Android device with "remove animations" sets both.
  for (final osFlag in [false, true]) {
    testWidgets('the copy fade keeps its length under reduced motion'
        '${osFlag ? ' and the OS remove-animations flag' : ''}', (
      tester,
    ) async {
      if (osFlag) osRemoveAnimations(tester);
      double copyOpacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('cloudyCodeCopy')),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: CloudyCodeBlock(code: _code, onCopy: () {}),
            ),
          ),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      await gesture.moveTo(tester.getCenter(find.byType(CloudyCodeBlock)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));
      expect(
        copyOpacity(),
        closeTo(CloudyMotion.standard.transform(25 / 120), 1e-9),
        reason: 'fade 25ms in',
      );
      await gesture.removePointer();
      await tester.pump(const Duration(milliseconds: 200));
    });
  }

  // The fade changes nothing about the hidden copy's tap or its keyboard
  // reach (measured on 2b08c7b: a hidden copy takes a tap and fires — opacity
  // is paint-only — and focus, which reveals it, reaches it).
  testWidgets('the hidden copy taps and takes focus', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _appFine(
        CloudyCodeBlock(
          code: _code,
          onCopy: () {
            calls++;
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('cloudyCodeCopy')));
    await tester.pump();
    expect(calls, 1);
    // The copy's 1200ms hold runs out before the focus leg.
    await tester.pump(const Duration(milliseconds: 1300));
    final focus = tester.widget<Focus>(
      find.descendant(
        of: find.byType(CloudyCodeBlock),
        matching: find.byType(Focus),
      ),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();
    expect(focus.focusNode!.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 2);
    await tester.pump(const Duration(milliseconds: 1300));
  });

  // The web's `opacity: 0` copy button stays in the accessibility tree, so a
  // reader moving through a desktop page reaches it without hovering.
  testWidgets('a reader reaches and activates the hidden copy', (tester) async {
    final handle = tester.ensureSemantics();
    var calls = 0;
    await tester.pumpWidget(
      _appFine(
        CloudyCodeBlock(
          code: _code,
          onCopy: () {
            calls++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_copyOpacity(tester), 0, reason: 'hidden: no hover, no focus');
    final copy = tester.semantics
        .simulatedAccessibilityTraversal()
        .where((n) => n.getSemanticsData().label == 'Copy code')
        .toList();
    expect(copy, hasLength(1));
    expect(copy.single.getSemanticsData().flagsCollection.isButton, isTrue);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: copy.single.id,
      ),
    );
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    handle.dispose();
  });

  // The web's DOM puts each block's `.code-copy` right before its own `pre`,
  // so a reader meets every block's Copy code right before that block's code
  // text, wherever the block sits: the block reads as one group, its head
  // first, and never mixes into a sibling block or a list item.
  final scenes = <String, (Widget Function(), List<String>)>{
    'a lone block': (
      () => Center(child: _block('alpha')),
      ['Copy code', 'alpha'],
    ),
    'a lone block with a head': (
      () => Center(child: _block('alpha', head: true)),
      ['alpha.sh', 'bash', 'Copy code', 'alpha'],
    ),
    'two blocks in a column': (
      () => _column([_block('alpha'), _block('beta')]),
      ['Copy code', 'alpha', 'Copy code', 'beta'],
    ),
    'text, a block with a head, a block, text in a column': (
      () => _column([
        const Text('Intro'),
        _block('alpha', head: true),
        _block('beta'),
        const Text('Outro'),
      ]),
      [
        'Intro',
        'alpha.sh',
        'bash',
        'Copy code',
        'alpha',
        'Copy code',
        'beta',
        'Outro',
      ],
    ),
    'two blocks with heads in a column': (
      () => _column([_block('alpha', head: true), _block('beta', head: true)]),
      _twoWithHeads,
    ),
    'two blocks side by side in a row': (
      () => _sideBySide(_block('alpha'), _block('beta')),
      ['Copy code', 'alpha', 'Copy code', 'beta'],
    ),
    'two blocks with heads side by side in a row': (
      () =>
          _sideBySide(_block('alpha', head: true), _block('beta', head: true)),
      _twoWithHeads,
    ),
    'one block in a list view': (
      () => ListView(children: [_block('alpha')]),
      ['Copy code', 'alpha'],
    ),
    'one block with a head in a list view': (
      () => ListView(children: [_block('alpha', head: true)]),
      ['alpha.sh', 'bash', 'Copy code', 'alpha'],
    ),
    'three blocks in a list view': (
      () => ListView(
        children: [_block('alpha'), _block('beta'), _block('gamma')],
      ),
      ['Copy code', 'alpha', 'Copy code', 'beta', 'Copy code', 'gamma'],
    ),
    'a list item holding a title over a block': (
      () => ListView(
        children: [
          _column([const Text('Step 1'), _block('alpha')]),
        ],
      ),
      ['Step 1', 'Copy code', 'alpha'],
    ),
    'a block in a scroll view': (
      () => SingleChildScrollView(child: _column([_block('alpha')])),
      ['Copy code', 'alpha'],
    ),
    'a block beside a sibling that carries a sort key': (
      () => _column([
        Semantics(
          container: true,
          sortKey: const OrdinalSortKey(0),
          child: const Text('Keyed'),
        ),
        _block('alpha'),
      ]),
      ['Keyed', 'Copy code', 'alpha'],
    ),
    'blocks the app orders by sort keys': (
      () => _column([
        Semantics(
          container: true,
          sortKey: const OrdinalSortKey(2),
          child: _block('alpha'),
        ),
        Semantics(
          container: true,
          sortKey: const OrdinalSortKey(1),
          child: _block('beta'),
        ),
      ]),
      ['Copy code', 'beta', 'Copy code', 'alpha'],
    ),
    'two blocks in a right-to-left column': (
      () => Directionality(
        textDirection: TextDirection.rtl,
        child: _column([_block('alpha'), _block('beta')]),
      ),
      ['Copy code', 'alpha', 'Copy code', 'beta'],
    ),
  };
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    for (final MapEntry(key: name, value: (build, order)) in scenes.entries) {
      testWidgets('a reader meets Copy code right before its own code: $name, '
          '${platform.name}', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(_page(platform, build()));
        await tester.pumpAndSettle();
        expect(_readingOrder(tester), order);
        handle.dispose();
      });
    }
  }

  // A desktop reader's cursor landing on the hidden copy reveals it, as
  // keyboard focus does: the engine reports reader focus as
  // didGainAccessibilityFocus, and the copy hides again when it moves on.
  testWidgets('a reader focusing the hidden copy reveals it, and the reader '
      'focus leaving hides it again', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _appFine(CloudyCodeBlock(code: _code, onCopy: () {})),
    );
    await tester.pumpAndSettle();
    expect(_copyOpacity(tester), 0, reason: 'hidden: no hover, no focus');
    final copy = tester.semantics
        .simulatedAccessibilityTraversal()
        .where((n) => n.getSemanticsData().label == 'Copy code')
        .toList();
    expect(copy, hasLength(1));

    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.didGainAccessibilityFocus,
        viewId: tester.view.viewId,
        nodeId: copy.single.id,
      ),
    );
    await tester.pump();
    expect(_copyOpacity(tester), 0, reason: 'the fade starts at hidden');
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _copyOpacity(tester);
    expect(mid, isNot(0), reason: 'the reveal runs while the reader is on it');
    expect(mid, isNot(1), reason: 'still mid-fade');
    await tester.pump(const Duration(milliseconds: 120));
    expect(_copyOpacity(tester), 1, reason: 'revealed: the reader is on it');

    // The reader's cursor moves on: the copy fades back out.
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.didLoseAccessibilityFocus,
        viewId: tester.view.viewId,
        nodeId: copy.single.id,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_copyOpacity(tester), isNot(1), reason: 'the hide runs');
    await tester.pump(const Duration(milliseconds: 120));
    expect(_copyOpacity(tester), 0, reason: 'hidden again');
    handle.dispose();
  });
}

/// The copy button's fade this frame.
double _copyOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('cloudyCodeCopy')),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// A block with a copy button whose code reads [code]; a head names the
/// file after it.
CloudyCodeBlock _block(String code, {bool head = false}) => CloudyCodeBlock(
  code: code,
  fileName: head ? '$code.sh' : null,
  language: head ? 'bash' : null,
  onCopy: () {},
);

const _twoWithHeads = [
  'alpha.sh',
  'bash',
  'Copy code',
  'alpha',
  'beta.sh',
  'bash',
  'Copy code',
  'beta',
];

Widget _column(List<Widget> children) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 12,
  children: children,
);

Widget _sideBySide(Widget start, Widget end) => Row(
  spacing: 12,
  children: [
    Expanded(child: start),
    Expanded(child: end),
  ],
);

Widget _page(TargetPlatform platform, Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

/// The non-empty labels a screen reader meets, in its traversal order.
List<String> _readingOrder(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .map((n) => n.getSemanticsData().label)
    .where((label) => label.isNotEmpty)
    .toList();
