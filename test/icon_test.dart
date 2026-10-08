// CloudyIcon pins: the web's size ladder (references/icons.md "`.icon` and
// the size ladder"), the drawing contract's stroke scaling with the box
// ("1.31px at 14, 1.5px at 16, 1.88px at 20", round caps and joins), the
// ambient IconTheme colour standing in for currentColor, and no semantics
// node of its own (§Accessibility).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

/// The paint of every drawPath call [finder]'s glyph painter makes.
List<Paint> _strokes(WidgetTester tester, Finder finder) {
  final strokes = <Paint>[];
  expect(
    tester.renderObject(
      find.descendant(of: finder, matching: find.byType(CustomPaint)),
    ),
    paints..everything((method, args) {
      if (method == #drawPath) strokes.add(args[1] as Paint);
      return true;
    }),
  );
  return strokes;
}

void main() {
  testWidgets('each rung sizes its box', (tester) async {
    for (final (rung, px) in [
      (CloudyIconSize.sm, 14.0),
      (CloudyIconSize.ctl, 15.0),
      (CloudyIconSize.base, 16.0),
      (CloudyIconSize.lg, 20.0),
    ]) {
      await tester.pumpWidget(_app(CloudyIcon(CloudyIcons.plus, size: rung)));
      expect(
        tester.getSize(find.byType(CloudyIcon)),
        Size(px, px),
        reason: rung.name,
      );
    }
  });

  testWidgets('no rung takes the holder IconTheme size', (tester) async {
    await tester.pumpWidget(
      _app(
        const IconTheme(
          data: IconThemeData(size: 32),
          child: CloudyIcon(CloudyIcons.plus),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CloudyIcon)), const Size(32, 32));
  });

  testWidgets('a holder box outranks the rung, as on the web', (tester) async {
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 14,
          height: 14,
          child: CloudyIcon(CloudyIcons.plus, size: CloudyIconSize.lg),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CloudyIcon)), const Size(14, 14));
    // 1.5 of a 16 viewBox painted at 14: 1.3125.
    expect(
      _strokes(tester, find.byType(CloudyIcon)).single.strokeWidth,
      1.3125,
    );
  });

  testWidgets('the stroke scales with the box, round caps and joins', (
    tester,
  ) async {
    // icons.md: 1.31px at 14, 1.5px at 16, 1.88px at 20 (rounded); 15 is
    // 1.5 * 15 / 16 = 1.40625 by hand.
    for (final (rung, width) in [
      (CloudyIconSize.sm, 1.31),
      (CloudyIconSize.ctl, 1.41),
      (CloudyIconSize.base, 1.5),
      (CloudyIconSize.lg, 1.88),
    ]) {
      await tester.pumpWidget(_app(CloudyIcon(CloudyIcons.info, size: rung)));
      final strokes = _strokes(tester, find.byType(CloudyIcon));
      // i-info: the circle, the bar, the dot.
      expect(strokes, hasLength(3), reason: rung.name);
      for (final p in strokes) {
        expect(p.style, PaintingStyle.stroke);
        expect(p.strokeWidth, closeTo(width, 0.005), reason: rung.name);
        expect(p.strokeCap, StrokeCap.round);
        expect(p.strokeJoin, StrokeJoin.round);
      }
    }
  });

  testWidgets('the glyph paints the ambient IconTheme colour', (tester) async {
    const color = Color(0xFF3A6EA5);
    await tester.pumpWidget(
      _app(
        const IconTheme(
          data: IconThemeData(color: color, size: 16),
          child: CloudyIcon(CloudyIcons.check),
        ),
      ),
    );
    expect(
      _strokes(tester, find.byType(CloudyIcon)).single.color.toARGB32(),
      color.toARGB32(),
    );
  });

  testWidgets('the IconTheme opacity dims the glyph', (tester) async {
    await tester.pumpWidget(
      _app(
        const IconTheme(
          data: IconThemeData(color: Color(0xFF3A6EA5), opacity: 0.5),
          child: CloudyIcon(CloudyIcons.check),
        ),
      ),
    );
    // 0.5 of 255 rounds to 0x80.
    expect(
      _strokes(tester, find.byType(CloudyIcon)).single.color.toARGB32(),
      0x803A6EA5,
    );
  });

  testWidgets('beside a label the glyph adds no semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [CloudyIcon(CloudyIcons.plus), Text('New service')],
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('New service')),
      matchesSemantics(label: 'New service'),
    );
    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    expect(labels, ['New service']);
    handle.dispose();
  });
}
