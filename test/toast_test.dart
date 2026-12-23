// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToast pins, from the web: `.toast` / `.toast-icon` / `.toast-body` /
// `.toast-title` / `.toast-msg` and the toast's `.close` in components.css,
// `.toast-stack` beside them, `showToast` / `removeToast` in ui.js, and
// overlays.md §Toasts. Opaque surface1 plus the float shadow, r2, 16px padding,
// a 12px gap; the icon in the semantic colour; the title at 500 14/1.3 in
// text, the message at 12/1.55 in text3, 3px under it; the 30px / 36px close
// with `.toast .close:hover` (danger on surface2). Entrance: `popover-in`, a
// fade from 4px up at 0.98 over 180ms, decelerating; exit: `popover-out`, a
// fade to 4px up at 0.98 over 108ms, then the node goes. Reduced motion keeps
// the fades. The stack, centred on every width (not the web's bottom-right):
// 24px up from the safe area's bottom plus the keyboard; under 600px wide 24px
// in from
// each side, from 600px 340px wide and centred; newest last, 8px apart, over
// every route; each toast leaves after 5000ms. The ratio pins are the web's
// own readings, measured with tools/contrast.mjs on the oklch tokens.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/toast.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const _title = 'Deploy complete';
const _message = 'Production updated to v3.2.1.';

final Finder _body = find.byKey(const ValueKey('cloudyToastBody'));
final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));
final Finder _page = find.byKey(const ValueKey('page'));

/// The app with the stack installed by its one builder line.
Widget _app({
  Widget? home,
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduceMotion = false,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets insets = EdgeInsets.zero,
  bool stack = true,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      padding: padding,
      viewInsets: insets,
    ),
    child: stack ? CloudyToastStack(child: child!) : child!,
  ),
  home: home ?? const SizedBox(key: ValueKey('page')),
);

/// A static toast on a 340px column.
Widget _static({
  CloudyToastVariant variant = CloudyToastVariant.success,
  VoidCallback? onDismiss,
}) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(
    width: 340,
    child: CloudyToast(
      variant: variant,
      title: _title,
      message: _message,
      onDismiss: onDismiss ?? () {},
    ),
  ),
);

BuildContext _pageContext(WidgetTester tester) => tester.element(_page);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

double _opacity(WidgetTester tester, [Finder? of]) => tester
    .widget<Opacity>(
      find.ancestor(of: of ?? _body, matching: find.byType(Opacity)).first,
    )
    .opacity;

Offset _translate(WidgetTester tester) {
  final m = tester
      .widget<Transform>(find.byKey(const ValueKey('cloudyPanelTranslate')))
      .transform;
  return Offset(m.storage[12], m.storage[13]);
}

double _scale(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(const ValueKey('cloudyPanelScale')))
    .transform
    .storage[0];

void main() {
  testWidgets('the toast is surface1 with the float shadow, r2, 16 / 12', (
    tester,
  ) async {
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      await tester.pumpWidget(_app(home: _static(), brightness: brightness));
      await tester.pumpAndSettle();
      final box = tester.widget<Container>(_body);
      final deco = box.decoration! as BoxDecoration;
      expect(deco.color, p.surface1);
      expect(deco.borderRadius, CloudyRadii.allR2);
      expect(deco.boxShadow, p.elevFloat);
      // Opaque, so the web's `.toast` with no backdrop filter: --elev-float
      // carries the --lit-2 inset edge, which takes no layout. No glass edge,
      // no blur behind it.
      expect(deco.border, p.litEdge2);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(box.padding, const EdgeInsets.all(16));
      final body = tester.getRect(_body);
      final icon = tester.getRect(find.byType(CloudyIcon).first);
      final close = tester.getRect(_close);
      expect(icon.size, const Size(16, 16));
      expect(icon.left, body.left + 16);
      expect(icon.center.dy, closeTo(body.center.dy, 0.01));
      expect(close.right, body.right - 16);
      expect(tester.getTopLeft(find.text(_title)).dx, icon.right + 12);
      // The row centres every item.
      expect(icon.center.dy, closeTo(body.center.dy, 0.01));
      expect(close.center.dy, closeTo(body.center.dy, 0.01));
    }
  });

  testWidgets('each variant draws its glyph in its semantic colour', (
    tester,
  ) async {
    for (final (variant, colour, glyph) in [
      (CloudyToastVariant.info, cloudyMocha.accent, CloudyIcons.info),
      (CloudyToastVariant.success, cloudyMocha.success, CloudyIcons.success),
      (CloudyToastVariant.warning, cloudyMocha.warning, CloudyIcons.warning),
      (CloudyToastVariant.danger, cloudyMocha.danger, CloudyIcons.error),
    ]) {
      await tester.pumpWidget(_app(home: _static(variant: variant)));
      await tester.pumpAndSettle();
      final icon = find.byType(CloudyIcon).first;
      expect(tester.widget<CloudyIcon>(icon).icon, glyph, reason: '$variant');
      expect(
        tester
            .widget<IconTheme>(
              find.ancestor(of: icon, matching: find.byType(IconTheme)).first,
            )
            .data
            .color,
        colour,
        reason: '$variant',
      );
    }
  });

  testWidgets('the title and the message take their treatments', (
    tester,
  ) async {
    await tester.pumpWidget(_app(home: _static()));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(find.text(_title)).style!;
    expect(title.fontSize, 14);
    expect(title.fontWeight, FontWeight.w500);
    expect(title.height, 1.3);
    expect(title.color, cloudyMocha.text);
    final message = tester.widget<Text>(find.text(_message)).style!;
    expect(message.fontSize, 12);
    expect(message.fontWeight, FontWeight.w400);
    expect(message.height, 1.55);
    expect(message.color, cloudyMocha.text3);
    expect(
      tester.getTopLeft(find.text(_message)).dy -
          tester.getBottomLeft(find.text(_title)).dy,
      3,
    );
  });

  test('every text level, glyph and close state clears its floor', () {
    // Measured: node tools/contrast.mjs on the oklch tokens, surface1 and
    // surface2 per theme.
    for (final (p, title, message, icons, hover) in [
      (cloudyMocha, 10.12, 5.49, [6.48, 7.69, 8.37, 5.18], 4.38),
      (cloudyLatte, 13.47, 5.92, [4.60, 5.46, 5.91, 6.02], 5.04),
    ]) {
      expect(_contrast(p.text, p.surface1), closeTo(title, 0.06));
      expect(_contrast(p.text3, p.surface1), closeTo(message, 0.06));
      for (final (i, variant) in CloudyToastVariant.values.indexed) {
        final ratio = _contrast(cloudyToastStatus(p, variant), p.surface1);
        expect(ratio, closeTo(icons[i], 0.06), reason: '$variant');
        expect(ratio, greaterThanOrEqualTo(3));
      }
      final rest = cloudyToastCloseColors(p, hovered: false);
      expect(rest.glyph, p.text3);
      expect(rest.fill.a, 0);
      final hovered = cloudyToastCloseColors(p, hovered: true);
      expect(hovered.glyph, p.danger);
      expect(hovered.fill, p.surface2);
      expect(_contrast(hovered.glyph, hovered.fill), closeTo(hover, 0.06));
      expect(_contrast(p.text3, p.surface1), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('the close is 30px fine and 36px coarse, its glyph 14px', (
    tester,
  ) async {
    for (final (platform, side) in [
      (TargetPlatform.macOS, 30.0),
      (TargetPlatform.iOS, 36.0),
      (TargetPlatform.android, 36.0),
    ]) {
      await tester.pumpWidget(_app(home: _static(), platform: platform));
      await tester.pumpAndSettle();
      expect(tester.getSize(_close), Size(side, side), reason: '$platform');
      expect(
        tester.getSize(
          find.descendant(of: _close, matching: find.byType(CloudyIcon)),
        ),
        const Size(14, 14),
      );
    }
    // The 36 box's 44 ring is the iOS target under the router an app holds.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(routedApp(TargetPlatform.iOS, _static()));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tester.pumpWidget(routedApp(TargetPlatform.android, _static()));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('the close hover paints danger on surface2', (tester) async {
    await tester.pumpWidget(_app(home: _static()));
    await tester.pumpAndSettle();
    Color fill() =>
        (tester.widget<AnimatedContainer>(_close).decoration! as BoxDecoration)
            .color!;
    expect(fill().a, 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(_close));
    await tester.pumpAndSettle();
    expect(fill(), cloudyMocha.surface2);
    expect(
      tester
          .widget<IconTheme>(
            find
                .ancestor(
                  of: find.descendant(
                    of: _close,
                    matching: find.byType(CloudyIcon),
                  ),
                  matching: find.byType(IconTheme),
                )
                .first,
          )
          .data
          .color,
      cloudyMocha.danger,
    );
  });

  testWidgets('the focused close rings over the bg keyline', (tester) async {
    await tester.pumpWidget(_app(home: _static()));
    await tester.pumpAndSettle();
    cloudyProbeFocus(tester, _close);
    await tester.pumpAndSettle();
    final box = tester.getSize(_close);
    final ring = find
        .ancestor(of: _close, matching: find.byType(CustomPaint))
        .first;
    // No `.close` rule sets a box-shadow, so `.toast .close:focus-visible`
    // keeps the base `0 0 0 1px var(--bg)`.
    expect(
      tester.renderObject(ring),
      paints
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            const Radius.circular(CloudyRadii.r1 + 1),
          ),
          inner: RRect.fromRectAndRadius(
            Offset.zero & box,
            const Radius.circular(CloudyRadii.r1),
          ),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            const Radius.circular(CloudyRadii.r1 + 5),
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            const Radius.circular(CloudyRadii.r1 + 3),
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  testWidgets('it enters on popover-in: a fade from 4px up at 0.98 over '
      '180ms', (tester) async {
    await tester.pumpWidget(_app(home: _static()));
    // The first frame holds the entrance's start: transparent, 4px up, 0.98.
    expect(_opacity(tester), 0);
    expect(_translate(tester), const Offset(0, -4));
    expect(_scale(tester), 0.98);
    final first = tester.getCenter(_body);
    // Decelerating: past half the fade at half the time.
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester), greaterThan(0.5));
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester), 1);
    expect(_translate(tester), Offset.zero);
    expect(_scale(tester), 1);
    // The shrink sits about the toast's centre, the web's default origin.
    expect(tester.getCenter(_body) - first, const Offset(0, 4));
    // The ticker retires on the frame after the tween's last value.
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('android: the move rides the fast spring, the fade keeps '
      '180ms', (tester) async {
    await tester.pumpWidget(
      _app(home: _static(), platform: TargetPlatform.android),
    );
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60, 120]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final ms = elapsed.inMilliseconds;
      expect(
        _opacity(tester),
        closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-6),
        reason: 'opacity at ${ms}ms',
      );
      final x = springAt(m3Fast, elapsed);
      expect(
        _translate(tester).dy,
        closeTo(-4 * (1 - x), 1e-6),
        reason: 'move at ${ms}ms',
      );
      expect(
        _scale(tester),
        closeTo(0.98 + 0.02 * x, 1e-6),
        reason: 'scale at ${ms}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(_translate(tester), Offset.zero);
    expect(_scale(tester), 1);
  });

  testWidgets('dismissing leaves on popover-out over 108ms, then calls back', (
    tester,
  ) async {
    var dismissed = 0;
    await tester.pumpWidget(_app(home: _static(onDismiss: () => dismissed++)));
    await tester.pumpAndSettle();
    await tester.tap(_close);
    await tester.pump();
    expect(_opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 107));
    expect(dismissed, 0);
    expect(_opacity(tester), lessThan(0.1));
    expect(_translate(tester).dy, lessThan(-3.5));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_opacity(tester), 0);
    expect(_translate(tester), const Offset(0, -4));
    expect(_scale(tester), 0.98);
    // The exit completes on the first frame past its 108ms.
    await tester.pump(const Duration(milliseconds: 1));
    expect(dismissed, 1);
  });

  for (final os in [false, true]) {
    testWidgets('reduced motion keeps the fades and drops the moves'
        '${os ? ' (the OS flag)' : ''}', (tester) async {
      if (os) osRemoveAnimations(tester);
      await tester.pumpWidget(_app(home: _static(), reduceMotion: true));
      final first = tester.getTopLeft(_body);
      expect(_opacity(tester), 0);
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.getTopLeft(_body), first);
      expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_body), first);
      await tester.tap(_close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      expect(tester.getTopLeft(_body), first);
      expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
    });
  }

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('a dismiss 60ms into the entrance leaves from the pose on '
        'screen (${platform.name})', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        _app(
          home: _static(onDismiss: () => dismissed++),
          platform: platform,
        ),
      );
      Map<String, double> pose() => {
        'opacity': _opacity(tester),
        'dy': _translate(tester).dy,
        'scale': _scale(tester),
      };
      await tester.pump(const Duration(milliseconds: 60));
      final shown = pose();
      expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
      await tester.tap(_close);
      await tester.pump();
      expectSamePose(pose(), shown, when: 'on the dismiss frame');
      // popover-out: 4px up from the rest, at 0.98.
      await expectPoseRun(
        tester,
        pose,
        from: shown,
        to: const {'opacity': 0, 'dy': -4, 'scale': 0.98},
        share: exitShare,
        phase: 'exit',
      );
      expect(dismissed, 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(_opacity(tester), 0);
      expect(_translate(tester).dy, closeTo(-4, 1e-6));
      expect(_scale(tester), closeTo(0.98, 1e-6));
      await tester.pump(const Duration(milliseconds: 1));
      expect(dismissed, 1);
    });
  }

  testWidgets('reduced motion turned on mid-entrance drops the move at once', (
    tester,
  ) async {
    await tester.pumpWidget(_app(home: _static()));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_translate(tester).dy, lessThan(0));
    await tester.pumpWidget(_app(home: _static(), reduceMotion: true));
    await tester.pump();
    expect(_translate(tester), Offset.zero);
    expect(_scale(tester), 1);
  });

  // The stack sits above the navigator, so no route's Material encloses a
  // shown toast; without its own, Flutter's fallback text style underlines
  // every line in yellow, which the CI goldens' block text cannot show.
  testWidgets('a shown toast draws its text undecorated', (tester) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(_pageContext(tester), title: _title, message: _message);
    await tester.pumpAndSettle();
    for (final line in [_title, _message]) {
      final text = tester.renderObject<RenderParagraph>(find.text(line)).text;
      expect(
        text.style!.decoration ?? TextDecoration.none,
        TextDecoration.none,
        reason: line,
      );
    }
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('show without a stack throws, naming the builder line', (
    tester,
  ) async {
    await tester.pumpWidget(_app(stack: false));
    expect(
      () => CloudyToast.show(
        _pageContext(tester),
        title: _title,
        message: _message,
      ),
      throwsA(
        isA<FlutterError>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('CloudyToastStack'),
            contains(
              'MaterialApp(builder: (context, child) => '
              'CloudyToastStack(child: child!))',
            ),
          ),
        ),
      ),
    );
  });

  // Under 600px wide (Material's compact window class) the toast spans the
  // safe area less 24px on each side; from 600px wide it is 340px, centred in
  // the safe area. 24px up from the safe area's bottom plus the keyboard
  // either way.
  Future<Rect> showAt(
    WidgetTester tester,
    Size window, {
    EdgeInsets padding = EdgeInsets.zero,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    // A fresh stack per call, so a loop never reads an earlier toast.
    await tester.pumpWidget(const SizedBox());
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(padding: padding, insets: insets));
    CloudyToast.show(_pageContext(tester), title: _title, message: _message);
    await tester.pumpAndSettle();
    return tester.getRect(_body);
  }

  testWidgets('from 600px wide the stack centres a 340px toast, 24px up', (
    tester,
  ) async {
    final body = await showAt(tester, const Size(800, 600));
    expect(body.width, 340);
    expect(body.left, 230);
    expect(body.bottom, 576);
  });

  testWidgets('at exactly 600px wide the toast is 340px and centred', (
    tester,
  ) async {
    final body = await showAt(tester, const Size(600, 800));
    expect(body.width, 340);
    expect(body.left, 130);
  });

  testWidgets('under 600px wide the toast keeps 24px on each side', (
    tester,
  ) async {
    // A 412px phone, a 360px one, and the last
    // width before the breakpoint.
    for (final width in [412.0, 360.0, 599.0]) {
      final body = await showAt(tester, Size(width, 800));
      expect(body.left, 24, reason: 'left at $width');
      expect(body.right, width - 24, reason: 'right at $width');
      expect(body.bottom, 800 - 24, reason: 'bottom at $width');
    }
  });

  testWidgets('a phone keeps 24px inside each side of the safe area', (
    tester,
  ) async {
    final body = await showAt(
      tester,
      const Size(412, 900),
      padding: const EdgeInsets.only(left: 30, right: 10, bottom: 34),
      insets: const EdgeInsets.only(bottom: 300),
    );
    expect(body.left, 30 + 24);
    expect(body.right, 412 - 10 - 24);
    expect(body.bottom, 900 - 300 - 34 - 24);
  });

  testWidgets('the window width picks the layout, never the safe area width', (
    tester,
  ) async {
    // A 620 window whose safe area is 560 wide keeps the wide layout.
    final body = await showAt(
      tester,
      const Size(620, 800),
      padding: const EdgeInsets.symmetric(horizontal: 30),
    );
    expect(body.width, 340);
    expect(body.center.dx, 310);
  });

  testWidgets('a wide window centres the toast in the safe area', (
    tester,
  ) async {
    final body = await showAt(
      tester,
      const Size(800, 600),
      padding: const EdgeInsets.only(left: 40, right: 10, bottom: 34),
      insets: const EdgeInsets.only(bottom: 300),
    );
    expect(body.width, 340);
    // The safe area runs 40..790, so its centre is 415.
    expect(body.center.dx, 415);
    expect(body.bottom, 600 - 300 - 34 - 24);
  });

  testWidgets('a newer toast lands under the older one, 8px apart', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final context = _pageContext(tester);
    CloudyToast.show(context, title: 'first', message: _message);
    await tester.pump(const Duration(milliseconds: 500));
    CloudyToast.show(
      context,
      title: 'second',
      message: _message,
      variant: CloudyToastVariant.danger,
    );
    await tester.pumpAndSettle();
    final bodies = _body.evaluate().toList();
    expect(bodies, hasLength(2));
    final first = tester.getRect(
      find.ancestor(of: find.text('first'), matching: _body),
    );
    final second = tester.getRect(
      find.ancestor(of: find.text('second'), matching: _body),
    );
    expect(second.bottom, 600 - 24);
    expect(second.top - first.bottom, 8);
  });

  testWidgets('each toast leaves after 5000ms, the node after its exit', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(_pageContext(tester), title: _title, message: _message);
    await tester.pump();
    // An exit starts its clock on the first frame after its timer, so frame
    // through the last stretch: any earlier timer has a frame to show in.
    await tester.pump(const Duration(milliseconds: 4900));
    for (var t = 4900; t < 4999; t += 11) {
      await tester.pump(const Duration(milliseconds: 11));
    }
    expect(_opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 54));
    expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
    await tester.pump(const Duration(milliseconds: 54));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_body, findsNothing);
  });

  testWidgets('the returned callback dismisses early; the close does too', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final context = _pageContext(tester);
    final dismiss = CloudyToast.show(context, title: _title, message: _message);
    await tester.pumpAndSettle();
    dismiss();
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_body, findsNothing);
    // A second call is a no-op.
    dismiss();
    await tester.pump();
    CloudyToast.show(context, title: _title, message: _message);
    await tester.pumpAndSettle();
    await tester.tap(_close);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_body, findsNothing);
  });

  testWidgets('a dismiss before the stack builds leaves no toast behind', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final context = _pageContext(tester);
    // `CloudyToast.show(...)()`: the toast's state does not exist yet when
    // the early dismiss runs, so the dismissal has to outlive the call.
    CloudyToast.show(context, title: _title, message: _message)();
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_body, findsNothing);
    // Nothing is left to leave later either: past the 5000ms life, the stack
    // stays empty.
    await tester.pump(const Duration(milliseconds: 5000));
    await tester.pump();
    expect(_body, findsNothing);
    // The stack still shows and retires the next toast.
    CloudyToast.show(context, title: _title, message: _message);
    await tester.pumpAndSettle();
    expect(_body, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 5000));
    await tester.pumpAndSettle();
    expect(_body, findsNothing);
  });

  testWidgets('the stack sits over a dialog, and lets the page take taps', (
    tester,
  ) async {
    var pageTaps = 0;
    await tester.pumpWidget(
      _app(
        home: GestureDetector(
          key: const ValueKey('page'),
          behavior: HitTestBehavior.opaque,
          onTap: () => pageTaps++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    final context = _pageContext(tester);
    // A tap where no toast is still reaches the page.
    await tester.tapAt(const Offset(700, 560));
    expect(pageTaps, 1);
    showDialog<void>(
      context: context,
      builder: (_) => const Dialog(child: SizedBox(height: 100)),
    );
    await tester.pumpAndSettle();
    CloudyToast.show(context, title: _title, message: _message);
    await tester.pumpAndSettle();
    // The close answers over the dialog's barrier.
    await tester.tap(_close);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_body, findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('a toast is a status over a live region', (tester) async {
    // ui.js `showToast` sets `role="status"` on every toast. The framework
    // forbids a role and a live region on one node, so the role node wraps
    // the live one, the callout's construction.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(home: _static()));
    await tester.pumpAndSettle();
    final live = tester.getSemantics(_body);
    expect(live.flagsCollection.isLiveRegion, isTrue);
    expect(live.label, '$_title\n$_message');
    expect(live.parent!.getSemanticsData().role, SemanticsRole.status);
    expect(find.bySemanticsLabel('Dismiss'), findsOneWidget);
    handle.dispose();
  });
}
