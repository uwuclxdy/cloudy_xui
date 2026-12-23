// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// third_party/NOTICES is the file pubspec.yaml lists under `flutter:
// licenses:`, because Flutter appends a listed file raw to an app's bundled
// NOTICES (flutter_tools/lib/src/license_collector.dart) and the licence page
// reads each block's first paragraph as the package names
// (flutter/lib/src/services/binding.dart, _parseLicenses). Each block opens
// with the package name, so an app's licence page shows the three notices
// under cloudy_xui rather than under "ISC License" or a font's copyright line.
// A block's text is its source with line-final spaces and tabs removed; the
// sources keep their bytes, so the comparison trims each source line.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _sources = [
  'third_party/lucide/LICENSE',
  'fonts/OFL-Onest.txt',
  'fonts/OFL-JetBrainsMono.txt',
];

final _lineFinalWhitespace = RegExp(r'[ \t]+$');

String _blockText(String source) =>
    File(source)
        .readAsStringSync()
        .split('\n')
        .map((line) => line.replaceFirst(_lineFinalWhitespace, ''))
        .join('\n');

void main() {
  test('third_party/NOTICES composes the three notices under cloudy_xui, '
      'line-final spaces and tabs removed', () {
    final blocks = [
      for (final source in _sources) 'cloudy_xui\n\n${_blockText(source)}',
    ];
    expect(
      File('third_party/NOTICES').readAsStringSync(),
      blocks.join('\n${'-' * 80}\n'),
    );
  });
}
