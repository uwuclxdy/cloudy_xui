// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The web's banner folds into the callout: its actions, dismiss control,
// status icon and full-bleed form move onto `.callout`, and the bare callout
// is neutral (`--surface-1`, its icon `--text-3`).
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {double width = 480}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(
    child: SizedBox(width: width, child: child),
  ),
);

BoxDecoration _calloutBox(WidgetTester tester) =>
    tester
            .widget<Container>(find.byKey(const ValueKey('cloudyCalloutBody')))
            .decoration!
        as BoxDecoration;

/// Every `lib/` source file's text, keyed by path.
Map<String, String> _libSources() => {
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
};

/// The paths in [sources] naming any of [names] as a whole word.
List<String> _naming(Map<String, String> sources, List<String> names) {
  final pattern = RegExp('\\b(${names.join('|')})\\b');
  return [
    for (final e in sources.entries)
      if (pattern.hasMatch(e.value)) e.key,
  ];
}

void main() {
  group('the bare callout is neutral', () {
    test('the variants are neutral and the three statuses', () {
      expect(CloudyCalloutVariant.values.map((v) => v.name), [
        'neutral',
        'success',
        'warning',
        'danger',
      ]);
    });

    testWidgets('the default paints surface1 and a text3 icon', (tester) async {
      await tester.pumpWidget(
        _app(const CloudyCallout(title: 'Heads up', body: 'Body.')),
      );
      expect(_calloutBox(tester).color, cloudyMocha.surface1);
      final icon = tester.widget<IconTheme>(
        find
            .ancestor(
              of: find.byType(CloudyIcon),
              matching: find.byType(IconTheme),
            )
            .first,
      );
      expect(icon.data.color, cloudyMocha.text3);
    });
  });

  group('the callout carries what the banner did', () {
    testWidgets('its actions render beside the text', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyCallout(
            title: 'Update ready',
            body: 'Restart to apply it.',
            actions: [CloudyButton(label: 'Restart', onPressed: () {})],
          ),
        ),
      );
      expect(find.text('Restart'), findsOneWidget);
    });

    testWidgets('its dismiss control is named and runs after the exit', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var dismissed = 0;
      await tester.pumpWidget(
        _app(
          CloudyCallout(
            title: 'Saved',
            body: 'Your changes are live.',
            onDismiss: () => dismissed++,
            dismissLabel: 'Dismiss notice',
          ),
        ),
      );
      final close = find.bySemanticsLabel('Dismiss notice');
      expect(close, findsOneWidget);
      await tester.tap(close);
      await tester.pump();
      expect(dismissed, 0, reason: 'onDismiss waits for the exit to play');
      await tester.pumpAndSettle();
      expect(dismissed, 1);
      semantics.dispose();
    });

    testWidgets('an icon replaces the status glyph', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCallout(
            title: 'Deploying',
            body: 'Two of five steps done.',
            icon: SizedBox(key: ValueKey('custom-icon'), width: 16, height: 16),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('custom-icon')), findsOneWidget);
      expect(find.byType(CloudyIcon), findsNothing);
    });

    testWidgets('the bleed form spans its parent with square corners', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyCallout(
            title: 'Maintenance',
            body: 'Tonight from 22:00.',
            bleed: true,
          ),
          width: 700,
        ),
      );
      final body = find.byKey(const ValueKey('cloudyCalloutBody'));
      expect(tester.getSize(body).width, 700);
      expect(_calloutBox(tester).borderRadius, BorderRadius.zero);
    });
  });

  group('no retired web name keeps a counterpart', () {
    test('the scan flags a whole-word name and passes a longer one', () {
      expect(
        _naming(
          {
            'a.dart': 'CloudyBanner(text: x)',
            'b.dart': 'CloudyBannerless()',
            'c.dart': 'CloudyRadii.r3',
          },
          ['CloudyBanner', 'r3'],
        ),
        ['a.dart', 'c.dart'],
      );
    });

    test('lib names no banner', () {
      final sources = _libSources();
      expect(sources, isNotEmpty);
      expect(
        _naming(sources, ['CloudyBanner', 'CloudyBannerVariant']),
        isEmpty,
      );
    });
  });
}
