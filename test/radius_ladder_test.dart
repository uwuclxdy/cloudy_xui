// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The package's own corners, hand-kept in lib/src/foundations.dart: a block's
// 20, what lies inside it 14, a docked card's 24 and a pill's 999. The glass
// tint, a colour, is the web's 0.78.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The paths in [sources] naming any of [names] as a whole word.
List<String> _naming(Map<String, String> sources, List<String> names) {
  final pattern = RegExp('\\b(${names.join('|')})\\b');
  return [
    for (final e in sources.entries)
      if (pattern.hasMatch(e.value)) e.key,
  ];
}

void main() {
  group('no retired radius keeps a counterpart', () {
    test('the scan flags a whole-word name and passes a longer one', () {
      expect(
        _naming(
          {'a.dart': 'CloudyRadii.r3', 'b.dart': 'CloudyRadii.r30'},
          ['r3'],
        ),
        ['a.dart'],
      );
    });

    test('lib names no r3, allR3 or r4', () {
      final sources = {
        for (final f in Directory('lib').listSync(recursive: true))
          if (f is File && f.path.endsWith('.dart'))
            f.path: f.readAsStringSync(),
      };
      expect(sources, isNotEmpty);
      expect(_naming(sources, ['r3', 'allR3', 'r4']), isEmpty);
    });
  });

  group('the block corner', () {
    for (final brightness in Brightness.values) {
      test('dialog and bottom sheet themes take block, ${brightness.name}', () {
        final theme = buildCloudyTheme(brightness: brightness);
        expect(
          theme.dialogTheme.shape,
          const RoundedRectangleBorder(borderRadius: CloudyRadii.allBlock),
        );
        expect(
          theme.bottomSheetTheme.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(CloudyRadii.block),
            ),
          ),
        );
      });
    }
  });

  test('the glass tint is the web 0.78 in both themes', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      expect(p.glassTint.a, closeTo(0.78, 0.5 / 255));
    }
  });
}
