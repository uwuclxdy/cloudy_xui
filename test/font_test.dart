// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Font wiring pins. A consumer gets the two brand typefaces with no setup of
// its own: every style the package emits resolves the family as
// `packages/cloudy_xui/<name>` (Flutter's package-font key), so the app bundle
// finds the asset without the consumer declaring the family again.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CloudyType carries the package-prefixed family names', () {
    expect(CloudyType.sansFamily, 'packages/cloudy_xui/Onest');
    expect(CloudyType.monoFamily, 'packages/cloudy_xui/JetBrainsMono');
  });

  test('every CloudyType style resolves to its packaged family', () {
    const sans = <TextStyle>[
      CloudyType.title,
      CloudyType.name,
      CloudyType.reading,
      CloudyType.row,
      CloudyType.note,
      CloudyType.word,
      CloudyType.group,
      CloudyType.figure,
      CloudyType.chapter,
      CloudyType.strong,
    ];
    const mono = <TextStyle>[
      CloudyType.digits,
      CloudyType.codeLines,
      CloudyType.cell,
      CloudyType.codeWord,
    ];
    for (final style in sans) {
      expect(
        style.fontFamily,
        'packages/cloudy_xui/Onest',
        reason: 'fontSize ${style.fontSize} must resolve the packaged sans',
      );
    }
    for (final style in mono) {
      expect(
        style.fontFamily,
        'packages/cloudy_xui/JetBrainsMono',
        reason: 'fontSize ${style.fontSize} must resolve the packaged mono',
      );
    }
  });

  test('the theme text theme resolves to the packaged family', () {
    final dark = buildCloudyTheme();
    final light = buildCloudyTheme(brightness: Brightness.light);
    expect(dark.textTheme.bodyMedium!.fontFamily, 'packages/cloudy_xui/Onest');
    expect(light.textTheme.bodyMedium!.fontFamily, 'packages/cloudy_xui/Onest');
    expect(dark.textTheme.bodySmall!.fontFamily, 'packages/cloudy_xui/Onest');
    expect(light.textTheme.bodySmall!.fontFamily, 'packages/cloudy_xui/Onest');
    expect(dark.textTheme.labelLarge!.fontFamily, 'packages/cloudy_xui/Onest');
    expect(light.textTheme.labelLarge!.fontFamily, 'packages/cloudy_xui/Onest');
  });

  testWidgets('the font manifest declares both bundled families', (
    tester,
  ) async {
    // In the package's own test bundle its fonts are declared under their
    // plain family names (the packages/<pkg>/ namespace only appears when the
    // package is consumed); the styles resolve the packaged name, and the
    // golden harness registers the fonts under that packaged name so platform
    // goldens paint real glyphs.
    final manifest = await tester.runAsync(
      () => rootBundle.loadString('FontManifest.json'),
    );
    expect(manifest, contains('"family":"Onest"'));
    expect(manifest, contains('"family":"JetBrainsMono"'));
    expect(manifest, contains('fonts/Onest-wght.ttf'));
    expect(manifest, contains('fonts/JetBrainsMono-wght.ttf'));
  });
}
