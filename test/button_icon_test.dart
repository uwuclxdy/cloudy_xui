// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton takes its icon as data, a CloudyIcons value: the drawn button
// draws the glyph, and on iOS 26+ Apple's button gets it as an image, as the
// native bars do.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

/// [child] under the theme with the reader's text scale.
Widget _scaled(Widget child, double scale) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: Center(child: child),
    ),
  ),
);

/// The view y of the first alphabetic baseline [text] draws.
double _baselineOfText(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  final baseline = paragraph.getDryBaseline(
    paragraph.constraints,
    TextBaseline.alphabetic,
  )!;
  return paragraph.localToGlobal(Offset(0, baseline)).dy;
}

/// The baseline [finder]'s box answers, read off a `Row(crossAxisAlignment:
/// baseline)`'s placement of it beside a `Ref` text: the row puts every
/// child's baseline on one line, so the widget's top sits its own baseline
/// above the text's.
double _answeredBaseline(WidgetTester tester, Finder finder) =>
    _baselineOfText(tester, 'Ref') - tester.getRect(finder).top;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the drawn button draws the CloudyIcons glyph it is given', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyButton(
          icon: CloudyIcons.chevronLeft,
          semanticLabel: 'Previous page',
          onPressed: () {},
        ),
      ),
    );
    final icon = tester.widget<CloudyIcon>(find.byType(CloudyIcon));
    expect(icon.icon, CloudyIcons.chevronLeft);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a button icon in a baseline row answers a dry baseline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Page'),
              CloudyButton(
                label: 'Previous',
                icon: CloudyIcons.chevronLeft,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final row = tester.renderObject<RenderBox>(find.byType(Row).first);
    expect(
      row.getDryBaseline(
        BoxConstraints.tightFor(
          width: tester.getSize(find.byType(Row).first).width,
        ),
        TextBaseline.alphabetic,
      ),
      isNotNull,
      reason: 'the row walks the button for a dry baseline',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('an icon-only button in a baseline row lays out', (tester) async {
    await tester.pumpWidget(
      _app(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Page'),
              CloudyButton(
                icon: CloudyIcons.plus,
                semanticLabel: 'Add',
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final row = tester.renderObject<RenderBox>(find.byType(Row).first);
    expect(
      row.getDryBaseline(
        BoxConstraints.tightFor(
          width: tester.getSize(find.byType(Row).first).width,
        ),
        TextBaseline.alphabetic,
      ),
      isNotNull,
      reason: 'the row walks the icon-only button for a dry baseline',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  // The baseline each form answers beside text now that `CloudyIcon` answers
  // its box's bottom, as the SDK `Icon` does: the labelled form's content row
  // shares one baseline, so it answers the higher of its label's own and the
  // icon box's bottom; the icon-only form answers the icon box's bottom.
  testWidgets('a labelled icon button answers its content baseline', (
    tester,
  ) async {
    for (final scale in const [1.0, 2.0]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _scaled(
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ref'),
              CloudyButton(
                label: 'Previous',
                icon: CloudyIcons.chevronLeft,
                onPressed: () {},
              ),
            ],
          ),
          scale,
        ),
      );
      expect(tester.takeException(), isNull, reason: '${scale}x');
      final button = find.byType(CloudyButton);
      final expected =
          math.min(
            _baselineOfText(tester, 'Previous'),
            tester.getRect(find.byType(CloudyIcon)).bottom,
          ) -
          tester.getRect(button).top;
      expect(
        _answeredBaseline(tester, button),
        closeTo(expected, 0.01),
        reason:
            '${scale}x: the label or the icon box bottom, whichever sits '
            'higher',
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('an icon-only button answers the icon box bottom', (
    tester,
  ) async {
    for (final scale in const [1.0, 2.0]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _scaled(
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ref'),
              CloudyButton(
                icon: CloudyIcons.plus,
                semanticLabel: 'Add',
                onPressed: () {},
              ),
            ],
          ),
          scale,
        ),
      );
      expect(tester.takeException(), isNull, reason: '${scale}x');
      final button = find.byType(CloudyButton);
      expect(
        _answeredBaseline(tester, button),
        closeTo(
          tester.getRect(find.byType(CloudyIcon)).bottom -
              tester.getRect(button).top,
          0.01,
        ),
        reason: '${scale}x: the icon box bottom',
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
    "iOS with Liquid Glass: the icon-only form sends the glyph's image, its "
    "name on the view's own node",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.chevronLeft]));
      await tester.pumpWidget(
        _app(
          CloudyButton(
            icon: CloudyIcons.chevronLeft,
            semanticLabel: 'Previous page',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final params = native.bar(_control);
      expect(params, containsPair('kind', 'button'));
      expect(params, containsPair('title', null));
      expect(find.semantics.byLabel('Previous page'), findsOne);
      final image = params['icon'];
      expect(image, isA<Uint8List>());
      // A PNG, as UIImage(data:) reads it.
      expect((image! as Uint8List).sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      semantics.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
