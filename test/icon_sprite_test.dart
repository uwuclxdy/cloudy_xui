// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The sprite port: lib/src/icons.dart is exactly the generator's output over
// the sprites it names, every glyph the web sprite ships is present, the
// generator refuses what it cannot carry, and every element draws the
// geometry Chrome draws.
//
// test/fixtures/icons.svg is the installed web sprite's bytes without its
// opening comment (the generated header's sha256 pins which one), so the pin
// runs in CI without the web kit on disk. Re-porting the sprite: drop that
// comment, copy it here, and run the generator over it.
//
// The Chrome table: headless Google Chrome 157.0.8103.78, measured
// 2026-12-02 on the sprite at sha256 e8d2a400..., each element's
// getTotalLength() and getBBox() in viewBox units, rounded to 4 places. The
// 2026-10-08 run (Chrome 154.0.8037.97, sprite d3ec617b...) reads the same
// numbers on every element of the symbols the two sprites share.
// Chrome's circle length is not 2 * pi * r (it reads 39.7991 for r 6.5, the
// same flattening Skia's measure shows below), so a circle's expected length
// is pi times the diameter of its Chrome box.
//
// ignore_for_file: missing_whitespace_between_adjacent_strings
// ignore_for_file: no_adjacent_strings_in_list
// The generator fixtures join markup, where a space between tags is not data,
// and the picked bodies join a command line the generator emits whole.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:cloudy_xui/src/icon.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/generate_icons.dart';

const _contract =
    'viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" '
    'stroke-linecap="round" stroke-linejoin="round"';

String _sprite(String body, {String symbol = 'id="i-t" $_contract'}) =>
    '<svg xmlns="http://www.w3.org/2000/svg" hidden="" aria-hidden="true">'
    '<symbol $symbol>$body</symbol></svg>';

String _generate(String svg) =>
    generateIcons(svg, sourcePath: 'icons.svg', sha: '0' * 64);

String _refusal(String svg) {
  try {
    _generate(svg);
  } on FormatException catch (e) {
    return e.message;
  }
  fail('the generator converted ${jsonEncode(svg)}');
}

/// The four picked glyphs' bodies, in the generator's own spelling: the
/// drawing source, never the rendered geometry.
const _pickedBodies = [
  // i-settings: knobbed sliders whose lower row ends in a short right stub.
  "_Path([_Cmd('M', [2.5, 5.5]), _Cmd('H', [3.25]), _Cmd('M', [8.75, 5.5]), "
      "_Cmd('H', [13.5]), _Cmd('M', [2.5, 10.5]), _Cmd('H', [7.25]), "
      "_Cmd('M', [12.75, 10.5]), _Cmd('H', [13.5])]),",
  '_Circle(6, 5.5, 2),',
  '_Circle(10, 10.5, 2),',
  // i-lock: the rounded shackle over a plain body.
  "_Path([_Cmd('M', [3.5, 7]), _Cmd('h', [9]), _Cmd('v', [6.5]), "
      "_Cmd('h', [-9]), _Cmd('z', [])]),",
  "_Path([_Cmd('M', [4.5, 7]), _Cmd('V', [5]), "
      "_Cmd('a', [3.5, 3.5, 0, 0, 1, 7, 0]), _Cmd('v', [2])]),",
  // i-refresh: Lucide refresh-cw at 0.667.
  "_Path([_Cmd('M', [2, 8]), _Cmd('A', [6, 6, 0, 0, 1, 12, 3.53]), "
      "_Cmd('L', [14, 5.33])]),",
  "_Path([_Cmd('M', [14, 2]), _Cmd('V', [5.33]), _Cmd('H', [10.67])]),",
  "_Path([_Cmd('M', [14, 8]), _Cmd('A', [6, 6, 0, 0, 1, 4, 12.47]), "
      "_Cmd('L', [2, 10.67])]),",
  "_Path([_Cmd('M', [2, 14]), _Cmd('V', [10.67]), _Cmd('H', [5.33])]),",
  // i-undo: Lucide undo-2 at 0.75 with the smaller arrowhead arms.
  "_Path([_Cmd('M', [4.75, 8.5]), _Cmd('L', [2, 5.75]), "
      "_Cmd('l', [2.75, -2.75])]),",
  "_Path([_Cmd('M', [2, 5.75]), _Cmd('h', [7.875]), "
      "_Cmd('a', [4.125, 4.125, 0, 0, 1, 0, 8.25]), _Cmd('H', [6.5])]),",
];

// Skia's path measure flattens a curve to a fixed tolerance in path units,
// which at a 16-unit glyph under-reads an arc by up to 0.2 units (a 6.5
// circle reads 39.80 against 2 * pi * 6.5 = 40.84). Measuring the path
// scaled up 1000x and scaling back holds the error far under the 0.01 the
// pins allow.
const _up = 1000.0;

Path _scaledUp(Path path) => path.transform(
  Float64List.fromList([
    _up, 0, 0, 0, //
    0, _up, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]),
);

/// The tight box of [path], sampled every 0.002 units along each contour
/// (Flutter's getBounds holds an arc's control points, not its ink).
Rect _tightBounds(Path path) {
  var l = double.infinity;
  var t = double.infinity;
  var r = double.negativeInfinity;
  var b = double.negativeInfinity;
  for (final metric in _scaledUp(path).computeMetrics()) {
    for (var d = 0.0; ; d += 0.002 * _up) {
      final at = d > metric.length ? metric.length : d;
      final p = metric.getTangentForOffset(at)!.position / _up;
      l = math.min(l, p.dx);
      t = math.min(t, p.dy);
      r = math.max(r, p.dx);
      b = math.max(b, p.dy);
      if (at == metric.length) break;
    }
  }
  return Rect.fromLTRB(l, t, r, b);
}

double _length(Path path) =>
    _scaledUp(path)
        .computeMetrics()
        .fold<double>(0, (sum, m) => sum + m.length) /
    _up;

void main() {
  group('the generated file', () {
    final generated = File('lib/src/icons.dart').readAsStringSync();
    final fixture = File('test/fixtures/icons.svg').readAsBytesSync();
    final own = File(ownIconsPath).readAsBytesSync();
    // The copyright notice takes the first three lines.
    final header = generated.split('\n').sublist(3);

    test('names the fixture sprite by its sha256', () {
      expect(header[2], '// Input sha256: ${sha256.convert(fixture)}');
    });

    test('equals a fresh run of the generator over both sprites', () {
      const prefix = '// Generated by tool/generate_icons.dart from ';
      expect(header[1], startsWith(prefix));
      final source = header[1].substring(prefix.length, header[1].length - 1);
      expect(
        generateIcons(
          utf8.decode(fixture),
          sourcePath: source,
          sha: sha256.convert(fixture).toString(),
          own: utf8.decode(own),
          ownSha: sha256.convert(own).toString(),
        ),
        generated,
      );
    });
  });

  group('the four picked glyphs', () {
    final out = generateIcons(
      utf8.decode(File('test/fixtures/icons.svg').readAsBytesSync()),
      sourcePath: 'icons.svg',
      sha: '0' * 64,
    );

    test('draw the bodies the web kit installed', () {
      for (final line in _pickedBodies) {
        expect(out, contains(line), reason: line);
      }
    });

    test('name the two Lucide-derived icons in the header', () {
      expect(
        out,
        contains(
          '// Lucide-derived glyphs (ISC licence, notice at '
          'third_party/lucide/LICENSE):\n'
          '// i-refresh (Lucide refresh-cw), i-undo (Lucide undo-2).',
        ),
      );
    });

    test('leave no candidate symbol in the fixture or the generated file', () {
      expect(out, isNot(contains('i-cand')));
      expect(
        File('test/fixtures/icons.svg').readAsStringSync(),
        isNot(contains('i-cand')),
      );
    });
  });

  group('the notice', () {
    test("ships Lucide's ISC licence byte for byte", () {
      expect(
        sha256
            .convert(File('third_party/lucide/LICENSE').readAsBytesSync())
            .toString(),
        'b495047bd93a9b06913511076f504daba17d5bbeb3e0650f3bb53a4220329c57',
      );
    });
  });

  test('every sprite id is a glyph, in sprite order', () {
    expect(_chrome, hasLength(44));
    expect(
      CloudyIcons.values.map((g) => g.id).take(_chrome.length).toList(),
      _chrome.keys.toList(),
    );
    expect(CloudyIcons.chevronDown.id, 'i-chevron-down');
  });

  group('every element draws what Chrome draws', () {
    for (final glyph in CloudyIcons.values.take(_chrome.length)) {
      test(glyph.id, () {
        final paths = cloudyIconPaths(glyph);
        final expected = _chrome[glyph.id]!;
        expect(paths, hasLength(expected.length));
        for (var i = 0; i < paths.length; i++) {
          final (tag, chromeLength, box) = expected[i];
          final length = tag == 'circle' ? math.pi * box.width : chromeLength;
          expect(
            _length(paths[i]),
            closeTo(length, 0.01),
            reason: '${glyph.id} element $i length',
          );
          final bounds = _tightBounds(paths[i]);
          for (final (side, got, want) in [
            ('left', bounds.left, box.left),
            ('top', bounds.top, box.top),
            ('right', bounds.right, box.right),
            ('bottom', bounds.bottom, box.bottom),
          ]) {
            expect(
              got,
              closeTo(want, 0.01),
              reason: '${glyph.id} element $i $side',
            );
          }
        }
      });
    }
  });

  group('the generator', () {
    test('spells out implicit repeats and reads packed arc flags', () {
      final out = _generate(
        _sprite(
          '<path d="M5 6l2 2-2 2"/><path d="M1 1 2 2"/>'
          '<path d="M5 7a3 3 0 016 0"/><circle cx="8" cy="8" r="1"/>',
        ),
      );
      expect(
        out,
        contains(
          "_Path([_Cmd('M', [5, 6]), _Cmd('l', [2, 2]), "
          "_Cmd('l', [-2, 2])]),",
        ),
      );
      expect(out, contains("_Path([_Cmd('M', [1, 1]), _Cmd('L', [2, 2])]),"));
      expect(out, contains("_Cmd('a', [3, 3, 0, 0, 1, 6, 0])"));
      expect(out, contains('_Circle(8, 8, 1),'));
    });

    test('carries the drawing contract it reads', () {
      final out = _generate(_sprite('<path d="M3 8h10"/>'));
      expect(out, contains('const double _viewBox = 16;'));
      expect(out, contains('const double _strokeWidth = 1.5;'));
      expect(out, contains('const StrokeCap _strokeCap = StrokeCap.round;'));
      expect(out, contains('const StrokeJoin _strokeJoin = StrokeJoin.round;'));
    });

    test("refuses a glyph of the package's own that the web set has", () {
      try {
        generateIcons(
          _sprite('<path d="M3 8h10"/>'),
          sourcePath: 'icons.svg',
          sha: '0' * 64,
          own: _sprite('<path d="M4 8h8"/>'),
          ownSha: '0' * 64,
        );
        fail('the generator took i-t twice');
      } on FormatException catch (e) {
        expect(
          e.message,
          'the web sprite has i-t now: take it out of tool/own_icons.svg',
        );
      }
    });

    test('refuses an element it cannot convert, naming it', () {
      expect(
        _refusal(_sprite('<rect x="2" y="2" width="4" height="4"/>')),
        'i-t: unsupported element <rect>; only <path> and <circle> convert',
      );
      expect(
        _refusal(_sprite('<g><path d="M3 8h10"/></g>')),
        'i-t: unsupported element <g>; only <path> and <circle> convert',
      );
    });

    test('refuses a curve command, naming it', () {
      expect(
        _refusal(_sprite('<path d="M2 2C3 3 4 4 5 5"/>')),
        'i-t: path command C does not convert (only M L H V A Z)',
      );
      expect(
        _refusal(_sprite('<path d="M2 2q1 1 2 2"/>')),
        'i-t: path command q does not convert (only M L H V A Z)',
      );
    });

    test('refuses an attribute it cannot carry, naming it', () {
      expect(
        _refusal(_sprite('<path d="M3 8h10" transform="rotate(45)"/>')),
        'i-t: <path> carries the unsupported transform',
      );
      expect(
        _refusal(_sprite('<circle r="1" style="fill:currentColor"/>')),
        'i-t: <circle> carries the unsupported style',
      );
      expect(
        _refusal(
          _sprite(
            '<path d="M3 8h10"/>',
            symbol: 'id="i-t" $_contract transform="scale(2)"',
          ),
        ),
        'i-t carries the unsupported attribute transform',
      );
    });

    test("refuses a symbol off the set's contract, naming it", () {
      const svg =
          '<svg xmlns="http://www.w3.org/2000/svg">'
          '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol>'
          '<symbol id="i-b" viewBox="0 0 16 16" fill="none" '
          'stroke="currentColor" stroke-width="2" stroke-linecap="round" '
          'stroke-linejoin="round"><path d="M3 8h10"/></symbol></svg>';
      expect(
        _refusal(svg),
        'i-b sets stroke-width="2" against the set\'s "1.5"',
      );
      expect(
        _refusal(
          _sprite(
            '<path d="M3 8h10"/>',
            symbol:
                'id="i-t" viewBox="0 0 16 16" fill="none" stroke="red" '
                'stroke-width="1.5" stroke-linecap="round" '
                'stroke-linejoin="round"',
          ),
        ),
        'stroke="red": the glyph takes the ambient colour, stroke currentColor',
      );
    });

    test('names the Lucide-derived symbols the sprite comments mark', () {
      final out = _generate(
        '<svg xmlns="http://www.w3.org/2000/svg">'
        '<!-- i-a derives from Lucide arrow-x; '
        'notice: third_party/lucide/LICENSE -->'
        '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
      );
      expect(
        out,
        contains(
          '// Lucide-derived glyphs (ISC licence, notice at '
          'third_party/lucide/LICENSE):\n// i-a (Lucide arrow-x).',
        ),
      );
    });

    test('lists the marked symbols in sprite order', () {
      // The comments and the ids both sort i-a first; only the sprite's own
      // order answers i-b, so an id-keyed or comment-keyed sort reds here.
      final out = _generate(
        '<svg xmlns="http://www.w3.org/2000/svg">'
        '<!-- i-a derives from Lucide arrow-x; '
        'notice: third_party/lucide/LICENSE -->'
        '<!-- i-b derives from Lucide arrow-y; '
        'notice: third_party/lucide/LICENSE -->'
        '<symbol id="i-b" $_contract><path d="M3 8h10"/></symbol>'
        '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
      );
      expect(
        out,
        contains(
          '// Lucide-derived glyphs (ISC licence, notice at '
          'third_party/lucide/LICENSE):\n'
          '// i-b (Lucide arrow-y), i-a (Lucide arrow-x).',
        ),
      );
    });

    test('adds no Lucide line when the sprite marks none', () {
      expect(
        _generate(_sprite('<path d="M3 8h10"/>')),
        isNot(contains('Lucide')),
      );
    });

    test('refuses a Lucide comment that names no symbol', () {
      for (final id in ['i-b', 'i-q']) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">'
            '<!-- $id derives from Lucide arrow-x; '
            'notice: third_party/lucide/LICENSE -->'
            '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
          ),
          'the Lucide comment names $id, which no <symbol> declares',
        );
      }
    });

    test('refuses a Lucide mark it cannot read', () {
      for (final text in [
        '<!-- i-a derives from Lucide arrow-x -->',
        '<!-- i-9 derives from Lucide -->',
      ]) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">$text'
            '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
          ),
          'unreadable Lucide mark, want "<i-id> derives from Lucide <icon>; '
          'notice: <path>": ${jsonEncode(text)}',
        );
      }
    });

    test('quotes an unreadable mark as one escaped line', () {
      const text =
          '<!-- i-a derived from Lucide arrow-x;\n'
          '     notice: third_party/lucide/LICENSE -->';
      expect(
        _refusal(
          '<svg xmlns="http://www.w3.org/2000/svg">$text'
          '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
        ),
        'unreadable Lucide mark, want "<i-id> derives from Lucide <icon>; '
        'notice: <path>": ${jsonEncode(text)}',
      );
    });

    test('refuses a Lucide comment worded another way, naming it', () {
      for (final text in [
        '<!-- i-refresh derived from Lucide refresh-cw; '
            'notice: third_party/lucide/LICENSE -->',
        '<!-- i-refresh: Lucide refresh-cw x0.667, ISC -->',
      ]) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">$text'
            '<symbol id="i-refresh" $_contract>'
            '<path d="M3 8h10"/></symbol></svg>',
          ),
          'unreadable Lucide mark, want "<i-id> derives from Lucide <icon>; '
          'notice: <path>": ${jsonEncode(text)}',
        );
      }
    });

    test('refuses a Lucide mark in another case, naming it', () {
      for (final text in [
        '<!-- i-a derives from lucide arrow-x; '
            'notice: third_party/lucide/LICENSE -->',
        '<!-- I-A DERIVES FROM LUCIDE ARROW-X; '
            'NOTICE: THIRD_PARTY/LUCIDE/LICENSE -->',
      ]) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">$text'
            '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
          ),
          'unreadable Lucide mark, want "<i-id> derives from Lucide <icon>; '
          'notice: <path>": ${jsonEncode(text)}',
        );
      }
    });

    test('refuses two Lucide comments on one symbol', () {
      for (final id in ['i-a', 'i-c']) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">'
            '<!-- $id derives from Lucide arrow-x; '
            'notice: third_party/lucide/LICENSE -->'
            '<!-- $id derives from Lucide arrow-y; '
            'notice: third_party/lucide/LICENSE -->'
            '<symbol id="$id" $_contract><path d="M3 8h10"/></symbol></svg>',
          ),
          '$id carries two Lucide comments',
        );
      }
    });

    test('refuses a Lucide mark naming another notice', () {
      for (final at in ['third_party/other', 'third_party/x']) {
        expect(
          _refusal(
            '<svg xmlns="http://www.w3.org/2000/svg">'
            '<!-- i-a derives from Lucide arrow-x; notice: $at -->'
            '<symbol id="i-a" $_contract><path d="M3 8h10"/></symbol></svg>',
          ),
          'the Lucide mark names "$at"; the package ships '
          'third_party/lucide/LICENSE',
        );
      }
    });
  });
}

const _chrome = <String, List<(String, double, Rect)>>{
  'i-minus': [('path', 10, Rect.fromLTRB(3, 8, 13, 8))],
  'i-plus': [('path', 20, Rect.fromLTRB(3, 3, 13, 13))],
  'i-check': [('path', 15.7705, Rect.fromLTRB(2.75, 4, 13.25, 12))],
  'i-x': [('path', 22.6274, Rect.fromLTRB(4, 4, 12, 12))],
  'i-chevron-down': [('path', 14.1421, Rect.fromLTRB(3, 5.5, 13, 10.5))],
  'i-chevron-up': [('path', 14.1421, Rect.fromLTRB(3, 5.5, 13, 10.5))],
  'i-chevron-right': [('path', 14.1421, Rect.fromLTRB(5.5, 3, 10.5, 13))],
  'i-chevron-left': [('path', 14.1421, Rect.fromLTRB(5.5, 3, 10.5, 13))],
  'i-arrow-right': [('path', 21.3137, Rect.fromLTRB(3, 4, 13, 12))],
  'i-arrow-left': [('path', 21.3137, Rect.fromLTRB(3, 4, 13, 12))],
  'i-arrow-up': [('path', 21.3137, Rect.fromLTRB(4, 3, 12, 13))],
  'i-arrow-down': [('path', 21.3137, Rect.fromLTRB(4, 3, 12, 13))],
  'i-search': [
    ('circle', 29.0839, Rect.fromLTRB(2, 2, 11.5, 11.5)),
    ('path', 4.9497, Rect.fromLTRB(10.5, 10.5, 14, 14)),
  ],
  'i-settings': [
    ('path', 11, Rect.fromLTRB(2.5, 5.5, 13.5, 10.5)),
    ('circle', 11.3137, Rect.fromLTRB(4, 3.5, 8, 7.5)),
    ('circle', 11.3137, Rect.fromLTRB(8, 8.5, 12, 12.5)),
  ],
  'i-bell': [
    ('path', 31.9971, Rect.fromLTRB(3, 4, 13, 12.5)),
    ('path', 4.7131, Rect.fromLTRB(6.5, 12.5, 9.5, 14)),
  ],
  'i-user': [
    ('circle', 15.3073, Rect.fromLTRB(5.5, 2.75, 10.5, 7.75)),
    ('path', 14.9247, Rect.fromLTRB(3.25, 9, 12.75, 13.75)),
  ],
  'i-lock': [
    ('path', 31, Rect.fromLTRB(3.5, 7, 12.5, 13.5)),
    ('path', 14.9971, Rect.fromLTRB(4.5, 1.5, 11.5, 7)),
  ],
  'i-menu': [('path', 33, Rect.fromLTRB(2.5, 4.5, 13.5, 11.5))],
  'i-grid': [('path', 64, Rect.fromLTRB(2, 2, 14, 14))],
  'i-chart': [('path', 20.0542, Rect.fromLTRB(2, 3, 14, 13))],
  'i-sun': [
    ('circle', 18.3688, Rect.fromLTRB(5, 5, 11, 11)),
    ('path', 11.9397, Rect.fromLTRB(2, 2, 14, 14)),
  ],
  'i-moon': [('path', 41.6543, Rect.fromLTRB(2.0623, 2, 14, 13.9377))],
  // Chrome 159.0.8154.107, sprite ee89efd2.
  'i-home': [('path', 38.5782, Rect.fromLTRB(1.9, 2.2, 14.1, 13.7))],
  'i-columns': [('path', 52.0681, Rect.fromLTRB(2, 2.75, 14, 13.25))],
  'i-folder': [('path', 41, Rect.fromLTRB(2, 3.5, 14, 12.5))],
  'i-file': [
    ('path', 36.5355, Rect.fromLTRB(4, 2.5, 12, 13.5)),
    ('path', 5, Rect.fromLTRB(9.5, 2.5, 12, 5)),
  ],
  'i-code': [('path', 18.4391, Rect.fromLTRB(2.5, 4.5, 13.5, 11.5))],
  'i-terminal': [('path', 14.3995, Rect.fromLTRB(3, 4.5, 13, 12))],
  'i-console': [
    ('path', 44, Rect.fromLTRB(2.5, 2.5, 13.5, 13.5)),
    ('path', 5.6569, Rect.fromLTRB(5, 6, 7, 10)),
    ('path', 2.5, Rect.fromLTRB(8.5, 10, 11, 10)),
  ],
  'i-copy': [
    ('path', 32, Rect.fromLTRB(5.5, 5.5, 13.5, 13.5)),
    ('path', 22, Rect.fromLTRB(2.5, 2.5, 10.5, 10.5)),
  ],
  'i-trash': [
    ('path', 10, Rect.fromLTRB(3, 4.5, 13, 4.5)),
    ('path', 8, Rect.fromLTRB(6, 2.5, 10, 4.5)),
    ('path', 25, Rect.fromLTRB(4.5, 4.5, 11.5, 13.5)),
  ],
  'i-edit': [
    ('path', 29.4558, Rect.fromLTRB(3.5, 2.5, 13.5, 12.5)),
    ('path', 2.8284, Rect.fromLTRB(9.5, 4.5, 11.5, 6.5)),
  ],
  'i-filter': [('path', 36.6604, Rect.fromLTRB(2.5, 3.5, 13.5, 14))],
  'i-sort': [('path', 19.5, Rect.fromLTRB(3, 4, 13, 12))],
  'i-more': [
    ('circle', 5.6569, Rect.fromLTRB(7, 2.5, 9, 4.5)),
    ('circle', 5.6569, Rect.fromLTRB(7, 7, 9, 9)),
    ('circle', 5.6569, Rect.fromLTRB(7, 11.5, 9, 13.5)),
  ],
  'i-refresh': [
    ('path', 16.492, Rect.fromLTRB(2, 2.0021, 14, 8)),
    ('path', 6.66, Rect.fromLTRB(10.67, 2, 14, 5.33)),
    ('path', 16.492, Rect.fromLTRB(2, 8, 14, 13.9979)),
    ('path', 6.66, Rect.fromLTRB(2, 10.67, 5.33, 14)),
  ],
  'i-undo': [
    ('path', 7.7782, Rect.fromLTRB(2, 3, 4.75, 8.5)),
    ('path', 24.2109, Rect.fromLTRB(2, 5.75, 14, 14)),
  ],
  'i-external': [
    ('path', 31, Rect.fromLTRB(2.5, 2.5, 13.5, 13.5)),
    ('path', 8, Rect.fromLTRB(9.5, 2.5, 13.5, 6.5)),
    ('path', 8.4853, Rect.fromLTRB(7.5, 2.5, 13.5, 8.5)),
  ],
  'i-download': [
    ('path', 8, Rect.fromLTRB(8, 2.5, 8, 10.5)),
    ('path', 9.8995, Rect.fromLTRB(4.5, 7.5, 11.5, 11)),
    ('path', 11, Rect.fromLTRB(2.5, 13.5, 13.5, 13.5)),
  ],
  'i-upload': [
    ('path', 8, Rect.fromLTRB(8, 3, 8, 11)),
    ('path', 9.8995, Rect.fromLTRB(4.5, 3, 11.5, 6.5)),
    ('path', 11, Rect.fromLTRB(2.5, 13.5, 13.5, 13.5)),
  ],
  'i-info': [
    ('circle', 39.7991, Rect.fromLTRB(1.5, 1.5, 14.5, 14.5)),
    ('path', 3.5, Rect.fromLTRB(8, 7.5, 8, 11)),
    ('path', 0.01, Rect.fromLTRB(8, 5, 8.01, 5)),
  ],
  'i-warning': [
    ('path', 37.0599, Rect.fromLTRB(2, 2.5, 14, 13.5)),
    ('path', 3, Rect.fromLTRB(8, 6.5, 8, 9.5)),
    ('path', 0.01, Rect.fromLTRB(8, 11.5, 8.01, 11.5)),
  ],
  'i-error': [
    ('circle', 39.7991, Rect.fromLTRB(1.5, 1.5, 14.5, 14.5)),
    ('path', 3.5, Rect.fromLTRB(8, 5, 8, 8.5)),
    ('path', 0.01, Rect.fromLTRB(8, 10.75, 8.01, 10.75)),
  ],
  'i-success': [
    ('circle', 39.7991, Rect.fromLTRB(1.5, 1.5, 14.5, 14.5)),
    ('path', 8.4853, Rect.fromLTRB(5, 6, 11, 10)),
  ],
};
