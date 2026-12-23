// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDisclosure behaviour pins: the summary's button + expanded
// semantics, open by default and the toggle by tap and keys, the summary's
// geometry (fine, coarse, text scale) and the body's inset onto the label, the
// chevron's quarter turn and its clock, the colours and their snap, the inset
// focus ring and the Android hit ring. Every expected number is the web's
// (components.css "---- Disclosure (native details/summary) ----", the shared
// hover rule, the `:focus-visible` override and the coarse block), never read
// off the widget.
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

final Finder _summary = find.byKey(const ValueKey('cloudyDisclosureSummary'));
final Finder _content = find.byKey(const ValueKey('content'));
final Finder _chevron = find.byType(CloudyIcon);

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  TextScaler scaler = TextScaler.noScaling,
  bool reduce = false,
}) {
  // The platform is pinned under the app's own animated theme, so a re-pump
  // on a new platform lands in its first frame.
  return MaterialApp(
    theme: buildCloudyTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: scaler, disableAnimations: reduce),
      child: Theme(
        data: Theme.of(context).copyWith(platform: platform),
        child: child!,
      ),
    ),
    home: Center(child: SizedBox(width: 320, child: child)),
  );
}

CloudyDisclosure _sample({bool initiallyOpen = true, bool autofocus = false}) {
  return CloudyDisclosure(
    title: 'Edge regions',
    initiallyOpen: initiallyOpen,
    autofocus: autofocus,
    child: const SizedBox(key: ValueKey('content'), height: 20),
  );
}

/// The chevron's turn in quarter turns, read off its paint transform.
double _turns(WidgetTester tester) {
  final m = tester.renderObject<RenderBox>(_chevron).getTransformTo(null);
  return math.atan2(m.storage[1], m.storage[0]) / (math.pi / 2);
}

void main() {
  testWidgets('the summary is a button announcing expanded', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample()));
    var node = tester.getSemantics(find.byType(CloudyPress));
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isExpanded, Tristate.isTrue);
    expect(node.label, 'Edge regions');
    await tester.tap(_summary);
    await tester.pumpAndSettle();
    node = tester.getSemantics(find.byType(CloudyPress));
    expect(node.flagsCollection.isExpanded, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('open by default; a tap, Enter and Space toggle the body', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sample(autofocus: true)));
    await tester.pump();
    expect(_content, findsOneWidget);
    await tester.tap(_summary);
    await tester.pump();
    expect(_content, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(_content, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(_content, findsNothing);

    await tester.pumpWidget(_app(_sample(initiallyOpen: false)));
    await tester.pump();
    expect(_content, findsNothing);
  });

  testWidgets('a closed body keeps its state: typed text survives a close '
      'and a reopen, from either starting state', (tester) async {
    // Native `details` keeps a closed body in the DOM: measured in Chrome, a
    // details authored shut still holds its body node, and an input's value
    // survives shut -> open on the same node.
    for (final initiallyOpen in [true, false]) {
      await tester.pumpWidget(
        _app(
          Material(
            child: CloudyDisclosure(
              key: UniqueKey(),
              title: 'Edge regions',
              initiallyOpen: initiallyOpen,
              child: const TextField(key: ValueKey('field')),
            ),
          ),
        ),
      );
      if (!initiallyOpen) {
        await tester.tap(_summary);
        await tester.pump();
      }
      await tester.enterText(find.byKey(const ValueKey('field')), 'eu-west-2');
      await tester.tap(_summary);
      await tester.pump();
      await tester.tap(_summary);
      await tester.pump();
      expect(
        find.text('eu-west-2'),
        findsOneWidget,
        reason: 'initiallyOpen: $initiallyOpen',
      );
    }
  });

  testWidgets('a closed body takes no height, no hit and no semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _app(
        CloudyDisclosure(
          title: 'Edge regions',
          initiallyOpen: false,
          child: GestureDetector(
            onTap: () => taps++,
            child: const Text('eu-west-2, us-east-1'),
          ),
        ),
      ),
    );
    final whole = tester.getRect(find.byType(CloudyDisclosure));
    expect(whole.height, tester.getSize(_summary).height);
    expect(find.bySemanticsLabel('eu-west-2, us-east-1'), findsNothing);
    // Where the open body's first line would sit: nothing takes the tap.
    await tester.tapAt(Offset(whole.left + 40, whole.bottom + 12));
    expect(taps, 0);
    await tester.tap(_summary);
    await tester.pump();
    expect(find.bySemanticsLabel('eu-west-2, us-east-1'), findsOneWidget);
    expect(
      tester.getRect(find.byType(CloudyDisclosure)).height,
      greaterThan(whole.height),
    );
    handle.dispose();
  });

  testWidgets('the summary is its label plus 8px a side across the full '
      'width, the chevron 14px at 8px in, the label 8px past it', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sample()));
    final summary = tester.getRect(_summary);
    final whole = tester.getRect(find.byType(CloudyDisclosure));
    // 8px padding + the 14px x 1.2 line + 8px padding: 32.8 on a face that
    // keeps the fraction; the test face rounds its line box, so the line is
    // pinned on the style below and the box by its parts.
    final line = tester.getSize(find.text('Edge regions')).height;
    expect(summary.height, closeTo(line + 16, 0.01));
    expect(summary.width, whole.width);
    final chevron = tester.getRect(_chevron);
    expect(chevron.size, const Size(14, 14));
    expect(chevron.left - summary.left, closeTo(8, 0.01));
    expect(chevron.center.dy, closeTo(summary.center.dy, 0.01));
    final label = tester.getRect(find.text('Edge regions'));
    expect(label.left - chevron.right, closeTo(8, 0.01));
    final style = tester
        .renderObject<RenderParagraph>(find.text('Edge regions'))
        .text
        .style!;
    expect(style.fontFamily, CloudyType.sansFamily);
    expect(style.fontSize, 14);
    expect(style.fontWeight, FontWeight.w500);
    expect(style.height, 1.2);
  });

  testWidgets('the body lines up with the label: 8 / 8 / 12 / 30', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sample()));
    final summary = tester.getRect(_summary);
    final whole = tester.getRect(find.byType(CloudyDisclosure));
    final content = tester.getRect(_content);
    expect(content.top - summary.bottom, closeTo(8, 0.01));
    expect(content.left - whole.left, closeTo(30, 0.01));
    expect(whole.right - content.right, closeTo(8, 0.01));
    expect(whole.bottom - content.bottom, closeTo(12, 0.01));
  });

  testWidgets('the body text is the page body: 14px on 1.55 in text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyDisclosure(
          title: 'Edge regions',
          child: Text('eu-west-2, us-east-1'),
        ),
      ),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text('eu-west-2, us-east-1'))
        .text
        .style!;
    expect(style.fontSize, 14);
    expect(style.height, 1.55);
    expect(style.color, cloudyMocha.text);
  });

  testWidgets('the summary floors at 44 on a coarse pointer and grows with '
      'the text scale', (tester) async {
    final handle = tester.ensureSemantics();
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(_app(_sample(), platform: platform));
      expect(tester.getSize(_summary).height, 44, reason: platform.name);
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    await tester.pumpWidget(
      _app(_sample(), scaler: const TextScaler.linear(1.3)),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('Edge regions'),
    );
    expect(paragraph.textScaler, const TextScaler.linear(1.3));
    expect(
      tester.getSize(_summary).height,
      closeTo(paragraph.size.height + 16, 0.01),
    );
    handle.dispose();
  });

  testWidgets('the chevron turns a quarter on open over the tint clock', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sample(initiallyOpen: false)));
    expect(_turns(tester), closeTo(0, 0.001));
    await tester.tap(_summary);
    await tester.pump();
    await tester.pump(CloudyMotion.tint ~/ 2);
    final mid = _turns(tester);
    expect(mid, greaterThan(0.05));
    expect(mid, lessThan(0.95));
    await tester.pump(CloudyMotion.tint);
    expect(_turns(tester), closeTo(1, 0.001));
  });

  testWidgets('reduced motion snaps the chevron', (tester) async {
    await tester.pumpWidget(_app(_sample(initiallyOpen: false), reduce: true));
    await tester.tap(_summary);
    await tester.pump();
    expect(_turns(tester), closeTo(1, 0.001));
  });

  testWidgets('the summary rests text-2, opens text, hovers surface-2 with '
      'no fade', (tester) async {
    Color? label() => tester
        .renderObject<RenderParagraph>(find.text('Edge regions'))
        .text
        .style!
        .color;
    Color? fill() =>
        (tester.widget<Container>(_summary).decoration! as BoxDecoration).color;
    Color? glyph() => IconTheme.of(tester.element(_chevron)).color;

    await tester.pumpWidget(_app(_sample(initiallyOpen: false)));
    expect(label(), cloudyMocha.text2);
    expect(glyph(), cloudyMocha.text2);
    expect(fill(), const Color(0x00000000));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(_summary));
    await tester.pump();
    // The web declares no transition on the summary: the hover lands in the
    // frame the pointer arrives.
    expect(fill(), cloudyMocha.surface2);
    expect(label(), cloudyMocha.text);
    expect(glyph(), cloudyMocha.text);

    await gesture.moveTo(Offset.zero);
    await tester.pump();
    await tester.tap(_summary);
    await tester.pump();
    await gesture.moveTo(Offset.zero);
    await tester.pump();
    expect(label(), cloudyMocha.text);
    expect(fill(), const Color(0x00000000));
  });

  testWidgets('the focus ring sits 2px inside the summary, no keyline', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(_app(_sample(autofocus: true)));
    await tester.pumpAndSettle();
    final box = tester.getSize(_summary);
    final ring = find.ancestor(
      of: _summary,
      matching: find.byType(CustomPaint),
    );
    final outer = RRect.fromRectAndRadius(
      Offset.zero & box,
      const Radius.circular(CloudyRadii.r1),
    );
    expect(
      tester.renderObject(ring.first),
      paints..drrect(
        outer: outer,
        inner: outer.deflate(2),
        color: cloudyMocha.accent,
      ),
    );
    final deco =
        tester.widget<Container>(_summary).decoration! as BoxDecoration;
    expect(deco.boxShadow, isNull);
  });

  testWidgets('android: the summary takes a tap in its 48 ring under the '
      'router; iOS keeps the box', (tester) async {
    // A shut body stays mounted offstage; the onstage finder sees it only
    // once a tap has opened it.
    await expectAndroidRing(
      tester,
      build: () => SizedBox(width: 320, child: _sample(initiallyOpen: false)),
      box: _summary,
      height: CloudyControls.minTarget,
      count: () => _content.evaluate().length,
    );
  });
}
