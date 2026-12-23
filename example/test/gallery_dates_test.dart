// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One date format across the gallery: a month's short name and an unpadded
// day ("Dec 1"), never a full month name, a zero-padded day or the day first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _months =
    'Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|'
    'January|February|March|April|June|July|August|September|October|'
    'November|December';

/// A day and a month in either order, the month spelled any way.
final _date = RegExp('\\b(?:\\d{1,2} (?:$_months)|(?:$_months) \\d{1,2})\\b');

/// The one format.
final _short = RegExp(
  r'^(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) [1-9]\d?$',
);

List<String> _offFormat(String source) => [
  for (final m in _date.allMatches(source))
    if (!_short.hasMatch(m.group(0)!)) m.group(0)!,
];

void main() {
  test('the scan flags every other date format and passes the one', () {
    expect(_offFormat("'Resets on Dec 1.' 'Nov 10' 'Oct 30'"), isEmpty);
    expect(_offFormat("'on 1 December' 'Nov 05' 'December 1' '12 Oct'"), [
      '1 December',
      'Nov 05',
      'December 1',
      '12 Oct',
    ]);
  });

  test('every date a gallery source writes is in the one format', () {
    final off = <String>[
      for (final f in Directory('lib').listSync())
        if (f is File && RegExp(r'gallery\w*\.dart$').hasMatch(f.path))
          for (final date in _offFormat(f.readAsStringSync()))
            '${f.path}: $date',
    ];
    expect(off, isEmpty);
  });
}
