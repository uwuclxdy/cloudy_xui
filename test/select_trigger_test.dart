// CloudySelectTrigger behaviour pins: the closed/open costumes, the five
// states, the caret turn and geometry, the fold windows, the height ladder and
// the semantics. Exact colours live in select_trigger_colors_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/select.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Center(child: child),
  );
}

Finder _box() => find.byKey(const ValueKey('cloudySelectTriggerBox'));

CloudySelectBorderPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('cloudySelectTriggerBorder')),
            )
            .foregroundPainter!
        as CloudySelectBorderPainter;

BoxDecoration _decoration(WidgetTester tester) {
  return tester.widget<Container>(_box()).decoration! as BoxDecoration;
}

Color _fill(WidgetTester tester) => _decoration(tester).color!;

Border _border(WidgetTester tester) => _painter(tester).sides;

void _noop() {}

void main() {
  testWidgets("the caret is the sprite's chevron-down in a 14px box", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudySelectTrigger(value: 'Production', onPressed: _noop)),
    );
    final caret = find.descendant(
      of: find.byType(CloudySelectTrigger),
      matching: find.byType(CloudyIcon),
    );
    expect(tester.widget<CloudyIcon>(caret).icon, CloudyIcons.chevronDown);
    expect(tester.getSize(caret), const Size(14, 14));
  });

  test('the fold seal completes in the first 28.6% of the open', () {
    expect(cloudyFoldSeal(0), 0.0);
    expect(cloudyFoldSeal(0.714), closeTo(0.0, 0.001));
    expect(cloudyFoldSeal(1), 1.0);
    expect(cloudyFoldSeal(0.9), closeTo(0.65, 0.001));
  });

  test('the fold lift completes in the first half of the open', () {
    expect(cloudyFoldLift(0), 1.0);
    expect(cloudyFoldLift(0.5), 1.0);
    expect(cloudyFoldLift(1), 0.0);
    expect(cloudyFoldLift(0.9), closeTo(0.2, 0.001));
  });

  testWidgets('one rounded outline on the box radius, the value 12px in', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const SizedBox(
          width: 220,
          child: CloudySelectTrigger(value: 'Production', onPressed: _noop),
        ),
      ),
    );
    // The outline is stroked on the same rounded rect the box fills, so the
    // corners carry the line (a per-side border clipped to a radius drops
    // them).
    expect(_painter(tester).radius, _decoration(tester).borderRadius);
    // The outline is the box's own edge: the padding sits inside it.
    expect(
      tester.getSize(find.byKey(const ValueKey('cloudySelectTriggerBorder'))),
      tester.getSize(_box()),
    );
    final text = tester.getTopLeft(find.text('Production')).dx;
    expect(text - tester.getTopLeft(_box()).dx, CloudySpace.s3);
  });

  testWidgets('the value renders 14px 400 at 1.4, truncated', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySelectTrigger(value: 'Production', onPressed: _noop)),
    );
    final text = tester.widget<Text>(find.text('Production'));
    expect(text.style!.fontSize, 14);
    expect(text.style!.fontWeight, CloudyType.w400);
    expect(text.style!.height, 1.4);
    expect(text.style!.color, cloudyMocha.text);
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
  });

  testWidgets('rest is well, one rounded line border, no halo, a text4 caret', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudySelectTrigger(value: 'Production', onPressed: _noop)),
    );
    expect(_fill(tester), cloudyMocha.well);
    final border = _border(tester);
    expect(border.top.color, cloudyMocha.line);
    expect(border.bottom.color, cloudyMocha.line);
    expect(_decoration(tester).borderRadius, CloudyRadii.all);
    expect(_decoration(tester).boxShadow, isNull);
    final caret = tester.widget<IconTheme>(
      find.descendant(
        of: find.byType(CloudySelectTrigger),
        matching: find.byType(IconTheme),
      ),
    );
    expect(caret.data.color, cloudyMocha.text4);
  });

  testWidgets('hover steps the edge to surface3 and the caret to text3', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudySelectTrigger(value: 'Production', onPressed: _noop)),
    );
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(CloudySelectTrigger)));
    await tester.pump();
    expect(_border(tester).top.color, cloudyMocha.surface3);
    // The caret fades on the tint clock; read it settled.
    await tester.pump(CloudyMotion.tint);
    final caret = tester.widget<IconTheme>(
      find.descendant(
        of: find.byType(CloudySelectTrigger),
        matching: find.byType(IconTheme),
      ),
    );
    expect(caret.data.color, cloudyMocha.text3);
    await gesture.removePointer();
    await tester.pump();
  });

  testWidgets('focus rings the shut trigger with a 3px accent halo', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudySelectTrigger(
          value: 'Production',
          onPressed: _noop,
          focusNode: node,
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(_border(tester).top.color, cloudyMocha.accent);
    final shadow = _decoration(tester).boxShadow!.single;
    expect(shadow.color, cloudyMocha.accentLine);
    expect(shadow.spreadRadius, 3);
  });

  testWidgets('invalid keeps the danger edge, with a danger halo on focus', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudySelectTrigger(
          value: 'Production',
          onPressed: _noop,
          invalid: true,
          focusNode: node,
        ),
      ),
    );
    expect(_border(tester).top.color, cloudyMocha.danger);
    node.requestFocus();
    await tester.pump();
    expect(_border(tester).top.color, cloudyMocha.danger);
    expect(
      _decoration(tester).boxShadow!.single.color,
      cloudyMocha.danger.withValues(alpha: 0.30),
    );
  });

  testWidgets('disabled dims the value and caret, keeps well and line', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudySelectTrigger(value: 'Production', onPressed: null)),
    );
    final text = tester.widget<Text>(find.text('Production'));
    expect(text.style!.color, cloudyMocha.textDisabled);
    final caret = tester.widget<IconTheme>(
      find.descendant(
        of: find.byType(CloudySelectTrigger),
        matching: find.byType(IconTheme),
      ),
    );
    expect(caret.data.color, cloudyMocha.textDisabled);
    expect(_fill(tester), cloudyMocha.well);
    expect(_border(tester).top.color, cloudyMocha.line);
    expect(_decoration(tester).boxShadow, isNull);
  });

  testWidgets('open lifts the fill and outlines three sides over a line seam', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudySelectTrigger(
          value: 'Production',
          onPressed: _noop,
          expanded: true,
        ),
      ),
    );
    expect(_fill(tester), cloudyMocha.surface1);
    final border = _border(tester);
    expect(border.top.color, cloudyMocha.accent);
    expect(border.left.color, cloudyMocha.accent);
    expect(border.right.color, cloudyMocha.accent);
    expect(border.bottom.color, cloudyMocha.line);
    expect(_decoration(tester).boxShadow, isNull);
    final radius = _decoration(tester).borderRadius! as BorderRadius;
    expect(radius.topLeft.x, CloudyRadii.r1);
    expect(radius.bottomLeft.x, 0);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0.5,
    );
  });

  testWidgets('open invalid outlines in danger', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudySelectTrigger(
          value: 'Production',
          onPressed: _noop,
          expanded: true,
          invalid: true,
        ),
      ),
    );
    expect(_border(tester).top.color, cloudyMocha.danger);
  });

  testWidgets('the trigger carries button and expanded semantics, squash off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudySelectTrigger(
          value: 'Production',
          onPressed: _noop,
          expanded: true,
          semanticLabel: 'Environment',
        ),
      ),
    );
    final press = tester.widget<CloudyPress>(find.byType(CloudyPress));
    expect(press.squash, isFalse);
    expect(press.button, isTrue);
    expect(press.expanded, isTrue);
    expect(press.semanticLabel, 'Environment');
  });

  testWidgets('Enter and Space activate the trigger', (tester) async {
    var calls = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudySelectTrigger(
          value: 'Production',
          onPressed: () => calls++,
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('reduced motion snaps the caret turn', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudySelectTrigger(
              value: 'Production',
              onPressed: _noop,
              expanded: true,
            ),
          ),
        ),
      ),
    );
    final rotation = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(rotation.duration, Duration.zero);
  });

  testWidgets('reduced motion runs the fold linear with no seal window', (
    tester,
  ) async {
    Widget trigger({required bool expanded}) => _app(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: CloudySelectTrigger(
            value: 'Production',
            onPressed: _noop,
            expanded: expanded,
          ),
        ),
      ),
    );
    double bottomRadius() =>
        (_decoration(tester).borderRadius! as BorderRadius).bottomLeft.x;

    // The web's reduced-motion `.select` rule: the fold runs linear,
    // `--dur-near` (180ms) open and `--dur-out` (72ms) close, and the seal
    // and lift track it with no window (`--seal: var(--fold)`,
    // `--lift: calc(1 - var(--fold))`). Halfway through either, the bottom
    // corners sit at half the radius and the fill halfway to surface1.
    await tester.pumpWidget(trigger(expanded: false));
    await tester.pumpWidget(trigger(expanded: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(bottomRadius(), closeTo(CloudyRadii.r1 / 2, 0.05));
    expect(
      _fill(tester),
      Color.lerp(cloudyMocha.well, cloudyMocha.surface1, 0.5),
    );
    await tester.pumpAndSettle();
    expect(bottomRadius(), 0);

    await tester.pumpWidget(trigger(expanded: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 36));
    expect(bottomRadius(), closeTo(CloudyRadii.r1 / 2, 0.05));
    await tester.pump(const Duration(milliseconds: 40));
    expect(bottomRadius(), CloudyRadii.r1);
  });

  testWidgets('the caret colour fades on the tint clock', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudySelectTrigger(value: 'Production', onPressed: _noop),
      ),
    );
    Color caret() => tester
        .widget<IconTheme>(
          find.descendant(
            of: find.byType(AnimatedRotation),
            matching: find.byType(IconTheme),
          ),
        )
        .data
        .color!;
    const p = cloudyMocha;
    expect(caret(), p.text4);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_box()));
    await tester.pump();
    await tester.pump(CloudyMotion.tint ~/ 2);
    expect(caret(), isNot(p.text4));
    expect(caret(), isNot(p.text3));
    await tester.pumpAndSettle();
    expect(caret(), p.text3);
    await mouse.removePointer();
  });

  testWidgets('the height ladder is 36 fine and 44 on iOS and Android', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudySelectTrigger(value: 'Production', onPressed: _noop),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_box()).height, 36.0);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(
        _appPlatform(
          platform,
          const CloudySelectTrigger(value: 'A', onPressed: _noop),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_box()).height, 44.0, reason: platform.name);
      expect(
        tester.getSize(_box()).width,
        greaterThanOrEqualTo(44.0),
        reason: platform.name,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    handle.dispose();
  });

  testWidgets('android: the 48 ring takes a tap under the router; iOS keeps '
      'the box', (tester) async {
    var taps = 0;
    await expectAndroidRing(
      tester,
      build: () => SizedBox(
        width: 240,
        child: CloudySelectTrigger(
          value: 'Production',
          onPressed: () => taps++,
        ),
      ),
      box: find.byType(CloudySelectTrigger),
      width: 240,
      height: 44,
      count: () => taps,
    );
  });
}
