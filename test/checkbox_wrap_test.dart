// A long CloudyCheckbox label wraps inside its column, as the web's
// `.checkbox-label` does (components.css: `display: flex; align-items: center;
// gap: var(--space-2)`, the box `flex-shrink: 0`, the text an anonymous flex
// item that wraps): the box keeps its size and sits centred on the wrapped
// text block, and a short label still hugs its text. The drawn toggle's
// `.toggle-wrap` row is pinned here the same way (its native row:
// toggle_wrap_native_test.dart).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _noop(bool value) {}

const _long =
    'Deploy every merged branch to the staging cluster before production';

final Finder _box = find.byKey(const ValueKey('cloudyCheckboxBox'));

/// [child] at the top left of a [width]-wide column, as in a phone's page.
Widget _column(double width, Widget child, {TargetPlatform? platform}) =>
    MaterialApp(
      theme: platform == null
          ? buildCloudyTheme()
          : buildCloudyTheme().copyWith(platform: platform),
      home: Align(
        alignment: Alignment.topLeft,
        // Loose inside the column, as a `Column(crossAxisAlignment: start)`
        // child is: the control may take up to the width, never forced to it.
        child: SizedBox(
          width: width,
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    );

/// The number of lines [text] lays out on: the distinct tops of its
/// selection boxes.
int _lines(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(find.text(text))
    .getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )
    .map((box) => box.top)
    .toSet()
    .length;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('${platform.name}: a long label wraps in a 390px column', (
      tester,
    ) async {
      await tester.pumpWidget(
        _column(
          390,
          const CloudyCheckbox(value: true, onChanged: _noop, label: _long),
          platform: platform,
        ),
      );
      // No RenderFlex overflow: the label fits its column.
      expect(tester.takeException(), isNull);
      final text = tester.getRect(find.text(_long));
      final box = tester.getRect(_box);
      expect(text.right, lessThanOrEqualTo(390));
      // The text starts 8px past the box, the web's --space-2 gap.
      expect(text.left, box.right + 8);
      // It wraps onto more than one line.
      expect(_lines(tester, _long), greaterThan(1));
      // The box keeps its size (`flex-shrink: 0`): 20px coarse, 16px fine.
      final side = platform == TargetPlatform.android ? 20.0 : 16.0;
      expect(box.size, Size(side, side));
      // `align-items: center`: the box sits centred on the wrapped block.
      expect(box.center.dy, closeTo(text.center.dy, 0.5));
    });
  }

  testWidgets('a short label still hugs its text', (tester) async {
    await tester.pumpWidget(
      _column(
        390,
        const CloudyCheckbox(
          value: false,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    final text = tester.getRect(find.text('Auto-deploy'));
    final box = tester.getRect(_box);
    expect(_lines(tester, 'Auto-deploy'), 1);
    // The control is as wide as box, gap and the text's own width, never
    // stretched to the column (an `Expanded` label stretches both the text box
    // and the control, so the text's laid-out rect alone cannot tell).
    final natural = tester
        .renderObject<RenderParagraph>(find.text('Auto-deploy'))
        .getMaxIntrinsicWidth(double.infinity);
    expect(
      tester.getSize(find.byType(CloudyCheckbox)).width,
      closeTo(box.width + 8 + natural, 0.01),
    );
    expect(text.left, box.right + 8);
  });

  testWidgets('android: a three-line label centres the box on the lines, not '
      'on the 44px floor', (tester) async {
    const label =
        '$_long, then to every canary region in turn, waiting for '
        'each one to report healthy';
    await tester.pumpWidget(
      _column(
        390,
        const CloudyCheckbox(value: true, onChanged: _noop, label: label),
        platform: TargetPlatform.android,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_lines(tester, label), greaterThanOrEqualTo(3));
    final text = tester.getRect(find.text(label));
    expect(text.height, greaterThan(44), reason: 'taller than the floor');
    expect(tester.getRect(_box).center.dy, closeTo(text.center.dy, 0.5));
  });

  testWidgets('right to left: the box leads at the right, the text wraps to '
      'its left', (tester) async {
    await tester.pumpWidget(
      _column(
        390,
        const Directionality(
          textDirection: TextDirection.rtl,
          child: CloudyCheckbox(value: true, onChanged: _noop, label: _long),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    expect(tester.takeException(), isNull);
    final text = tester.getRect(find.text(_long));
    final box = tester.getRect(_box);
    expect(_lines(tester, _long), greaterThan(1));
    expect(box.left, greaterThan(text.right), reason: 'box at the start');
    expect(text.right, box.left - 8);
    expect(text.left, greaterThanOrEqualTo(0));
  });

  // `.toggle-wrap` is the same flex row (components.css: `display: flex;
  // align-items: center; gap: var(--space-3)`), so a toggle's label wraps too.
  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('${platform.name}: a long toggle label wraps in a 390px '
        'column', (tester) async {
      await tester.pumpWidget(
        _column(
          390,
          const CloudyToggle(value: true, onChanged: _noop, label: _long),
          platform: platform,
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.getRect(find.text(_long));
      final track = tester.getRect(find.byType(CloudyToggleTrack));
      expect(text.right, lessThanOrEqualTo(390));
      expect(text.left, track.right + 12);
      expect(_lines(tester, _long), greaterThan(1));
      expect(track.center.dy, closeTo(text.center.dy, 0.5));
    });
  }

  testWidgets('android: a three-line toggle label centres the track on the '
      'lines, not on the 44px floor', (tester) async {
    const label =
        '$_long, then to every canary region in turn, waiting for '
        'each one to report healthy';
    await tester.pumpWidget(
      _column(
        390,
        const CloudyToggle(value: true, onChanged: _noop, label: label),
        platform: TargetPlatform.android,
      ),
    );
    expect(tester.takeException(), isNull);
    final text = tester.getRect(find.text(label));
    expect(text.height, greaterThan(44), reason: 'taller than the floor');
    expect(
      tester.getRect(find.byType(CloudyToggleTrack)).center.dy,
      closeTo(text.center.dy, 0.5),
    );
  });

  testWidgets('a short toggle label still hugs its text', (tester) async {
    await tester.pumpWidget(
      _column(
        390,
        const CloudyToggle(value: true, onChanged: _noop, label: 'Auto-deploy'),
        platform: TargetPlatform.macOS,
      ),
    );
    final track = tester.getRect(find.byType(CloudyToggleTrack));
    final natural = tester
        .renderObject<RenderParagraph>(find.text('Auto-deploy'))
        .getMaxIntrinsicWidth(double.infinity);
    expect(
      tester.getSize(find.byType(CloudyToggle)).width,
      closeTo(track.width + 12 + natural, 0.01),
    );
  });

  testWidgets('right to left: the toggle track leads at the right, the text '
      'wraps to its left', (tester) async {
    await tester.pumpWidget(
      _column(
        390,
        const Directionality(
          textDirection: TextDirection.rtl,
          child: CloudyToggle(value: true, onChanged: _noop, label: _long),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    expect(tester.takeException(), isNull);
    final text = tester.getRect(find.text(_long));
    final track = tester.getRect(find.byType(CloudyToggleTrack));
    expect(track.left, greaterThan(text.right), reason: 'track at the start');
    expect(text.right, track.left - 12);
  });
}
