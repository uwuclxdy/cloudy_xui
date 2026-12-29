// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Generates lib/src/tokens.dart from the web kit's tokens.css and the
// `--cursor-*` tokens of its cursor-v1.css, the comet and halo trail the port
// draws.
//
// Usage: fvm dart run tool/generate_tokens.dart <path-to-tokens.css> <path-to-cursor-v1.css>
//
// Colours are all it reads. The package's sizes, type and motion are hand-kept
// in lib/src/foundations.dart, which the output exports beside the palettes.
//
// The output carries a generated-file header naming this generator and each
// input's sha256. A web token change re-ports by re-running this script; never
// hand-edit lib/src/tokens.dart. oklch values are converted to sRGB here the
// way the browser paints them on an sRGB canvas: per-channel clip after the
// OKLab -> linear sRGB matrices (the route tools/contrast.mjs also takes).
// The test suite pins the results against a headless Chrome canvas readback.
// A CSS color-mix() reads the declared value instead, before the round and
// the clip, so every token's declared channels ride along in a table both
// const palettes carry as `declared`, which the emitted mixes read (see
// [DeclaredChannels]).
//
// ignore_for_file: cascade_invocations, lines_longer_than_80_chars, unnecessary_type_name_in_constructor, avoid_positional_boolean_parameters
// A code emitter builds its output as a run of `writeln` calls and long
// interpolated strings, and its small data classes take positional fields;
// those stylistic lints do not fit that structure.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

/// Every colour custom property of tokens.css the emitter reads. A colour
/// property on neither this set nor [_skip] fails the run (see [_discover]),
/// and so does a name here that the emitter did not read (see [_staleRows]).
final _landed = <String>{
  'well',
  'bg',
  'surface-1',
  'surface-2',
  'surface-3',
  'line',
  'line-soft',
  'text',
  'text-2',
  'text-3',
  'text-4',
  'text-placeholder',
  'text-disabled',
  'sky-peak',
  'sky-mid',
  'band-accent',
  'accent',
  'accent-hover',
  'accent-press',
  'accent-text',
  'accent-quiet',
  'accent-line',
  'accent-glow',
  'on-accent',
  'focus-ring',
  'eye',
  'ink-on-eye',
  'ink',
  'cel',
  'accent-2',
  'success',
  'warning',
  'danger',
  'danger-text',
  'on-danger',
  'success-quiet',
  'warning-quiet',
  'danger-quiet',
  'chart-series-1',
  'chart-series-2',
  'chart-series-3',
  'chart-series-4',
  'backdrop',
  'contact-1',
  'contact-2',
  'elev-float',
  'lit-1',
  'lit-2',
  'card-line',
  'brand-ring',
  'glass-bar-tint',
  'glass-tint',
  'glass-ground',
  'glass-text-2',
  'glass-dim',
  'glass-danger',
  'glass-danger-text',
  'glass-disabled',
  'glass-edge',
  'glass-series-1',
  'glass-series-2',
  'glass-accent-text',
  'glass-accent',
  for (final f in _catFields) 'cat-$f',
};

/// Colour custom properties the package drops on purpose, each with its reason.
/// A row whose token the web declares no colour for fails the run (see
/// [_staleRows]): it would hide that token if the web brought it back.
const _skip = <String, String>{
  'accent-label': 'CloudyMix.accentLabel computes it from the accent, the text and the glass ground',
  'scrollbar-thumb': 'the system draws the scrollbar',
  'elev-1':
      'composed of lit-1 + contact-1; the lit edge stays a separate Border',
  'cel-rest': _celSkip,
  'cel-hover': _celSkip,
  'cel-press': _celSkip,
  'cel-card': _celSkip,
  'cel-card-hover': _celSkip,
  'cel-cloud': _celSkip,
  'ground': _skySkip,
  'sky-high': _skySkip,
  'sky-low': _skySkip,
  'sky-glow': _skySkip,
  'sky-foot': _skySkip,
  'sky-lights': _skySkip,
  'cloud': _skySkip,
  'cloud-blush': _skySkip,
  'cloud-rim': _skySkip,
  'cloud-paper': _skySkip,
  'cloud-paper-blush': _skySkip,
  'cloud-pen': _skySkip,
  'cloud-lit': 'the package has no boot intro',
  'card-glass': _cardGlassSkip,
  'card-glass-hover': _cardGlassSkip,
  'card-frost': _cardGlassSkip,
  'card-frost-hover': _cardGlassSkip,
  'row-soft': 'no package widget reads it',
  'fur': 'no package widget reads it',
  'tint-ground':
      "the package's page is flat, so a tint off glass lies on whatever is "
      'under it: tintGround stays clear there',
};

const _celSkip =
    'its colours land as cel and cardLine; how far a hard shadow lies and how '
    "wide an outline is are the package's own";
const _skySkip = "CloudySky does not draw the web's banded sky or its clouds";
const _cardGlassSkip = "the package's cards are opaque";

/// [path]'s file name alone, so a generated header carries no directory.
String _fileName(String path) {
  final slash = path.lastIndexOf(RegExp(r'[/\\]'));
  return slash < 0 ? path : path.substring(slash + 1);
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run tool/generate_tokens.dart <tokens.css> <cursor-v1.css>',
    );
    exitCode = 64;
    return;
  }
  final cssPath = args[0];
  final cursorPath = args[1];
  final bytes = File(cssPath).readAsBytesSync();
  final sha = sha256.convert(bytes).toString();
  final cursorBytes = File(cursorPath).readAsBytesSync();
  final cursorSha = sha256.convert(cursorBytes).toString();
  final cursorBlocks = _parseBlocks(_stripComments(utf8.decode(cursorBytes)));
  final cursorDark = cursorBlocks[_root] ?? const {};
  final cursorLight = cursorBlocks[_light] ?? const {};
  if (cursorDark.isEmpty || cursorLight.isEmpty) {
    stderr.writeln(
      'missing :root or [data-theme="light"] block in $cursorPath',
    );
    exitCode = 65;
    return;
  }
  final missingCursor = [
    for (final name in _cursorTokens)
      if (!cursorDark.containsKey(name)) '  --$name',
  ];
  if (missingCursor.isNotEmpty) {
    stderr.writeln('$cursorPath :root lacks the cursor tokens the port reads:');
    missingCursor.forEach(stderr.writeln);
    stderr.writeln(
      "the port draws v1's comet and halo, which the web's cursor-v1.css "
      'declares',
    );
    exitCode = 65;
    return;
  }
  final unknownCursor = _discover(cursorBlocks, _cursorTokens);
  if (unknownCursor.isNotEmpty) {
    stderr.writeln(
      '$cursorPath colour custom properties neither landed nor skipped:',
    );
    for (final u in unknownCursor) {
      stderr.writeln('  --$u');
    }
    exitCode = 66;
    return;
  }
  final blocks = _parseBlocks(_stripComments(utf8.decode(bytes)));
  final darkDecls = blocks[_root] ?? const {};
  final lightDecls = blocks[_light] ?? const {};
  if (darkDecls.isEmpty || lightDecls.isEmpty) {
    stderr.writeln('missing :root or [data-theme="light"] block');
    exitCode = 65;
    return;
  }
  final unknown = _discover(blocks, _landed);
  if (unknown.isNotEmpty) {
    stderr.writeln('colour custom properties neither landed nor skipped:');
    for (final u in unknown) {
      stderr.writeln('  --$u');
    }
    exitCode = 66;
    return;
  }
  String out;
  try {
    out = emit(
      darkDecls,
      lightDecls,
      cssPath,
      sha,
      cursorDark: cursorDark,
      cursorLight: cursorLight,
      cursorPath: cursorPath,
      cursorSha: cursorSha,
    );
  } on _MissingToken catch (e) {
    stderr.writeln('$cssPath :root declares no --${e.name}');
    exitCode = 65;
    return;
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 67;
    return;
  }
  final stale = _staleRows(darkDecls, lightDecls);
  if (stale.isNotEmpty) {
    stderr.writeln('tool/generate_tokens.dart rows that no longer hold:');
    for (final s in stale) {
      stderr.writeln('  --$s');
    }
    exitCode = 66;
    return;
  }
  File('lib/src/tokens.dart').writeAsStringSync(out);
  // Format the emitted file so re-running is idempotent and the gate's
  // `dart format --set-exit-if-changed` stays green.
  Process.runSync(Platform.resolvedExecutable, [
    'format',
    'lib/src/tokens.dart',
  ]);
  stdout.writeln('wrote lib/src/tokens.dart (sha256 $sha)');
}

/// The cursor tokens [emitCursor] reads, each declared in `:root`, which the
/// light block may override.
const _cursorTokens = [
  'cursor-comet',
  'cursor-halo-ink',
  'cursor-halo-peak',
  'cursor-halo-blend',
];

/// A token the emitter reads that tokens.css does not declare in `:root`, the
/// block every light read falls back to.
class _MissingToken implements Exception {
  _MissingToken(this.name);
  final String name;
}

/// Every token [emit] read, which it starts empty (see [_staleRows]).
final _read = <String>{};

/// [name]'s declared value in [decls], refusing with [_MissingToken] when the
/// web dropped it.
String _need(Map<String, String> decls, String name) {
  _read.add(name);
  return decls[name] ?? (throw _MissingToken(name));
}

String _stripComments(String css) =>
    css.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');

/// The selectors of the two blocks the emitter reads a theme from.
const _root = ':root';
const _light = '[data-theme="light"]';

/// The custom properties [css] declares, by the selectors they sit under,
/// outermost first (`@media print :root`). The css carries three `:root` and
/// three `[data-theme="light"]` blocks (the main theme, the categorical ramp,
/// the language hues), which merge in order.
Map<String, Map<String, String>> _parseBlocks(String css) {
  final blocks = <String, Map<String, String>>{};
  final path = <String>[];
  var start = 0;
  void take(int end) =>
      (blocks[path.join(' ')] ??= {}).addAll(_decls(css.substring(start, end)));
  // A brace inside a string opens nothing.
  final braces = RegExp('''"[^"]*"|'[^']*'|[{}]''');
  for (final m in braces.allMatches(css)) {
    if (m[0] == '{') {
      final selector = css.lastIndexOf(';', m.start) + 1;
      if (selector > start) {
        take(selector);
        start = selector;
      }
      path.add(
        css.substring(start, m.start).trim().replaceAll(RegExp(r'\s+'), ' '),
      );
      start = m.end;
    } else if (m[0] == '}') {
      take(m.start);
      if (path.isNotEmpty) path.removeLast();
      start = m.end;
    }
  }
  take(css.length);
  return blocks;
}

/// Parses `--name: value;` declarations from a block (values may span lines,
/// and the last one may leave its semicolon out).
Map<String, String> _decls(String block) {
  final out = <String, String>{};
  for (final m in RegExp(
    r'--([\w-]+)\s*:\s*([^;]+)(?:;|$)',
  ).allMatches(block)) {
    out[m.group(1)!] = m.group(2)!.trim();
  }
  return out;
}

/// Every way CSS Color 4 and 5 write a colour: a hex, a function, a named or a
/// system colour.
final _colourRe = RegExp(
  r'#[0-9a-f]{3,8}(?![\w-])|(?<![\w-])(?:'
  '(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch|color|color-mix|light-dark|'
  r'contrast-color|device-cmyk)\(|'
  '(?:${'transparent currentcolor '
      'aliceblue antiquewhite aqua aquamarine azure beige bisque black '
      'blanchedalmond blue blueviolet brown burlywood cadetblue chartreuse '
      'chocolate coral cornflowerblue cornsilk crimson cyan darkblue darkcyan '
      'darkgoldenrod darkgray darkgreen darkgrey darkkhaki darkmagenta '
      'darkolivegreen darkorange darkorchid darkred darksalmon darkseagreen '
      'darkslateblue darkslategray darkslategrey darkturquoise darkviolet '
      'deeppink deepskyblue dimgray dimgrey dodgerblue firebrick floralwhite '
      'forestgreen fuchsia gainsboro ghostwhite gold goldenrod gray green '
      'greenyellow grey honeydew hotpink indianred indigo ivory khaki lavender '
      'lavenderblush lawngreen lemonchiffon lightblue lightcoral lightcyan '
      'lightgoldenrodyellow lightgray lightgreen lightgrey lightpink '
      'lightsalmon lightseagreen lightskyblue lightslategray lightslategrey '
      'lightsteelblue lightyellow lime limegreen linen magenta maroon '
      'mediumaquamarine mediumblue mediumorchid mediumpurple mediumseagreen '
      'mediumslateblue mediumspringgreen mediumturquoise mediumvioletred '
      'midnightblue mintcream mistyrose moccasin navajowhite navy oldlace olive '
      'olivedrab orange orangered orchid palegoldenrod palegreen paleturquoise '
      'palevioletred papayawhip peachpuff peru pink plum powderblue purple '
      'rebeccapurple red rosybrown royalblue saddlebrown salmon sandybrown '
      'seagreen seashell sienna silver skyblue slateblue slategray slategrey '
      'snow springgreen steelblue tan teal thistle tomato turquoise violet '
      'wheat white whitesmoke yellow yellowgreen '
      'accentcolor accentcolortext activetext buttonborder buttonface '
      'buttontext canvas canvastext field fieldtext graytext highlight '
      'highlighttext linktext mark marktext selecteditem selecteditemtext '
      'visitedtext'.replaceAll(' ', '|')})(?![\\w-]))',
  caseSensitive: false,
);

/// The names in [theme] whose value is or holds a colour, written out or
/// through any chain of `var()`: a scalar, a shadow, a gradient, a mix. A
/// `var()` of a token [theme] does not declare counts, since nothing here says
/// it is not one.
Set<String> _colourNames(Map<String, String> theme) {
  final known = <String, bool>{};
  bool holds(String name) {
    final had = known[name];
    if (had != null) return had;
    final value = theme[name];
    if (value == null) return true;
    known[name] = false; // ends a cycle
    final bare = value.replaceAll(
      RegExp(r'''"[^"]*"|'[^']*'|url\([^)]*\)'''),
      '',
    );
    final ref = RegExp(r'var\(\s*--([\w-]+)');
    return known[name] =
        _colourRe.hasMatch(bare.replaceAll(ref, '')) ||
        ref.allMatches(bare).any((m) => holds(m.group(1)!));
  }

  return theme.keys.where(holds).toSet();
}

/// Every colour custom property of [blocks] that is on neither [landed] nor
/// [_skip], so a new web token fails loudly instead of silently not porting. A
/// landed one declared outside the two blocks the emitter reads is listed with
/// where it sits.
List<String> _discover(
  Map<String, Map<String, String>> blocks,
  Iterable<String> landed,
) {
  final root = blocks[_root] ?? const {};
  return {
    for (final MapEntry(key: selector, value: decls) in blocks.entries)
      for (final name in _colourNames({...root, ...decls}))
        if (!_skip.containsKey(name))
          if (selector == _root || selector == _light) ...[
            if (!landed.contains(name)) name,
          ] else if (decls.containsKey(name))
            '$name, declared in $selector',
  }.toList();
}

/// The rows of [_skip] and [_landed] that would let a colour go unported in
/// silence: a skip whose token the web declares no colour for, and a landed
/// name [emit] did not read.
List<String> _staleRows(Map<String, String> dark, Map<String, String> light) {
  final colours = {
    ..._colourNames(dark),
    ..._colourNames({...dark, ...light}),
  };
  return [
    for (final name in _skip.keys)
      if (!colours.contains(name))
        '$name is in _skip, but the web declares no such colour',
    for (final name in _landed)
      if (!_read.contains(name))
        '$name is in _landed, but the emitter does not read it',
  ];
}

/// The categorical and per-language palettes, landed as `CloudyCat`.
const _catFields = [
  'rosewater',
  'flamingo',
  'pink',
  'mauve',
  'red',
  'maroon',
  'peach',
  'yellow',
  'green',
  'teal',
  'sky',
  'sapphire',
  'blue',
  'lavender',
  'rust',
  'javascript',
  'typescript',
  'python',
  'csharp',
  'java',
  'go',
  'html',
  'css',
  'shell',
  'php',
  'kotlin',
  'qml',
  'c',
  'cpp',
  'vue',
  'svelte',
  'lua',
  'nix',
  'dockerfile',
  'makefile',
];

class Oklch {
  Oklch(this.l, this.c, this.h, [this.a = 1]);
  final double l;
  final double c;
  final double h;
  final double a;
}

final _oklchRe = RegExp(
  r'^oklch\(\s*(\d*\.?\d+%?)\s+(\d*\.?\d+)\s+(\d*\.?\d+)\s*(?:/\s*(\d*\.?\d+%?)\s*)?\)$',
);

/// [s], which holds one oklch colour and nothing else.
Oklch _parseOklch(String name, String s) {
  final m = _oklchRe.firstMatch(s.trim());
  if (m == null) {
    throw FormatException('--$name is not an oklch colour: $s');
  }

  double lit(String g) => g.endsWith('%')
      ? double.parse(g.substring(0, g.length - 1)) / 100
      : double.parse(g);
  final l = lit(m.group(1)!);
  final c = double.parse(m.group(2)!);
  final h = double.parse(m.group(3)!);
  final a = m.group(4) == null ? 1.0 : lit(m.group(4)!);
  if (a > 1) throw FormatException('--$name has an alpha above 1: $s');
  return Oklch(l, c, h, a);
}

/// oklch -> sRGB hex (no alpha), per-channel clip: the way a browser paints an
/// sRGB canvas, and the route tools/contrast.mjs also takes. No gamut mapping.
String _oklchToHex(Oklch o) {
  final rgb = _toLinearSrgb(o.l, o.c, o.h);
  return rgb.map(_gammaLevel).map((l) {
    return l.toRadixString(16).padLeft(2, '0').toUpperCase();
  }).join();
}

/// Gamma-encodes one linear-light sRGB channel (0..1 -> 0..255, clipped).
int _gammaLevel(double lin) =>
    (_gammaEncode(lin.clamp(0.0, 1.0)) * 255).round();

/// The sRGB transfer function, extended past 0..1 by its odd mirror the way
/// CSS Color 4 converts an out-of-gamut colour: no clip.
double _gammaEncode(double lin) {
  final v = lin.abs();
  final e = v <= 0.0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
  return lin < 0 ? -e : e;
}

/// Every colour token's declared sRGB channels (gamma-encoded, unrounded,
/// unclipped), keyed by the `0xAARRGGBB` its emitted `Color` paints. Chrome's
/// `color-mix()` mixes these and clips once at paint; a mix of the painted
/// hexes misses each channel's clipped part (light --accent's red is -39.6 of
/// 255) and the rest's rounding.
class DeclaredChannels {
  final _byArgb = <int, (String, String)>{};

  /// Records [name]'s channels under the [argb] it paints. Two tokens that
  /// paint one hex but declare different channels fail the run: a mix could
  /// not tell them apart.
  void add(String name, int argb, List<double> rgb) {
    final entry = '(${rgb.map(_dnum).join(', ')})';
    final had = _byArgb[argb];
    if (had == null) {
      _byArgb[argb] = (name, entry);
      return;
    }
    if (had.$2 != entry) {
      throw FormatException(
        '--$name and --${had.$1} both paint 0x${_argbHex(argb)} but declare '
        '$entry and ${had.$2}',
      );
    }
  }

  /// Writes the table as a const `Map<int, CloudyChannels>` literal's
  /// entries, in key order.
  void emit(StringBuffer b) {
    for (final argb in _byArgb.keys.toList()..sort()) {
      b.writeln('  0x${_argbHex(argb)}: CloudyChannels${_byArgb[argb]!.$2},');
    }
  }
}

String _argbHex(int argb) =>
    argb.toRadixString(16).padLeft(8, '0').toUpperCase();

/// The table [_colorExpr] fills; [emit] starts it empty and writes it last.
var _declared = DeclaredChannels();

List<double> _toLinearSrgb(double l, double c, double h) {
  final rad = h * math.pi / 180;
  final a = c * math.cos(rad);
  final b = c * math.sin(rad);
  final lp = l + 0.3963377774 * a + 0.2158037573 * b;
  final mp = l - 0.1055613458 * a - 0.0638541728 * b;
  final sp = l - 0.0894841775 * a - 1.2914855480 * b;
  final lm = lp * lp * lp;
  final mm = mp * mp * mp;
  final sm = sp * sp * sp;
  return [
    4.0767416621 * lm - 3.3077115913 * mm + 0.2309699292 * sm,
    -1.2684380046 * lm + 2.6097574011 * mm - 0.3413193965 * sm,
    -0.0041960863 * lm - 0.7034186147 * mm + 1.7076147010 * sm,
  ];
}

String _alphaHex(double a) =>
    (a * 255).round().toRadixString(16).padLeft(2, '0').toUpperCase();

/// A colour with its (optional) alpha as a `Color(0xAARRGGBB)` expression,
/// its declared channels recorded in [_declared].
String _colorExpr(String name, String raw) =>
    _oklchExpr(name, _parseOklch(name, raw));

/// [o] as [_colorExpr] writes a parsed value.
String _oklchExpr(String name, Oklch o) {
  final hex = '${_alphaHex(o.a)}${_oklchToHex(o)}';
  _declared.add(name, int.parse(hex, radix: 16), declaredSrgb(o));
  return 'Color(0x$hex)';
}

/// [o] in gamma-encoded sRGB as CSS declares it: unrounded and unclipped.
List<double> declaredSrgb(Oklch o) =>
    _toLinearSrgb(o.l, o.c, o.h).map(_gammaEncode).toList();

/// [name]'s value in [theme], following a whole-value `var(--x)` alias inside
/// the same theme. A token [theme] leaves out keeps its [root] value, as the
/// cascade resolves the light block over `:root`.
String _resolve(
  Map<String, String> theme,
  String name,
  Map<String, String> root,
) {
  var current = name;
  for (var hops = 0; hops < 8; hops++) {
    _read.add(current);
    final raw = theme[current] ?? _need(root, current);
    final alias = RegExp(r'^var\(--([\w-]+)\)$').firstMatch(raw.trim());
    if (alias == null) return raw;
    current = alias.group(1)!;
  }
  throw FormatException('--$name aliases more than 8 deep');
}

/// A `<n>%` share as its fraction, e.g. `16%` -> `0.16`.
double _share(String name, String raw) {
  final m = RegExp(r'^(\d*\.?\d+)%$').firstMatch(raw.trim());
  if (m == null) throw FormatException('--$name is not a percentage: $raw');
  return double.parse(m.group(1)!) / 100;
}

/// A token the web holds at `transparent` until a glass surface sets it.
String _transparentExpr(String name, String raw) {
  if (raw.trim() != 'transparent') {
    throw FormatException('--$name is not transparent: $raw');
  }
  return 'Color(0x00000000)';
}

final _oklchMixRe = RegExp(
  r'^color-mix\(in oklch, var\(--([\w-]+)\) (?:var\(--([\w-]+)\)|([\d.]+%)), var\(--([\w-]+)\)\)$',
);

/// [name]'s colour in [theme], every `var()` in it read from the same theme:
/// an oklch value, or a `color-mix(in oklch, var(--x) <share>, var(--y))` of
/// two opaque ones. Any other colour function fails the run.
Oklch _oklchIn(
  Map<String, String> theme,
  String name,
  Map<String, String> root,
) {
  final raw = _resolve(theme, name, root);
  if (!raw.contains('color-mix')) return _parseOklch(name, raw);
  final m = _oklchMixRe.firstMatch(raw.replaceAll(RegExp(r'\s+'), ' '));
  if (m == null) {
    throw FormatException('--$name is not a mix the port reads: $raw');
  }
  final share = switch (m.group(2)) {
    final token? => _share(token, _resolve(theme, token, root)),
    null => _share(name, m.group(3)!),
  };
  final x = _oklchIn(theme, m.group(1)!, root);
  final y = _oklchIn(theme, m.group(4)!, root);
  if (x.a != 1 || y.a != 1) {
    throw FormatException('--$name mixes a translucent colour: $raw');
  }
  // The hue walks the shorter arc, CSS's default.
  final arc = (x.h - y.h + 540) % 360 - 180;
  return Oklch(
    y.l + (x.l - y.l) * share,
    y.c + (x.c - y.c) * share,
    (y.h + arc * share) % 360,
  );
}

/// The lit edge's painted sRGB level lift on the surface, measured on the red
/// channel (the web's own painted-delta rule: 18 / 21 levels). Positive = a
/// light lift, negative = a shade.
int _litLevels(Oklch lit, Oklch surface) {
  final litRed = _gammaLevel(_toLinearSrgb(lit.l, lit.c, lit.h)[0]);
  final surfaceRed = _gammaLevel(
    _toLinearSrgb(surface.l, surface.c, surface.h)[0],
  );
  final composited = surfaceRed * (1 - lit.a) + litRed * lit.a;
  return composited.round() - surfaceRed;
}

class ShadowSpec {
  ShadowSpec(this.inset, this.dx, this.dy, this.blur, this.spread, this.color);
  final bool inset;
  final double dx;
  final double dy;
  final double blur;
  final double spread;
  final Oklch color;
}

final _shadowRe = RegExp(
  r'^(inset\s+)?(-?\d*\.?\d+)(?:px)?\s+(-?\d*\.?\d+)(?:px)?\s+(-?\d*\.?\d+)(?:px)?\s+(-?\d*\.?\d+)(?:px)?\s+(oklch\([^)]*\))$',
);

/// Every coat of [raw], each with its four lengths and an oklch colour. A coat
/// written any other way, a `var()` included, fails the run.
List<ShadowSpec> _parseShadows(String name, String raw) {
  final out = <ShadowSpec>[];
  for (final part in raw.split(',')) {
    final m = _shadowRe.firstMatch(part.trim());
    if (m == null) {
      throw FormatException('--$name is not a shadow the port reads: $raw');
    }
    out.add(
      ShadowSpec(
        m.group(1) != null,
        double.parse(m.group(2)!),
        double.parse(m.group(3)!),
        double.parse(m.group(4)!),
        double.parse(m.group(5)!),
        _parseOklch(name, m.group(6)!),
      ),
    );
  }
  return out;
}

/// A list of contact/elevation coats as `[BoxShadow(...), ...]`.
String _coatsExpr(String name, String raw) {
  final buf = StringBuffer('[\n');
  for (final s in _parseShadows(name, raw)) {
    if (s.inset) {
      throw FormatException('--$name has an inset coat: $raw');
    }
    buf.writeln(
      '    BoxShadow(color: ${_oklchExpr(name, s.color)}, '
      'offset: Offset(${_dnum(s.dx)}, ${_dnum(s.dy)}), '
      'blurRadius: ${_dnum(s.blur)}, spreadRadius: ${_dnum(s.spread)}),',
    );
  }
  buf.write('  ]');
  return buf.toString();
}

/// --elev-float's coats without the lit edge it opens with, which the port
/// draws as a Border of its own (`litEdge2`).
String _elevFloat(Map<String, String> theme) => _need(
  theme,
  'elev-float',
).replaceFirst(RegExp(r'^var\(--lit-2\)\s*,\s*'), '');

/// An inset lit-edge as a one-sided 1px `Border(...)`, plus its painted level
/// count, computed from the alpha and the surface, never typed.
String _litEdgeWithLevels(String name, String raw, String surfaceRaw) {
  final coats = _parseShadows(name, raw);
  final s = coats.first;
  if (coats.length > 1 ||
      !s.inset ||
      s.dx != 0 ||
      s.dy.abs() != 1 ||
      s.blur != 0 ||
      s.spread != 0) {
    throw FormatException('--$name is not one 1px inset edge: $raw');
  }
  final lit = s.color;
  final surface = _parseOklch('surface-1', surfaceRaw);
  final lift = _litLevels(lit, surface);
  final side = s.dy > 0 ? 'top' : 'bottom';
  final label = lit.l >= 0.9 ? 'white' : 'shade';
  final alpha = lit.a.toStringAsFixed(3);
  return 'Border($side: BorderSide(color: ${_oklchExpr(name, lit)})), // $label $alpha, ${lift.abs()} sRGB levels';
}

/// The card's drawn line: a 1px, zero-blur, 1px-spread box-shadow outside the
/// box — the web's `box-shadow: 0 0 0 1px var(--card-line)`, so the content box
/// keeps the web's size (a Border paints inside and shrinks it).
String _cardLineExpr(String color) =>
    'BoxShadow(color: $color, spreadRadius: 1)';

/// The accent glow (`0 0 10px 0 <color>`) as a `BoxShadow(color: ..., blurRadius: 10)`.
String _glowExpr(String name, String raw) {
  final coats = _parseShadows(name, raw);
  final s = coats.first;
  if (coats.length > 1 || s.inset || s.dx != 0 || s.dy != 0 || s.spread != 0) {
    throw FormatException('--$name is not one centred glow: $raw');
  }
  return 'BoxShadow(color: ${_oklchExpr(name, s.color)}, blurRadius: ${_dnum(s.blur)})';
}

/// Prints [x] in its shortest 6-decimal form, so no binary noise lands in the
/// emitted literal.
String _dnum(double x) {
  var s = x.toStringAsFixed(6);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}

// ---- emission -------------------------------------------------------------

String emit(
  Map<String, String> d,
  Map<String, String> lightBlock,
  String cssPath,
  String sha, {
  required Map<String, String> cursorDark,
  required Map<String, String> cursorLight,
  required String cursorPath,
  required String cursorSha,
}) {
  // The light block overrides :root on the same element, so a token it leaves
  // out computes to the :root value, as getComputedStyle reads it.
  final l = {...d, ...lightBlock};
  String dcolor(String name) => _oklchExpr(name, _oklchIn(d, name, d));
  String lcolor(String name) => _oklchExpr(name, _oklchIn(l, name, d));

  _declared = DeclaredChannels();
  _read.clear();
  final b = StringBuffer();
  b.writeln('// Copyright (c) 2026 uwuclxdy. All rights reserved.');
  b.writeln('// See the LICENSE file in the repository root for the terms.');
  b.writeln('//');
  b.writeln('// GENERATED FILE. Do not edit by hand.');
  b.writeln(
    '// Generated by tool/generate_tokens.dart from '
    '${_fileName(cssPath)} and ${_fileName(cursorPath)}.',
  );
  b.writeln('// Input sha256: $sha');
  b.writeln('// Cursor input sha256: $cursorSha');
  b.writeln('//');
  b.writeln('// design tokens: dark-first, tone plus measured elevation.');
  b.writeln(
    '// Pure const values. theme.dart maps these onto ThemeData/ColorScheme/TextTheme.',
  );
  b.writeln('//');
  b.writeln(
    '// ignore_for_file: public_member_api_docs, lines_longer_than_80_chars, '
    'unnecessary_type_name_in_constructor, '
    'prefer_constructors_over_static_methods',
  );
  b.writeln(
    '// The field groups carry one doc each; the header carries a long sha; a '
    'generated token table keeps const constructors and a lerp helper.',
  );
  b.writeln("import 'dart:math' as math;");
  b.writeln();
  b.writeln("import 'package:cloudy_xui/src/foundations.dart';");
  b.writeln("import 'package:cloudy_xui/src/oklab.dart';");
  b.writeln(
    "import 'package:flutter/foundation.dart' show clampDouble, listEquals, mapEquals;",
  );
  b.writeln("import 'package:flutter/widgets.dart';");
  b.writeln();
  b.writeln("export 'package:cloudy_xui/src/foundations.dart';");
  b.writeln();
  _emitChannels(b);
  b.writeln(
    '/// Colour set for one brightness. Two const instances live at the bottom.',
  );
  b.writeln('@immutable');
  b.writeln('class CloudyPalette {');
  b.writeln('  const CloudyPalette({');

  const fields = [
    'well',
    'bg',
    'surface1',
    'surface2',
    'surface3',
    'line',
    'lineSoft',
    'text',
    'text2',
    'text3',
    'text4',
    'textPlaceholder',
    'textDisabled',
    'skyPeak',
    'skyMid',
    'bandAccent',
    'accent',
    'accentHover',
    'accentPress',
    'accentText',
    'accentQuiet',
    'accentLine',
    'accentGlow',
    'onAccent',
    'focusRing',
    'eye',
    'inkOnEye',
    'ink',
    'cel',
    'accent2',
    'success',
    'warning',
    'danger',
    'dangerText',
    'onDanger',
    'successQuiet',
    'warningQuiet',
    'dangerQuiet',
    'chartSeries',
    'backdrop',
    'elev1',
    'elev2',
    'elevFloat',
    'litEdge',
    'litEdge2',
    'cardLine',
    'brandRing',
    'glassBarTint',
    'glassTint',
    'glassText2',
    'glassDim',
    'glassDanger',
    'glassDangerText',
    'glassDisabled',
    'glassEdge',
    'glassSeries',
    'glassAccentText',
    'glassAccent',
    'glassQuietShare',
    'glassLineShare',
    'tintGround',
    'glassGround',
    'iconDim',
    'declared',
  ];
  for (final f in fields) {
    b.writeln(
      f == 'declared'
          ? '    this.declared = const {},'
          : '    required this.$f,',
    );
  }
  b.writeln('  });');
  b.writeln();
  final types = <String, String>{};
  void decl(String type, String f) {
    types[f] = type;
    b.writeln('  final $type $f;');
  }

  b.writeln(
    '  // Surface tones. Dark: well < bg < surface1 < surface2 < surface3.',
  );
  for (final f in ['well', 'bg', 'surface1', 'surface2', 'surface3']) {
    decl('Color', f);
  }
  b.writeln();
  b.writeln('  // Borders / rules.');
  decl('Color', 'line');
  decl('Color', 'lineSoft');
  b.writeln();
  b.writeln('  // Four text tiers. A fifth is a broken hierarchy.');
  for (final f in ['text', 'text2', 'text3', 'text4']) {
    decl('Color', f);
  }
  b.writeln('  // The hint inside a control, one step under text4.');
  decl('Color', 'textPlaceholder');
  b.writeln(
    '  // A control that cannot act: the 3:1 graphics floor, not 4.5:1.',
  );
  decl('Color', 'textDisabled');
  b.writeln();
  b.writeln(
    '  // The sky and the accent band: declared grounds behind the page.',
  );
  for (final f in ['skyPeak', 'skyMid', 'bandAccent']) {
    decl('Color', f);
  }
  b.writeln();
  b.writeln('  // Sapphire primary and its states.');
  for (final f in [
    'accent',
    'accentHover',
    'accentPress',
    'accentText',
    'accentQuiet',
    'accentLine',
  ]) {
    decl('Color', f);
  }
  decl('BoxShadow', 'accentGlow');
  decl('Color', 'onAccent');
  b.writeln('  // The keyboard focus ring: the accent dark, accentText light.');
  decl('Color', 'focusRing');
  b.writeln();
  b.writeln(
    "  // The web's eye blue and the label that reads on it, the ink every outline",
  );
  b.writeln('  // is drawn in, and the hard shadow under an outlined control.');
  for (final f in ['eye', 'inkOnEye', 'ink', 'cel']) {
    decl('Color', f);
  }
  b.writeln();
  b.writeln(
    '  // Claude orange secondary. Once per screen, never on a CTA or a status.',
  );
  decl('Color', 'accent2');
  b.writeln();
  b.writeln("  // The brand mark's ring (the .sona), in the ink.");
  decl('Color', 'brandRing');
  b.writeln();
  b.writeln('  // Semantic states.');
  for (final f in ['success', 'warning', 'danger', 'onDanger']) {
    decl('Color', f);
  }
  b.writeln('  // The danger label on its own hover and press tint.');
  decl('Color', 'dangerText');
  b.writeln("  // A status notice's ground, each on its own hue.");
  for (final f in ['successQuiet', 'warningQuiet', 'dangerQuiet']) {
    decl('Color', f);
  }
  b.writeln();
  b.writeln('  // Four chart slots; the order is the CVD mechanism.');
  decl('List<Color>', 'chartSeries');
  b.writeln();
  b.writeln('  // Flat scrim under modals and the drawer. Never blurred.');
  decl('Color', 'backdrop');
  b.writeln();
  b.writeln(
    '  // Elevation: a lit edge (Border on the surface) plus three tight coats.',
  );
  decl('List<BoxShadow>', 'elev1');
  decl('List<BoxShadow>', 'elev2');
  decl('List<BoxShadow>', 'elevFloat');
  decl('Border', 'litEdge');
  decl('Border', 'litEdge2');
  b.writeln();
  b.writeln("  // The card's drawn line: a 1px hairline outside the box.");
  decl('BoxShadow', 'cardLine');
  b.writeln();
  b.writeln('  // Glass (iOS 26+ chrome). The web material: the bar and panel');
  b.writeln(
    '  // tints and the edge, translucent; the re-floored text, danger and',
  );
  b.writeln(
    '  // disabled steps a glass surface reads in place of text2, text3/text4,',
  );
  b.writeln(
    '  // danger, dangerText and textDisabled; the first two chart series, the',
  );
  b.writeln(
    "  // accent text and the accent re-floored; the accent's share of the opaque",
  );
  b.writeln('  // quiet fill and accent line it mixes onto its own tone.');
  for (final f in [
    'glassBarTint',
    'glassTint',
    'glassText2',
    'glassDim',
    'glassDanger',
    'glassDangerText',
    'glassDisabled',
    'glassEdge',
  ]) {
    decl('Color', f);
  }
  decl('List<Color>', 'glassSeries');
  decl('Color', 'glassAccentText');
  decl('Color', 'glassAccent');
  decl('double', 'glassQuietShare');
  decl('double', 'glassLineShare');
  b.writeln(
    "  // What a tint mixes onto: transparent, or a glass surface's own tone,",
  );
  b.writeln(
    '  // so a tint inside glass is an opaque mix the backdrop cannot move.',
  );
  decl('Color', 'tintGround');
  b.writeln(
    '  // The same glass tone for a tint painted outside its own box (an invalid',
  );
  b.writeln(
    "  // field's ring): an opaque ground resets tintGround, never this one.",
  );
  decl('Color', 'glassGround');
  b.writeln("  // A dimmed icon's opacity on the surface it sits on.");
  decl('double', 'iconDim');
  b.writeln(
    "  /// Each colour token's declared channels, keyed by the ARGB it paints",
  );
  b.writeln(
    '  /// (`Color.toARGB32()`). Every [CloudyMix] mix reads a colour that is',
  );
  b.writeln(
    "  /// exactly the 8-bit colour of a key here on that key's channels, and any",
  );
  b.writeln(
    '  /// other colour as painted. A later entry for one ARGB replaces an earlier',
  );
  b.writeln(
    "  /// one, so a hue tier painting a token's hex replaces that token's",
  );
  b.writeln(
    "  /// channels. The two const palettes carry the web's tokens, both themes;",
  );
  b.writeln(
    "  /// `CloudyThemeBuilder(useDynamicColor: true)` adds the wallpaper accent's",
  );
  b.writeln('  /// tiers.');
  decl('Map<int, CloudyChannels>', 'declared');
  b.writeln();
  _emitPaletteEquality(b, fields, types);
  b.writeln(
    '  /// This palette with the named fields replaced: dynamic colour swaps the',
  );
  b.writeln(
    '  /// accent role for a seed hue, a glass surface re-floors its text steps.',
  );
  b.writeln('  CloudyPalette copyWith({');
  for (final f in fields) {
    b.writeln('    ${types[f]}? $f,');
  }
  b.writeln('  }) => CloudyPalette(');
  for (final f in fields) {
    b.writeln('      $f: $f ?? this.$f,');
  }
  b.writeln('  );');
  b.writeln();
  b.writeln(
    '  static CloudyPalette lerp(CloudyPalette a, CloudyPalette b, double t) {',
  );
  b.writeln('    Color c(Color x, Color y) => Color.lerp(x, y, t)!;');
  b.writeln('    double d(double x, double y) => x + (y - x) * t;');
  b.writeln('    return CloudyPalette(');
  for (final f in fields) {
    if (f == 'accentGlow') {
      b.writeln('      accentGlow: BoxShadow(');
      b.writeln('        color: c(a.accentGlow.color, b.accentGlow.color),');
      b.writeln('        blurRadius: a.accentGlow.blurRadius,');
      b.writeln('      ),');
    } else if (f == 'chartSeries') {
      b.writeln(
        '      chartSeries: List.generate(4, (i) => c(a.chartSeries[i], b.chartSeries[i])),',
      );
    } else if (f == 'glassSeries') {
      b.writeln(
        '      glassSeries: List.generate(2, (i) => c(a.glassSeries[i], b.glassSeries[i])),',
      );
    } else if (f == 'elev1') {
      b.writeln(
        '      elev1: BoxShadow.lerpList(a.elev1, b.elev1, t) ?? b.elev1,',
      );
    } else if (f == 'elev2') {
      b.writeln(
        '      elev2: BoxShadow.lerpList(a.elev2, b.elev2, t) ?? b.elev2,',
      );
    } else if (f == 'elevFloat') {
      b.writeln(
        '      elevFloat: BoxShadow.lerpList(a.elevFloat, b.elevFloat, t) ?? b.elevFloat,',
      );
    } else if (f == 'litEdge') {
      b.writeln('      litEdge: b.litEdge,');
    } else if (f == 'litEdge2') {
      b.writeln('      litEdge2: b.litEdge2,');
    } else if (f == 'cardLine') {
      b.writeln(
        '      cardLine: BoxShadow.lerp(a.cardLine, b.cardLine, t) ?? b.cardLine,',
      );
    } else if (f == 'declared') {
      b.writeln('      declared: {...a.declared, ...b.declared},');
    } else if (types[f] == 'double') {
      b.writeln('      $f: d(a.$f, b.$f),');
    } else {
      b.writeln('      $f: c(a.$f, b.$f),');
    }
  }
  b.writeln('    );');
  b.writeln('  }');
  b.writeln('}');
  b.writeln();

  // Palette instances.
  b.writeln("/// The dark theme's palette (Mocha).");
  b.writeln('const CloudyPalette cloudyMocha = CloudyPalette(');
  b.writeln('  well: ${dcolor('well')},');
  b.writeln('  bg: ${dcolor('bg')},');
  b.writeln('  surface1: ${dcolor('surface-1')},');
  b.writeln('  surface2: ${dcolor('surface-2')},');
  b.writeln('  surface3: ${dcolor('surface-3')},');
  b.writeln('  line: ${dcolor('line')},');
  b.writeln('  lineSoft: ${dcolor('line-soft')},');
  b.writeln('  text: ${dcolor('text')},');
  b.writeln('  text2: ${dcolor('text-2')},');
  b.writeln('  text3: ${dcolor('text-3')},');
  b.writeln('  text4: ${dcolor('text-4')},');
  b.writeln('  textPlaceholder: ${dcolor('text-placeholder')},');
  b.writeln('  textDisabled: ${dcolor('text-disabled')},');
  b.writeln('  skyPeak: ${dcolor('sky-peak')},');
  b.writeln('  skyMid: ${dcolor('sky-mid')},');
  b.writeln('  bandAccent: ${dcolor('band-accent')},');
  b.writeln('  accent: ${dcolor('accent')},');
  b.writeln('  accentHover: ${dcolor('accent-hover')},');
  b.writeln('  accentPress: ${dcolor('accent-press')},');
  b.writeln('  accentText: ${dcolor('accent-text')},');
  b.writeln('  accentQuiet: ${dcolor('accent-quiet')},');
  b.writeln('  accentLine: ${dcolor('accent-line')},');
  b.writeln(
    '  accentGlow: ${_glowExpr('accent-glow', _need(d, 'accent-glow'))},',
  );
  b.writeln('  onAccent: ${dcolor('on-accent')},');
  b.writeln('  focusRing: ${dcolor('focus-ring')},');
  b.writeln('  eye: ${dcolor('eye')},');
  b.writeln('  inkOnEye: ${dcolor('ink-on-eye')},');
  b.writeln('  ink: ${dcolor('ink')},');
  b.writeln('  cel: ${dcolor('cel')},');
  b.writeln('  accent2: ${dcolor('accent-2')},');
  b.writeln(
    '  brandRing: ${dcolor('brand-ring')}, // the .sona brand-mark ring',
  );
  b.writeln('  success: ${dcolor('success')},');
  b.writeln('  warning: ${dcolor('warning')},');
  b.writeln('  danger: ${dcolor('danger')},');
  b.writeln('  dangerText: ${dcolor('danger-text')},');
  b.writeln('  onDanger: ${dcolor('on-danger')},');
  b.writeln('  successQuiet: ${dcolor('success-quiet')},');
  b.writeln('  warningQuiet: ${dcolor('warning-quiet')},');
  b.writeln('  dangerQuiet: ${dcolor('danger-quiet')},');
  b.writeln('  chartSeries: [');
  for (final i in [1, 2, 3, 4]) {
    b.writeln('    ${dcolor('chart-series-$i')},');
  }
  b.writeln('  ],');
  b.writeln('  backdrop: ${dcolor('backdrop')},');
  b.writeln('  elev1: ${_coatsExpr('contact-1', _need(d, 'contact-1'))},');
  b.writeln('  elev2: ${_coatsExpr('contact-2', _need(d, 'contact-2'))},');
  b.writeln('  elevFloat: ${_coatsExpr('elev-float', _elevFloat(d))},');
  b.writeln(
    '  litEdge: ${_litEdgeWithLevels('lit-1', _need(d, 'lit-1'), _need(d, 'surface-1'))}',
  );
  b.writeln(
    '  litEdge2: ${_litEdgeWithLevels('lit-2', _need(d, 'lit-2'), _need(d, 'surface-1'))}',
  );
  b.writeln(
    '  cardLine: ${_cardLineExpr(dcolor('card-line'))}, // 1px drawn hairline outside the box',
  );
  void glass(Map<String, String> theme, String iconDim) {
    String color(String name) => _oklchExpr(name, _oklchIn(theme, name, d));
    String share(String name) => _dnum(_share(name, _resolve(theme, name, d)));
    b.writeln('  glassBarTint: ${color('glass-bar-tint')},');
    b.writeln('  glassTint: ${color('glass-tint')},');
    b.writeln('  glassText2: ${color('glass-text-2')},');
    b.writeln('  glassDim: ${color('glass-dim')},');
    b.writeln('  glassDanger: ${color('glass-danger')},');
    b.writeln('  glassDangerText: ${color('glass-danger-text')},');
    b.writeln('  glassDisabled: ${color('glass-disabled')},');
    b.writeln('  glassEdge: ${color('glass-edge')},');
    b.writeln('  glassSeries: [');
    for (final i in [1, 2]) {
      b.writeln('    ${color('glass-series-$i')},');
    }
    b.writeln('  ],');
    b.writeln('  glassAccentText: ${color('glass-accent-text')},');
    b.writeln('  glassAccent: ${color('glass-accent')},');
    b.writeln('  glassQuietShare: ${share('glass-quiet-share')},');
    b.writeln('  glassLineShare: ${share('glass-line-share')},');
    b.writeln('  tintGround: Color(0x00000000),');
    b.writeln(
      '  glassGround: '
      "${_transparentExpr('glass-ground', _resolve(theme, 'glass-ground', d))},",
    );
    b.writeln('  iconDim: CloudyIconDim.$iconDim,');
    b.writeln('  declared: _webDeclared,');
  }

  glass(d, 'dimDark');
  b.writeln(');');
  b.writeln();

  b.writeln(
    '/// Light mode (Latte). Primary darkens; pressed tones go down, not up.',
  );
  b.writeln('const CloudyPalette cloudyLatte = CloudyPalette(');
  b.writeln('  well: ${lcolor('well')},');
  b.writeln('  bg: ${lcolor('bg')},');
  b.writeln('  surface1: ${lcolor('surface-1')},');
  b.writeln('  surface2: ${lcolor('surface-2')},');
  b.writeln('  surface3: ${lcolor('surface-3')},');
  b.writeln('  line: ${lcolor('line')},');
  b.writeln('  lineSoft: ${lcolor('line-soft')},');
  b.writeln('  text: ${lcolor('text')},');
  b.writeln('  text2: ${lcolor('text-2')},');
  b.writeln('  text3: ${lcolor('text-3')},');
  b.writeln('  text4: ${lcolor('text-4')},');
  b.writeln('  textPlaceholder: ${lcolor('text-placeholder')},');
  b.writeln('  textDisabled: ${lcolor('text-disabled')},');
  b.writeln('  skyPeak: ${lcolor('sky-peak')},');
  b.writeln('  skyMid: ${lcolor('sky-mid')},');
  b.writeln('  bandAccent: ${lcolor('band-accent')},');
  b.writeln('  accent: ${lcolor('accent')},');
  b.writeln('  accentHover: ${lcolor('accent-hover')},');
  b.writeln('  accentPress: ${lcolor('accent-press')},');
  b.writeln('  accentText: ${lcolor('accent-text')},');
  b.writeln('  accentQuiet: ${lcolor('accent-quiet')},');
  b.writeln('  accentLine: ${lcolor('accent-line')},');
  b.writeln(
    '  accentGlow: ${_glowExpr('accent-glow', _need(l, 'accent-glow'))},',
  );
  b.writeln('  onAccent: ${lcolor('on-accent')},');
  b.writeln('  focusRing: ${lcolor('focus-ring')},');
  b.writeln('  eye: ${lcolor('eye')},');
  b.writeln('  inkOnEye: ${lcolor('ink-on-eye')},');
  b.writeln('  ink: ${lcolor('ink')},');
  b.writeln('  cel: ${lcolor('cel')},');
  b.writeln('  accent2: ${lcolor('accent-2')},');
  b.writeln(
    '  brandRing: ${lcolor('brand-ring')}, // the .sona brand-mark ring',
  );
  b.writeln('  success: ${lcolor('success')},');
  b.writeln('  warning: ${lcolor('warning')},');
  b.writeln('  danger: ${lcolor('danger')},');
  b.writeln('  dangerText: ${lcolor('danger-text')},');
  b.writeln('  onDanger: ${lcolor('on-danger')},');
  b.writeln('  successQuiet: ${lcolor('success-quiet')},');
  b.writeln('  warningQuiet: ${lcolor('warning-quiet')},');
  b.writeln('  dangerQuiet: ${lcolor('danger-quiet')},');
  b.writeln('  chartSeries: [');
  for (final i in [1, 2, 3, 4]) {
    b.writeln('    ${lcolor('chart-series-$i')},');
  }
  b.writeln('  ],');
  b.writeln('  backdrop: ${lcolor('backdrop')},');
  b.writeln('  elev1: ${_coatsExpr('contact-1', _need(l, 'contact-1'))},');
  b.writeln('  elev2: ${_coatsExpr('contact-2', _need(l, 'contact-2'))},');
  b.writeln('  elevFloat: ${_coatsExpr('elev-float', _elevFloat(l))},');
  b.writeln(
    '  litEdge: ${_litEdgeWithLevels('lit-1', _need(l, 'lit-1'), _need(l, 'surface-1'))}',
  );
  b.writeln(
    '  litEdge2: ${_litEdgeWithLevels('lit-2', _need(l, 'lit-2'), _need(l, 'surface-1'))}',
  );
  b.writeln(
    '  cardLine: ${_cardLineExpr(lcolor('card-line'))}, // 1px drawn hairline outside the box',
  );
  glass(l, 'dimLight');
  b.writeln(');');
  b.writeln();

  _emitMix(b);
  _emitAccent(b, d, l);
  _emitCat(b, d, l);
  emitCursor(b, cursorDark, cursorLight);
  b.writeln(
    '/// Every colour token above, both themes, as the web declares it, keyed',
  );
  b.writeln(
    "/// by the ARGB it paints: [cloudyMocha]'s and [cloudyLatte]'s `declared`.",
  );
  b.writeln('const Map<int, CloudyChannels> _webDeclared = {');
  _declared.emit(b);
  b.writeln('};');
  return b.toString();
}

/// Emits value equality for `CloudyPalette`: a theme built twice from the same
/// values must compare equal, or `AnimatedTheme` lerps between the two and
/// restarts every palette-keyed tween. A list field compares element-wise, a
/// map field entry-wise in any order.
void _emitPaletteEquality(
  StringBuffer b,
  List<String> fields,
  Map<String, String> types,
) {
  final undeclared = {...fields}.difference(types.keys.toSet());
  final unlisted = types.keys.toSet().difference({...fields});
  if (undeclared.isNotEmpty || unlisted.isNotEmpty) {
    throw StateError(
      'palette fields and declarations disagree: '
      'undeclared $undeclared, unlisted $unlisted',
    );
  }
  bool isList(String f) => types[f]!.startsWith('List<');
  bool isMap(String f) => types[f]!.startsWith('Map<');
  b.writeln('  @override');
  b.writeln('  bool operator ==(Object other) {');
  b.writeln('    if (identical(this, other)) return true;');
  b.writeln('    return other is CloudyPalette &&');
  final terms = [
    for (final f in fields)
      if (isList(f))
        'listEquals(other.$f, $f)'
      else if (isMap(f))
        'mapEquals(other.$f, $f)'
      else
        'other.$f == $f',
  ];
  b.writeln('        ${terms.join(' &&\n        ')};');
  b.writeln('  }');
  b.writeln();
  b.writeln('  @override');
  b.writeln('  int get hashCode => Object.hashAll([');
  for (final f in fields) {
    if (isList(f)) {
      b.writeln('    Object.hashAll($f),');
    } else if (isMap(f)) {
      b.writeln(
        '    Object.hashAllUnordered([for (final e in $f.entries) Object.hash(e.key, e.value)]),',
      );
    } else {
      b.writeln('    $f,');
    }
  }
  b.writeln('  ]);');
  b.writeln();
}

void _emitMix(StringBuffer b) {
  b.writeln(
    '/// Status and selection mixes. Tag and chip text sits on a tint of its own',
  );
  b.writeln('/// status, so it mixes with the ramp: 80/20 dark, 70/30 light.');
  b.writeln('abstract final class CloudyMix {');
  b.writeln('  static Color tagText(Color status, CloudyPalette p) {');
  b.writeln('    final dark = p.well.computeLuminance() < 0.1;');
  b.writeln('    return _srgbMix(status, dark ? 0.8 : 0.7, p.text, p);');
  b.writeln('  }');
  b.writeln();
  b.writeln(
    '  // The accent label on the quiet fill: accentText dark; light takes the',
  );
  b.writeln(
    '  // shared 70/30 remix, and inside glass the re-floored accentText.',
  );
  b.writeln('  static Color accentLabel(CloudyPalette p) {');
  b.writeln('    if (p.glassGround.a > 0) return p.accentText;');
  b.writeln('    final dark = p.well.computeLuminance() < 0.1;');
  b.writeln('    return dark ? p.accentText : tagText(p.accent, p);');
  b.writeln('  }');
  b.writeln();
  b.writeln(
    '  static Color tagBorder(Color status) => status.withValues(alpha: 0.28);',
  );
  b.writeln();
  b.writeln(
    '  // A selected table row: accent 14% over well dark, 12% over surface1 light.',
  );
  b.writeln('  static Color rowSelected(CloudyPalette p) {');
  b.writeln('    final dark = p.well.computeLuminance() < 0.1;');
  b.writeln(
    '    return _srgbMix(p.accent, dark ? 0.14 : 0.12, dark ? p.well : p.surface1, p);',
  );
  b.writeln('  }');
  b.writeln();
  b.writeln(
    '  // The quiet fill and the accent line, opaque on a ground, as the web mixes',
  );
  b.writeln(
    '  // them: the fill in oklch, so its hue walks from the accent to the ground,',
  );
  b.writeln(
    '  // the line in sRGB. The palettes hold the fill on surface1; a glass surface',
  );
  b.writeln(
    '  // mixes both on its own tone, since a translucent fill over glass composites',
  );
  b.writeln('  // twice and drifts with whatever passes behind it.');
  b.writeln('  static Color glassQuiet(CloudyPalette p, Color ground) =>');
  b.writeln('      _oklchMix(p.accent, ground, p.glassQuietShare, p);');
  b.writeln();
  b.writeln('  static Color glassLine(CloudyPalette p, Color ground) =>');
  b.writeln('      _srgbMix(p.accent, p.glassLineShare, ground, p);');
  b.writeln();
  b.writeln(
    "  /// A tint: `color-mix(in srgb, colour share, ground)`, the web's every",
  );
  b.writeln(
    '  /// translucent fill and edge, interpolated premultiplied as CSS does:',
  );
  b.writeln(
    '  /// alpha `colour.a * share + ground.a * (1 - share)`, each channel weighted',
  );
  b.writeln(
    "  /// by its colour's share of that alpha. On a transparent ground (off glass,",
  );
  b.writeln('  /// or on an opaque ground inside glass) that is the colour at');
  b.writeln(
    '  /// `colour.a * share`, laid over what sits beneath, as Chrome paints it; on',
  );
  b.writeln(
    '  /// any other ground (an opaque surface or a glass tone) the colour and the',
  );
  b.writeln(
    '  /// ground each mix on their declared channels in [p] when exactly the',
  );
  b.writeln(
    '  /// 8-bit colour of a [CloudyPalette.declared] key, else as painted, and',
  );
  b.writeln('  /// the result clips once.');
  b.writeln(
    '  static Color tint(Color colour, double share, Color ground, CloudyPalette p) =>',
  );
  b.writeln('      ground.a == 0');
  b.writeln('      ? colour.withValues(alpha: colour.a * share)');
  b.writeln('      : _srgbMix(colour, share, ground, p);');
  b.writeln('}');
  b.writeln();
}

/// The emitted `CloudyAccentTone` fields, an L and a C per tier.
const _accentToneFields = [
  'accentL',
  'accentC',
  'hoverL',
  'hoverC',
  'pressL',
  'pressC',
  'textL',
  'textC',
  'glassTextL',
  'glassTextC',
  'glassAccentL',
  'glassAccentC',
];

void _emitAccent(StringBuffer b, Map<String, String> d, Map<String, String> l) {
  double lv(Map<String, String> m, String name) => _oklchIn(m, name, d).l;
  double cv(Map<String, String> m, String name) => _oklchIn(m, name, d).c;
  b.writeln(
    '/// oklch -> sRGB with a per-channel clip, the conversion the generator',
  );
  b.writeln(
    '/// uses for every token (matches a headless Chrome canvas readback).',
  );
  b.writeln('Color cloudyOklchToColor(double l, double c, double h) {');
  b.writeln('  final rad = h * math.pi / 180;');
  b.writeln('  return _oklabToColor(l, c * math.cos(rad), c * math.sin(rad));');
  b.writeln('}');
  b.writeln();
  b.writeln('Color _oklabToColor(double l, double a, double bb) {');
  b.writeln('  final (r, g, b) = cloudyOklabToLinear(l, a, bb);');
  b.writeln(
    '  return Color.fromARGB(255, _srgbLevel(r), _srgbLevel(g), _srgbLevel(b));',
  );
  b.writeln('}');
  b.writeln();
  b.writeln(
    'int _srgbLevel(double lin) => (cloudySrgbEncode(lin.clamp(0.0, 1.0)) * 255).round();',
  );
  b.writeln();
  b.writeln(
    '/// sRGB -> oklch hue (degrees), the inverse of [cloudyOklchToColor]. The',
  );
  b.writeln(
    "/// dynamic-colour switch reads the wallpaper's hue in the accent's oklch",
  );
  b.writeln(
    '/// space with it (dynamic_color exposes a CAM16 hue, a different scale).',
  );
  b.writeln('double cloudyColorHue(Color color) {');
  b.writeln('  final (_, a, bb) = cloudyColorToOklab(color);');
  b.writeln('  return math.atan2(bb, a) * 180 / math.pi;');
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// CSS `color-mix(in oklch, x share, y)` for two opaque colours, each token',
  );
  b.writeln(
    '/// on its declared channels in [p], clipped once at the end. The hue walks',
  );
  b.writeln(
    "/// the shorter arc, and a grey has none: under CSS Color 4's 0.000004 chroma",
  );
  b.writeln("/// the mix keeps the other colour's.");
  b.writeln(
    'Color _oklchMix(Color x, Color y, double share, CloudyPalette p) {',
  );
  b.writeln('  (double, double, double) lch(Color colour) {');
  b.writeln(
    '    final (l, a, bb) = cloudyColorToOklab(cloudyDeclaredIn(colour, p.declared));',
  );
  b.writeln('    return (l, math.sqrt(a * a + bb * bb), math.atan2(bb, a));');
  b.writeln('  }');
  b.writeln();
  b.writeln('  final (xl, xc, xh) = lch(x);');
  b.writeln('  final (yl, yc, yh) = lch(y);');
  b.writeln('  final from = yc <= 0.000004 ? xh : yh;');
  b.writeln('  final to = xc <= 0.000004 ? from : xh;');
  b.writeln(
    '  final arc = math.atan2(math.sin(to - from), math.cos(to - from));',
  );
  b.writeln('  final c = yc + (xc - yc) * share;');
  b.writeln('  final h = from + arc * share;');
  b.writeln('  return _oklabToColor(');
  b.writeln('    yl + (xl - yl) * share,');
  b.writeln('    c * math.cos(h),');
  b.writeln('    c * math.sin(h),');
  b.writeln('  );');
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// CSS `color-mix(in srgb, x share, y)` as Chrome paints it: each token on',
  );
  b.writeln(
    '/// its declared channels in [p] ([cloudyDeclaredIn]), the result clipped',
  );
  b.writeln('/// at the end.');
  b.writeln(
    '/// Premultiplied, as CSS interpolates: alpha `ax*s + ay*(1-s)`, each channel',
  );
  b.writeln(
    '/// `(cx*ax*s + cy*ay*(1-s)) / alpha`; at a zero alpha clampDouble takes the',
  );
  b.writeln('/// 0 / 0 channels to 1, so the mix is transparent, never NaN.');
  b.writeln(
    'Color _srgbMix(Color x, double share, Color y, CloudyPalette p) {',
  );
  b.writeln('  final dx = cloudyDeclaredIn(x, p.declared);');
  b.writeln('  final dy = cloudyDeclaredIn(y, p.declared);');
  b.writeln('  final wx = x.a * share;');
  b.writeln('  final wy = y.a * (1 - share);');
  b.writeln('  final alpha = wx + wy;');
  b.writeln(
    '  double ch(double cx, double cy) => clampDouble((cx * wx + cy * wy) / alpha, 0, 1);',
  );
  b.writeln('  return Color.from(');
  b.writeln('    alpha: alpha,');
  b.writeln('    red: ch(dx.r, dy.r),');
  b.writeln('    green: ch(dx.g, dy.g),');
  b.writeln('    blue: ch(dx.b, dy.b),');
  b.writeln('  );');
  b.writeln('}');
  b.writeln();
  b.writeln(
    "/// The accent role's oklch lightness and chroma per tier, per brightness,",
  );
  b.writeln(
    '/// read from the web --accent* tokens. The dynamic-colour switch re-derives',
  );
  b.writeln(
    "/// each tier at the wallpaper's hue with these, so every tier keeps the",
  );
  b.writeln(
    '/// contrast the sapphire ladder measures; the glass tiers start from',
  );
  b.writeln("/// the web's glass re-floor of the accent text and the accent.");
  b.writeln('@immutable');
  b.writeln('class CloudyAccentTone {');
  b.writeln('  const CloudyAccentTone({');
  for (final f in _accentToneFields) {
    b.writeln('    required this.$f,');
  }
  b.writeln('  });');
  b.writeln();
  for (final f in _accentToneFields) {
    b.writeln('  final double $f;');
  }
  b.writeln('}');
  b.writeln();
  void tone(Map<String, String> m) {
    for (final (field, token) in [
      ('accent', 'accent'),
      ('hover', 'accent-hover'),
      ('press', 'accent-press'),
      ('text', 'accent-text'),
      ('glassText', 'glass-accent-text'),
      ('glassAccent', 'glass-accent'),
    ]) {
      b.writeln('  ${field}L: ${lv(m, token)},');
      b.writeln('  ${field}C: ${cv(m, token)},');
    }
  }

  b.writeln('/// Dark (Mocha) accent tiers.');
  b.writeln('const CloudyAccentTone cloudyAccentDark = CloudyAccentTone(');
  tone(d);
  b.writeln(');');
  b.writeln();
  b.writeln('/// Light (Latte) accent tiers.');
  b.writeln('const CloudyAccentTone cloudyAccentLight = CloudyAccentTone(');
  tone(l);
  b.writeln(');');
  b.writeln();
}

void _emitCat(StringBuffer b, Map<String, String> d, Map<String, String> l) {
  b.writeln(
    '/// The categorical and per-language palettes (tags, dots, syntax,',
  );
  b.writeln(
    '/// multi-series charts). Two const instances live at the bottom.',
  );
  b.writeln('@immutable');
  b.writeln('class CloudyCat {');
  b.writeln('  const CloudyCat({');
  for (final f in _catFields) {
    b.writeln('    required this.$f,');
  }
  b.writeln('  });');
  b.writeln();
  for (final f in _catFields) {
    b.writeln('  final Color $f;');
  }
  b.writeln('}');
  b.writeln();
  b.writeln('/// Dark (Mocha) categorical palette.');
  b.writeln('const CloudyCat cloudyCatDark = CloudyCat(');
  for (final f in _catFields) {
    b.writeln('  $f: ${_colorExpr('cat-$f', _need(d, 'cat-$f'))},');
  }
  b.writeln(');');
  b.writeln();
  b.writeln('/// Light (Latte) categorical palette.');
  b.writeln('const CloudyCat cloudyCatLight = CloudyCat(');
  for (final f in _catFields) {
    b.writeln('  $f: ${_colorExpr('cat-$f', _need(l, 'cat-$f'))},');
  }
  b.writeln(');');
  b.writeln();
}

/// The CSS `<blend-mode>` keywords as Flutter `BlendMode` names.
const _blendModes = <String, String>{
  'normal': 'srcOver',
  'multiply': 'multiply',
  'screen': 'screen',
  'overlay': 'overlay',
  'darken': 'darken',
  'lighten': 'lighten',
  'color-dodge': 'colorDodge',
  'color-burn': 'colorBurn',
  'hard-light': 'hardLight',
  'soft-light': 'softLight',
  'difference': 'difference',
  'exclusion': 'exclusion',
  'hue': 'hue',
  'saturation': 'saturation',
  'color': 'color',
  'luminosity': 'luminosity',
};

/// Emits `CloudyCursor` and its two instances. A token [lightBlock] leaves
/// out keeps its [d] (`:root`) value, as the cascade computes it.
void emitCursor(
  StringBuffer b,
  Map<String, String> d,
  Map<String, String> lightBlock,
) {
  final l = {...d, ...lightBlock};
  String peak(Map<String, String> theme) {
    final raw = _need(theme, 'cursor-halo-peak');
    final v = double.tryParse(raw);
    if (v == null || v < 0 || v > 1) {
      throw FormatException('--cursor-halo-peak is not an opacity: $raw');
    }
    return _dnum(v);
  }

  String blend(Map<String, String> theme) {
    final raw = _need(theme, 'cursor-halo-blend');
    final mode = _blendModes[raw];
    if (mode == null) {
      throw FormatException('--cursor-halo-blend is not a blend mode: $raw');
    }
    return 'BlendMode.$mode';
  }

  void instance(String name, String doc, Map<String, String> theme) {
    b.writeln(doc);
    b.writeln('const CloudyCursor $name = CloudyCursor(');
    b.writeln(
      '  comet: ${_colorExpr('cursor-comet', _need(theme, 'cursor-comet'))},',
    );
    b.writeln(
      '  haloInk: ${_colorExpr('cursor-halo-ink', _need(theme, 'cursor-halo-ink'))},',
    );
    b.writeln('  haloPeak: ${peak(theme)},');
    b.writeln('  haloBlend: ${blend(theme)},');
    b.writeln(');');
    b.writeln();
  }

  b.writeln(
    "/// The pointer trail's tokens (cursor-v1.css `--cursor-*`): the comet's",
  );
  b.writeln(
    "/// stroke, and the halo's ink, its peak opacity and the blend it lays",
  );
  b.writeln('/// over the app with. Two const instances live at the bottom.');
  b.writeln('@immutable');
  b.writeln('class CloudyCursor {');
  b.writeln('  const CloudyCursor({');
  for (final f in ['comet', 'haloInk', 'haloPeak', 'haloBlend']) {
    b.writeln('    required this.$f,');
  }
  b.writeln('  });');
  b.writeln();
  b.writeln('  final Color comet;');
  b.writeln('  final Color haloInk;');
  b.writeln('  final double haloPeak;');
  b.writeln('  final BlendMode haloBlend;');
  b.writeln('}');
  b.writeln();
  instance('cloudyCursorDark', '/// Dark (Mocha) pointer trail.', d);
  instance('cloudyCursorLight', '/// Light (Latte) pointer trail.', l);
}

void _emitChannels(StringBuffer b) {
  b.writeln(
    '/// A colour as the web declares it: its oklch in sRGB before the 8-bit',
  );
  b.writeln(
    '/// round and the gamut clip, so a channel can sit outside 0..1. A CSS',
  );
  b.writeln('/// `color-mix()` mixes these channels, never the painted hex.');
  b.writeln('@immutable');
  b.writeln('class CloudyChannels {');
  b.writeln('  const CloudyChannels(this.r, this.g, this.b);');
  b.writeln();
  b.writeln(
    '  /// The declared channels of oklch(l c h); [cloudyOklchToColor] paints them.',
  );
  b.writeln('  factory CloudyChannels.oklch(double l, double c, double h) {');
  b.writeln('    final rad = h * math.pi / 180;');
  b.writeln(
    '    final (r, g, b) = cloudyOklabToLinear(l, c * math.cos(rad), c * math.sin(rad));',
  );
  b.writeln(
    '    return CloudyChannels(cloudySrgbEncode(r), cloudySrgbEncode(g), cloudySrgbEncode(b));',
  );
  b.writeln('  }');
  b.writeln();
  b.writeln('  final double r;');
  b.writeln('  final double g;');
  b.writeln('  final double b;');
  b.writeln();
  b.writeln('  @override');
  b.writeln('  bool operator ==(Object other) =>');
  b.writeln(
    '      other is CloudyChannels && other.r == r && other.g == g && other.b == b;',
  );
  b.writeln();
  b.writeln('  @override');
  b.writeln('  int get hashCode => Object.hash(r, g, b);');
  b.writeln();
  b.writeln('  @override');
  b.writeln(r"  String toString() => 'CloudyChannels($r, $g, $b)';");
  b.writeln('}');
  b.writeln();
}
