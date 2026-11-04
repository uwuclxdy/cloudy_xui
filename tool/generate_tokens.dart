// Generates lib/src/tokens.dart from the web cloudy-ui tokens.css and the
// `--cursor-*` tokens of its cursor-v1.css, the comet and halo trail the port
// draws.
//
// Usage: fvm dart run tool/generate_tokens.dart <path-to-tokens.css> <path-to-cursor-v1.css>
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
// ignore_for_file: cascade_invocations, lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings, unnecessary_type_name_in_constructor, avoid_positional_boolean_parameters
// A code emitter builds its output as a run of `writeln` calls and long
// interpolated strings, and its small data classes take positional fields;
// those stylistic lints do not fit that structure.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

/// Every colour custom property the emitter reads. A colour property on neither
/// this set nor [_skip] fails the run (see [_discover]).
const _landed = <String>{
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
  'accent-2',
  'success',
  'warning',
  'danger',
  'danger-text',
  'on-danger',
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
  'cursor-comet',
  'cursor-halo-ink',
  'glass-bar-tint',
  'glass-tint',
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
};

/// Colour custom properties the package drops on purpose, each with its reason.
const _skip = <String, String>{
  'glass-blur': 'a blur radius: the native glass material owns its blur',
  'glass-sat': 'a saturation: the native glass material owns its saturation',
  'accent-label': 'CloudyMix.accentLabel computes it from the accent, the text and the glass ground',
  'scrollbar-thumb': 'the system draws the scrollbar; task 3 owns it',
  'elev-1':
      'composed of lit-1 + contact-1; the lit edge stays a separate Border',
  'elev-2':
      'composed of lit-2 + contact-2; the lit edge stays a separate Border',
};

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
  final cursorCss = _stripComments(utf8.decode(cursorBytes));
  final cursorDark = _allDecls(cursorCss, ':root');
  final cursorLight = _allDecls(cursorCss, '[data-theme="light"]');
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
  final unknownCursor = _discover(cursorDark, cursorLight);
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
  final css = _stripComments(utf8.decode(bytes));
  final darkDecls = _allDecls(css, ':root');
  final lightDecls = _allDecls(css, '[data-theme="light"]');
  if (darkDecls.isEmpty || lightDecls.isEmpty) {
    stderr.writeln('missing :root or [data-theme="light"] block');
    exitCode = 65;
    return;
  }
  final unknown = _discover(darkDecls, lightDecls);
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

/// [name]'s declared value in [decls], refusing with [_MissingToken] when the
/// web dropped it.
String _need(Map<String, String> decls, String name) =>
    decls[name] ?? (throw _MissingToken(name));

String _stripComments(String css) =>
    css.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');

/// Extracts the text of every `<selector> { ... }` block by brace count. The
/// css carries three `:root` and three `[data-theme="light"]` blocks (the main
/// theme, the categorical ramp, the language hues); discovery covers them all.
List<String> _parseAllBlocks(String css, String selector) {
  final blocks = <String>[];
  var start = 0;
  while (true) {
    final at = css.indexOf('$selector {', start);
    if (at < 0) return blocks;
    final open = css.indexOf('{', at);
    var depth = 0;
    var end = -1;
    for (var i = open; i < css.length; i++) {
      if (css[i] == '{') depth++;
      if (css[i] == '}') {
        depth--;
        if (depth == 0) {
          end = i;
          break;
        }
      }
    }
    if (end < 0) return blocks;
    blocks.add(css.substring(open + 1, end));
    start = end + 1;
  }
}

/// Every `--name: value;` declaration across all blocks of one selector.
Map<String, String> _allDecls(String css, String selector) {
  final out = <String, String>{};
  for (final block in _parseAllBlocks(css, selector)) {
    out.addAll(_decls(block));
  }
  return out;
}

/// Parses `--name: value;` declarations from a block (values may span lines).
Map<String, String> _decls(String block) {
  final out = <String, String>{};
  for (final m in RegExp(r'--([\w-]+)\s*:\s*([^;]+);').allMatches(block)) {
    out[m.group(1)!] = m.group(2)!.trim();
  }
  return out;
}

/// A value that is a colour (a scalar oklch, a shadow/gradient of oklch, a
/// color-mix, or a var() alias) rather than a length, duration or string.
bool _isColourish(String value) =>
    value.contains('oklch') ||
    value.contains('color-mix') ||
    value.trim().startsWith('var(--');

/// Returns the colour custom properties that land on neither list, so a new
/// web token fails loudly instead of silently not porting.
List<String> _discover(Map<String, String> dark, Map<String, String> light) {
  final unknown = <String>[];
  for (final name in {...dark.keys, ...light.keys}) {
    final value = dark[name] ?? light[name] ?? '';
    if (!_isColourish(value)) continue;
    if (_landed.contains(name) || _skip.containsKey(name)) continue;
    if (name.startsWith('cat-') && _catFields.contains(name.substring(4))) {
      continue;
    }
    unknown.add(name);
  }
  return unknown;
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
  r'oklch\(\s*([\d.]+%?)\s+([\d.]+)\s+([\d.]+)\s*(?:/\s*([\d.]+%?)\s*)?\)',
);

Oklch _parseOklch(String name, String s) {
  final m = _oklchRe.firstMatch(s);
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
String _colorExpr(String name, String raw) {
  final o = _parseOklch(name, raw);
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
    final raw = theme[current] ?? _need(root, current);
    final alias = RegExp(r'^var\(--([\w-]+)\)$').firstMatch(raw.trim());
    if (alias == null) return raw;
    current = alias.group(1)!;
  }
  throw FormatException('--$name aliases more than 8 deep');
}

/// A `<n>%` share as its fraction, e.g. `16%` -> `0.16`.
String _shareExpr(String name, String raw) {
  final m = RegExp(r'^(\d*\.?\d+)%$').firstMatch(raw.trim());
  if (m == null) throw FormatException('--$name is not a percentage: $raw');
  return _dnum(double.parse(m.group(1)!) / 100);
}

/// A token the web holds at `transparent` until a glass surface sets it.
String _transparentExpr(String name, String raw) {
  if (raw.trim() != 'transparent') {
    throw FormatException('--$name is not transparent: $raw');
  }
  return 'Color(0x00000000)';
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
  final int dx;
  final int dy;
  final int blur;
  final int spread;
  final String color;
}

final _shadowRe = RegExp(
  r'(inset\s+)?(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(oklch\([^)]*\))',
);

List<ShadowSpec> _parseShadows(String name, String raw) {
  final out = <ShadowSpec>[];
  for (final part in raw.split(',')) {
    final m = _shadowRe.firstMatch(part.trim());
    if (m == null) continue; // a var(--x) reference is not a shadow; skip it
    out.add(
      ShadowSpec(
        m.group(1) != null,
        double.parse(m.group(2)!).round(),
        double.parse(m.group(3)!).round(),
        double.parse(m.group(4)!).round(),
        double.parse(m.group(5)!).round(),
        _colorExpr(name, m.group(6)!),
      ),
    );
  }
  return out;
}

/// A list of contact/elevation coats as `[BoxShadow(...), ...]`.
String _coatsExpr(String name, String raw) {
  final specs = _parseShadows(name, raw).where((s) => !s.inset).toList();
  final buf = StringBuffer('[\n');
  for (final s in specs) {
    buf.writeln(
      '    BoxShadow(color: ${s.color}, offset: Offset(0, ${s.dy}), '
      'blurRadius: ${s.blur}, spreadRadius: ${s.spread}),',
    );
  }
  buf.write('  ]');
  return buf.toString();
}

/// An inset lit-edge as a one-sided `Border(...)`.
String _litEdgeExpr(String name, String raw) {
  final s = _parseShadows(name, raw).firstWhere((x) => x.inset);
  final side = s.dy >= 0 ? 'top' : 'bottom';
  return 'Border($side: BorderSide(color: ${s.color}))';
}

/// The lit-edge expression plus its painted level count, computed from the
/// alpha and the surface, never typed.
String _litEdgeWithLevels(String name, String raw, String surfaceRaw) {
  final lit = _parseOklch(name, raw);
  final surface = _parseOklch('surface-1', surfaceRaw);
  final lift = _litLevels(lit, surface);
  final label = lit.l >= 0.9 ? 'white' : 'shade';
  final alpha = lit.a.toStringAsFixed(3);
  return '${_litEdgeExpr(name, raw)}, // $label $alpha, ${lift.abs()} sRGB levels';
}

/// The card's drawn line: a 1px, zero-blur, 1px-spread box-shadow outside the
/// box — the web's `box-shadow: 0 0 0 1px var(--card-line)`, so the content box
/// keeps the web's size (a Border paints inside and shrinks it).
String _cardLineExpr(String name, String raw) =>
    'BoxShadow(color: ${_colorExpr(name, raw)}, spreadRadius: 1)';

/// The accent glow (`0 0 10px 0 <color>`) as a `BoxShadow(color: ..., blurRadius: 10)`.
String _glowExpr(String name, String raw) {
  final s = _parseShadows(name, raw).single;
  return 'BoxShadow(color: ${s.color}, blurRadius: ${s.blur})';
}

String _px(String raw) =>
    '${double.parse(raw.replaceAll('px', '').trim()).round()}';

String _cubic(String raw) {
  final nums = RegExp(r'cubic-bezier\(([^)]*)\)')
      .firstMatch(raw)!
      .group(1)!
      .split(',')
      .map((s) => s.trim())
      .join(', ');
  return 'Cubic($nums)';
}

/// Parses a CSS linear() easing into (xs, ys) stop lists. Only the shape the
/// web css writes is accepted: a bare first and last output (input progress 0
/// and 1) and `<input%> <output>` middle stops with strictly rising inputs.
/// Every other legal linear() form (output-first stops, bare middle outputs,
/// two-input stops) fails the run rather than emitting a wrong curve.
(List<double>, List<double>) _parseLinear(String raw) {
  final inner = RegExp(r'linear\(([^)]*)\)').firstMatch(raw)!.group(1)!.trim();
  final bare = RegExp(r'^-?\d*\.?\d+$');
  final middle = RegExp(r'^(\d*\.?\d+)%\s+(-?\d*\.?\d+)$');
  final xs = <double>[];
  final ys = <double>[];
  final parts = inner.split(',').map((p) => p.trim()).toList();
  for (var i = 0; i < parts.length; i++) {
    final end = i == 0 || i == parts.length - 1;
    if (end && bare.hasMatch(parts[i])) {
      xs.add(i == 0 ? 0 : 1);
      ys.add(double.parse(parts[i]));
      continue;
    }
    final m = end ? null : middle.firstMatch(parts[i]);
    if (m == null) {
      throw FormatException(
        '--press-spring stop ${i + 1} is not ${end ? 'a bare output' : '`<input%> <output>`'}: ${parts[i]}',
      );
    }
    final x = double.parse(m.group(1)!) / 100;
    if (x <= xs.last || x >= 1) {
      throw FormatException(
        '--press-spring stop ${i + 1} input $x does not rise inside (0, 1)',
      );
    }
    xs.add(x);
    ys.add(double.parse(m.group(2)!));
  }
  if (parts.length < 2) {
    throw const FormatException('--press-spring needs at least two stops');
  }
  return (xs, ys);
}

/// Prints a stop as its shortest 6-decimal form (the css carries at most 4
/// decimal places on a percent / 6 on a fraction), so no binary noise lands in
/// the emitted literal.
String _dnum(double x) {
  var s = x.toStringAsFixed(6);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}

String _dlist(List<double> xs) => '[${xs.map(_dnum).join(', ')}]';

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
  String dcolor(String name) => _colorExpr(name, _resolve(d, name, d));
  String lcolor(String name) => _colorExpr(name, _resolve(l, name, d));

  _declared = DeclaredChannels();
  final b = StringBuffer();
  b.writeln('// GENERATED FILE. Do not edit by hand.');
  b.writeln(
    '// Generated by tool/generate_tokens.dart from $cssPath and $cursorPath.',
  );
  b.writeln('// Input sha256: $sha');
  b.writeln('// Cursor input sha256: $cursorSha');
  b.writeln('//');
  b.writeln(
    '// design tokens: dark-first, tone plus measured elevation, hue-280 neutrals.',
  );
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
  b.writeln(
    "import 'package:flutter/foundation.dart' show clampDouble, listEquals, mapEquals;",
  );
  b.writeln("import 'package:flutter/widgets.dart';");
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
    'accent2',
    'success',
    'warning',
    'danger',
    'dangerText',
    'onDanger',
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
  b.writeln();
  b.writeln(
    '  // Claude orange secondary. Once per screen, never on a CTA or a status.',
  );
  decl('Color', 'accent2');
  b.writeln();
  b.writeln("  // The brand mark's ring (the .sona), rose.");
  decl('Color', 'brandRing');
  b.writeln();
  b.writeln('  // Semantic states.');
  for (final f in ['success', 'warning', 'danger', 'onDanger']) {
    decl('Color', f);
  }
  b.writeln(
    '  // The danger label on its own hover and press tint, where one hue would sink it.',
  );
  decl('Color', 'dangerText');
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
    "  /// `buildCloudyTheme(hue:)` adds the wallpaper accent's tiers.",
  );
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
  b.writeln('/// Dark mode (Mocha) is the default.');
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
  b.writeln('  accent2: ${dcolor('accent-2')},');
  b.writeln(
    '  brandRing: ${dcolor('brand-ring')}, // the .sona brand-mark ring',
  );
  b.writeln('  success: ${dcolor('success')},');
  b.writeln('  warning: ${dcolor('warning')},');
  b.writeln('  danger: ${dcolor('danger')},');
  b.writeln('  dangerText: ${dcolor('danger-text')},');
  b.writeln('  onDanger: ${dcolor('on-danger')},');
  b.writeln('  chartSeries: [');
  for (final i in [1, 2, 3, 4]) {
    b.writeln('    ${dcolor('chart-series-$i')},');
  }
  b.writeln('  ],');
  b.writeln('  backdrop: ${dcolor('backdrop')},');
  b.writeln('  elev1: ${_coatsExpr('contact-1', _need(d, 'contact-1'))},');
  b.writeln('  elev2: ${_coatsExpr('contact-2', _need(d, 'contact-2'))},');
  b.writeln(
    '  elevFloat: ${_coatsExpr('elev-float', _need(d, 'elev-float'))},',
  );
  b.writeln(
    '  litEdge: ${_litEdgeWithLevels('lit-1', _need(d, 'lit-1'), _need(d, 'surface-1'))}',
  );
  b.writeln(
    '  litEdge2: ${_litEdgeWithLevels('lit-2', _need(d, 'lit-2'), _need(d, 'surface-1'))}',
  );
  b.writeln(
    '  cardLine: ${_cardLineExpr('card-line', _need(d, 'card-line'))}, // 1px drawn hairline outside the box',
  );
  void glass(Map<String, String> theme, String iconDim) {
    String color(String name) => _colorExpr(name, _resolve(theme, name, d));
    String share(String name) => _shareExpr(name, _resolve(theme, name, d));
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
    for (final (field, token) in [
      ('tintGround', 'tint-ground'),
      ('glassGround', 'glass-ground'),
    ]) {
      b.writeln(
        '  $field: ${_transparentExpr(token, _resolve(theme, token, d))},',
      );
    }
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
  b.writeln('  accent2: ${lcolor('accent-2')},');
  b.writeln(
    '  brandRing: ${lcolor('brand-ring')}, // the .sona brand-mark ring',
  );
  b.writeln('  success: ${lcolor('success')},');
  b.writeln('  warning: ${lcolor('warning')},');
  b.writeln('  danger: ${lcolor('danger')},');
  b.writeln('  dangerText: ${lcolor('danger-text')},');
  b.writeln('  onDanger: ${lcolor('on-danger')},');
  b.writeln('  chartSeries: [');
  for (final i in [1, 2, 3, 4]) {
    b.writeln('    ${lcolor('chart-series-$i')},');
  }
  b.writeln('  ],');
  b.writeln('  backdrop: ${lcolor('backdrop')},');
  b.writeln('  elev1: ${_coatsExpr('contact-1', _need(l, 'contact-1'))},');
  b.writeln('  elev2: ${_coatsExpr('contact-2', _need(l, 'contact-2'))},');
  b.writeln(
    '  elevFloat: ${_coatsExpr('elev-float', _need(l, 'elev-float'))},',
  );
  b.writeln(
    '  litEdge: ${_litEdgeWithLevels('lit-1', _need(l, 'lit-1'), _need(l, 'surface-1'))}',
  );
  b.writeln(
    '  litEdge2: ${_litEdgeWithLevels('lit-2', _need(l, 'lit-2'), _need(l, 'surface-1'))}',
  );
  b.writeln(
    '  cardLine: ${_cardLineExpr('card-line', _need(l, 'card-line'))}, // 1px drawn hairline outside the box',
  );
  glass(l, 'dimLight');
  b.writeln(');');
  b.writeln();

  _emitMix(b);
  emitType(b, d);
  _emitSpace(b, d);
  _emitRadii(b, d);
  _emitControls(b, d);
  _emitLayout(b, d);
  _emitMotion(b, d);
  _emitIcon(b, d, l);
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
    '/// Status and selection mixes. Raw status colours fail 4.5:1 on their own',
  );
  b.writeln(
    '/// 14 percent tints in places, so tag and chip text mixes with the ramp:',
  );
  b.writeln('/// 80/20 dark, 70/30 light. The mix is the shipped form.');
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
    '  // shared 70/30 remix, since accentText alone reads under 4.5:1 there.',
  );
  b.writeln(
    '  // Inside glass it is the re-floored accentText: the remix of the',
  );
  b.writeln(
    '  // re-floored accent with the text falls under 4.5:1 on the light panel.',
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
    '  // Inside a glass surface the quiet fill and the accent line mix opaque',
  );
  b.writeln(
    "  // onto the surface's own tone, as the web glass block does: the fill in",
  );
  b.writeln(
    '  // oklab, the line in sRGB. A translucent fill over glass composites twice',
  );
  b.writeln('  // and drifts with whatever passes behind it.');
  b.writeln('  static Color glassQuiet(CloudyPalette p, Color ground) =>');
  b.writeln('      _oklabMix(p.accent, ground, p.glassQuietShare, p);');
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

/// Writes a tracked style: a comment naming the web [rule] and its [em], then
/// [style] with `letterSpacing` at em x [size] px, the logical px Flutter takes.
void _tracked(
  StringBuffer b,
  String style,
  double em,
  double size,
  String rule,
) {
  b.writeln('  // ${_dnum(em)}em x ${_dnum(size)}px, $rule.');
  b.writeln('$style, letterSpacing: ${_dnum(em * size)});');
}

/// An em length, e.g. `0.09em` -> `0.09`.
double _em(String name, String raw) {
  final m = RegExp(r'^(-?\d*\.?\d+)em$').firstMatch(raw.trim());
  if (m == null) throw FormatException('--$name is not an em length: $raw');
  return double.parse(m.group(1)!);
}

/// Emits `CloudyType`. Each tracking is its web rule's em times the size the
/// style takes, never a typed px.
void emitType(StringBuffer b, Map<String, String> d) {
  // Flutter translation of the web type ladder. Size comes from --t-*; height,
  // weight and tracking port the web rule named beside each tracked step,
  // base ports tokens.css body; xs, sm and md set no single web rule.
  final steps = <(String, String, String, String, (double, String)?)>[
    ('xs', 't-1', '1.4', 'w500', null),
    ('sm', 't-2', '1.5', 'w400', null),
    ('base', 't-3', '1.55', 'w400', null),
    ('md', 't-4', '1.55', 'w400', null),
    ('lg', 't-5', '1.2', 'w500', (-0.01, 'tokens.css h3')),
    ('xl', 't-6', '1.15', 'w600', (-0.02, 'tokens.css h2')),
    (
      'x2l',
      't-7',
      '1.15',
      'w600',
      (-0.025, 'components.css .page-state-title'),
    ),
    ('x3l', 't-8', '1.1', 'w600', (-0.03, 'tokens.css h1')),
    ('x4l', 't-9', '1', 'w600', (-0.045, 'components.css .page-title')),
  ];
  b.writeln(
    '/// Type scale. Sizes port the CSS --t-* scale (logical px); line-heights',
  );
  b.writeln(
    '/// (unitless multipliers) and weights port the web rule each step names, and',
  );
  b.writeln(
    '/// xs, sm and md set no single one. letterSpacing is precomputed em x px at 1.0x;',
  );
  b.writeln(
    '/// [CloudyType.scaled] re-resolves it under a text scale. Styles',
  );
  b.writeln(
    '/// carry no colour; theme.dart applies the tier colour via TextTheme.',
  );
  b.writeln('abstract final class CloudyType {');
  b.writeln("  static const String sansFamily = 'packages/cloudy_xui/Onest';");
  b.writeln(
    "  static const String monoFamily = 'packages/cloudy_xui/JetBrainsMono';",
  );
  b.writeln();
  b.writeln('  // Whole hundreds only; the half-steps are retired.');
  b.writeln('  static const FontWeight w400 = FontWeight.w400;');
  b.writeln('  static const FontWeight w500 = FontWeight.w500;');
  b.writeln('  static const FontWeight w600 = FontWeight.w600;');
  b.writeln();
  b.writeln(
    '  // Equal-width digits for any numeric readout on the proportional sans.',
  );
  b.writeln(
    '  static const List<FontFeature> tnum = [FontFeature.tabularFigures()];',
  );
  b.writeln();
  for (final (name, token, height, weight, track) in steps) {
    final size = _px(_need(d, token));
    final head =
        '  static const TextStyle $name = TextStyle('
        'fontFamily: sansFamily, fontSize: $size, height: $height, fontWeight: $weight';
    if (track == null) {
      b.writeln('$head);');
    } else {
      _tracked(b, head, track.$1, double.parse(size), track.$2);
    }
  }
  b.writeln();
  b.writeln(
    '  // Signature: the 11px tracked caps. Paint it through CloudyLabel, which',
  );
  b.writeln('  // uppercases for the caller. One tracking value, --caps.');
  _tracked(
    b,
    '  static const TextStyle label = TextStyle('
        'fontFamily: sansFamily, fontSize: 11, height: 1.4, fontWeight: w500',
    _em('caps', _need(d, 'caps')),
    11,
    'tokens.css .label',
  );
  b.writeln();
  b.writeln('  // Field labels are sentence case, not caps.');
  b.writeln(
    '  static const TextStyle fieldLabel = TextStyle('
    'fontFamily: sansFamily, fontSize: 12, height: 1.2, fontWeight: w500);',
  );
  b.writeln();
  b.writeln(
    '  // KPI value: mono, tabular. One of two mono-outside-code slots (the other is kbd).',
  );
  // The tile steps to --t-6 under 768px, so the token holds the desktop size.
  final statSize = _px(_need(d, 't-7'));
  _tracked(
    b,
    '  static const TextStyle statValue = TextStyle('
        'fontFamily: monoFamily, fontSize: $statSize, height: 1, fontWeight: w600, '
        'fontFeatures: tnum',
    -0.03,
    double.parse(statSize),
    'components.css .stat-value',
  );
  b.writeln();
  b.writeln(
    '  // Mono numeric text, 400 --t-2/1.4 (components.css .daterange-range,',
  );
  b.writeln(
    "  // .status-legend-count). A web table's numeric cell inherits body's 1.55.",
  );
  b.writeln(
    '  static const TextStyle data = TextStyle('
    'fontFamily: monoFamily, fontSize: 12, height: 1.4, fontWeight: w400, fontFeatures: tnum);',
  );
  b.writeln();
  b.writeln('  // Inline code.');
  b.writeln(
    '  static const TextStyle code = TextStyle('
    'fontFamily: monoFamily, fontSize: 12, height: 1, fontWeight: w400);',
  );
  b.writeln();
  b.writeln('  // Keycap: mono 11px, raised surface, 2px bottom edge.');
  b.writeln(
    '  static const TextStyle kbd = TextStyle('
    'fontFamily: monoFamily, fontSize: 11, height: 1, fontWeight: w500);',
  );
  b.writeln();
  b.writeln(
    '  /// [style] with its tracking re-resolved at the size [textScaler] renders it:',
  );
  b.writeln(
    '  /// the web tracks in em, Flutter scales `fontSize` but not `letterSpacing`.',
  );
  b.writeln(
    '  /// Every package family calls this on a tracked style; call it on your own',
  );
  b.writeln(
    '  /// tracked headings. Material text read off the theme stays unscaled.',
  );
  b.writeln(
    '  static TextStyle scaled(TextStyle style, TextScaler textScaler) {',
  );
  b.writeln('    final tracking = style.letterSpacing;');
  b.writeln('    final size = style.fontSize;');
  b.writeln(
    '    if (tracking == null || size == null || size == 0) return style;',
  );
  b.writeln(
    '    return style.copyWith(letterSpacing: tracking / size * textScaler.scale(size));',
  );
  b.writeln('  }');
  b.writeln('}');
  b.writeln();
}

void _emitSpace(StringBuffer b, Map<String, String> d) {
  b.writeln('/// 4px spacing grid.');
  b.writeln('abstract final class CloudySpace {');
  const steps = [
    ('s0', '0'),
    ('s1', '1'),
    ('s2', '2'),
    ('s3', '3'),
    ('s4', '4'),
    ('s5', '5'),
    ('s6', '6'),
    ('s8', '8'),
    ('s10', '10'),
    ('s12', '12'),
    ('s16', '16'),
    ('s20', '20'),
  ];
  for (final (name, num) in steps) {
    b.writeln('  static const double $name = ${_px(_need(d, 'space-$num'))};');
  }
  b.writeln('}');
  b.writeln();
}

void _emitRadii(StringBuffer b, Map<String, String> d) {
  b.writeln(
    '/// Corner radii. 10 is the default; sharp 0 is the opt-in variant.',
  );
  b.writeln('abstract final class CloudyRadii {');
  b.writeln(
    '  static const double r1 = ${_px(_need(d, 'r-1'))}; // controls, default',
  );
  b.writeln(
    '  static const double r2 = ${_px(_need(d, 'r-2'))}; // cards, menus, modals, sheets',
  );
  b.writeln('  static const double sharp = 0; // opt-in only');
  b.writeln(
    '  static const double pill = ${_px(_need(d, 'r-pill'))}; // tags, avatars, toggle tracks only',
  );
  b.writeln();
  b.writeln(
    '  static const BorderRadius all = BorderRadius.all(Radius.circular(r1));',
  );
  b.writeln(
    '  static const BorderRadius allR2 = BorderRadius.all(Radius.circular(r2));',
  );
  b.writeln(
    '  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));',
  );
  b.writeln('}');
  b.writeln();
}

void _emitControls(StringBuffer b, Map<String, String> d) {
  b.writeln(
    '/// Control height ladder and the tap floor. Buttons and inputs share it.',
  );
  b.writeln('abstract final class CloudyControls {');
  b.writeln('  static const double sm = ${_px(_need(d, 'ctl-sm'))};');
  b.writeln('  static const double md = ${_px(_need(d, 'ctl'))};');
  b.writeln(
    '  static const double lg = ${_px(_need(d, 'ctl-lg'))}; // the tap floor',
  );
  b.writeln('  static const double minTarget = ${_px(_need(d, 'ctl-lg'))};');
  b.writeln('}');
  b.writeln();
}

void _emitLayout(StringBuffer b, Map<String, String> d) {
  b.writeln('/// The page column. A full-bleed bar holds its content to');
  b.writeln(
    "/// pageW - 2 * CloudySpace.s8, the column minus the page's gutter.",
  );
  b.writeln('abstract final class CloudyLayout {');
  b.writeln('  static const double pageW = ${_px(_need(d, 'page-w'))};');
  b.writeln('}');
  b.writeln();
}

void _emitMotion(StringBuffer b, Map<String, String> d) {
  double ms(String name) =>
      double.parse(_need(d, name).replaceAll('ms', '').trim());
  final tint = ms('dur-tint');
  final near = ms('dur-near');
  final far = ms('dur-far');
  final cross = ms('dur-cross');
  final slide = ms('dur-slide');
  final stagger = ms('stagger');
  final press = ms('press-dur');
  final (pressXs, pressYs) = _parseLinear(_need(d, 'press-spring'));
  b.writeln(
    '/// Motion. Durations and easing port 1:1 from the CSS. Duration follows',
  );
  b.writeln(
    '/// distance: tint (no travel), near (under 12px), far (a panel), cross',
  );
  b.writeln('/// (the viewport), slide (indicators only). Exits run at 0.6x.');
  b.writeln('abstract final class CloudyMotion {');
  b.writeln(
    '  static const Duration tint = Duration(milliseconds: ${tint.round()}); // colour, opacity, border',
  );
  b.writeln(
    '  static const Duration near = Duration(milliseconds: ${near.round()}); // toasts, popovers, tooltips',
  );
  b.writeln(
    '  static const Duration far = Duration(milliseconds: ${far.round()}); // sheets, panels',
  );
  b.writeln(
    '  static const Duration cross = Duration(milliseconds: ${cross.round()}); // drawer across the viewport',
  );
  b.writeln(
    '  static const Duration slide = Duration(milliseconds: ${slide.round()}); // sliding indicators',
  );
  b.writeln(
    '  static const Duration outTint = Duration(milliseconds: ${(tint * 0.6).round()});',
  );
  b.writeln(
    '  static const Duration outNear = Duration(milliseconds: ${(near * 0.6).round()});',
  );
  b.writeln(
    '  static const Duration outFar = Duration(milliseconds: ${(far * 0.6).round()});',
  );
  b.writeln(
    '  static const Duration stagger = Duration(milliseconds: ${stagger.round()}); // per item, capped at six',
  );
  b.writeln();
  b.writeln(
    '  static const Cubic standard = ${_cubic(_need(d, 'ease'))}; // state changes, exits',
  );
  b.writeln(
    '  static const Cubic easeOut = ${_cubic(_need(d, 'ease-out'))}; // entrances, arrivals',
  );
  b.writeln(
    '  static const Cubic slideCurve = Cubic(0, 0.85, 0.35, 1); // the inks',
  );
  b.writeln(
    '  static const Duration press = Duration(milliseconds: ${press.round()}); // the jelly press settle',
  );
  b.writeln('  static const Curve pressSpring = _LinearCurve(');
  b.writeln('    ${_dlist(pressXs)},');
  b.writeln('    ${_dlist(pressYs)},');
  b.writeln('  );');
  b.writeln(
    '  // The press scales from components.css (.btn/.tab-box): :active',
  );
  b.writeln(
    '  // scale(1.05, 0.90) flattens wider and shorter on the spring, :hover',
  );
  b.writeln(
    '  // scale(1.03) grows fine-pointer only. Only the transform moves on the',
  );
  b.writeln("  // spring; task 3's widgets read these.");
  b.writeln('  static const double pressScaleX = 1.05;');
  b.writeln('  static const double pressScaleY = 0.90;');
  b.writeln('  static const double hoverScale = 1.03;');
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// A piecewise-linear [Curve] through the CSS linear() stops, so the press',
  );
  b.writeln(
    '/// spring reproduces the web easing exactly; between stops the value lerps.',
  );
  b.writeln('class _LinearCurve extends Curve {');
  b.writeln('  const _LinearCurve(this._xs, this._ys);');
  b.writeln();
  b.writeln('  final List<double> _xs;');
  b.writeln('  final List<double> _ys;');
  b.writeln();
  b.writeln('  @override');
  b.writeln('  double transformInternal(double t) {');
  b.writeln(
    '    // Curve.transform returns t exactly at 0 and 1 and asserts it lies in',
  );
  b.writeln('    // [0, 1]; the first and last x are 0 and 1.');
  b.writeln('    var i = 0;');
  b.writeln('    while (i < _xs.length - 2 && t > _xs[i + 1]) {');
  b.writeln('      i++;');
  b.writeln('    }');
  b.writeln('    final span = _xs[i + 1] - _xs[i];');
  b.writeln('    return _ys[i] + (_ys[i + 1] - _ys[i]) * (t - _xs[i]) / span;');
  b.writeln('  }');
  b.writeln('}');
  b.writeln();
}

void _emitIcon(StringBuffer b, Map<String, String> d, Map<String, String> l) {
  double dim(String v) => double.parse(v.trim());
  b.writeln(
    '/// A dimmed icon is a graphic against its surface. Light has less room',
  );
  b.writeln('/// under a dim, so it lifts to 0.9; dark keeps 0.7.');
  b.writeln('abstract final class CloudyIconDim {');
  b.writeln('  static const double dimDark = ${dim(_need(d, 'icon-dim'))};');
  b.writeln('  static const double dimLight = ${dim(_need(l, 'icon-dim'))};');
  b.writeln(
    "  // A glass surface's dim, both themes: components.css's glass block lifts",
  );
  b.writeln('  // it to hold the 3:1 graphics floor on the translucent panel.');
  b.writeln('  static const double glass = 0.9;');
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
  double lv(Map<String, String> m, String name) =>
      _parseOklch(name, _resolve(m, name, d)).l;
  double cv(Map<String, String> m, String name) =>
      _parseOklch(name, _resolve(m, name, d)).c;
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
  b.writeln('  final (r, g, b) = _oklabToLinear(l, a, bb);');
  b.writeln(
    '  return Color.fromARGB(255, _srgbLevel(r), _srgbLevel(g), _srgbLevel(b));',
  );
  b.writeln('}');
  b.writeln();
  b.writeln('/// OKLab -> linear-light sRGB, unclipped.');
  b.writeln(
    '(double, double, double) _oklabToLinear(double l, double a, double bb) {',
  );
  b.writeln('  final lp = l + 0.3963377774 * a + 0.2158037573 * bb;');
  b.writeln('  final mp = l - 0.1055613458 * a - 0.0638541728 * bb;');
  b.writeln('  final sp = l - 0.0894841775 * a - 1.2914855480 * bb;');
  b.writeln('  final lm = lp * lp * lp;');
  b.writeln('  final mm = mp * mp * mp;');
  b.writeln('  final sm = sp * sp * sp;');
  b.writeln('  return (');
  b.writeln('    4.0767416621 * lm - 3.3077115913 * mm + 0.2309699292 * sm,');
  b.writeln('    -1.2684380046 * lm + 2.6097574011 * mm - 0.3413193965 * sm,');
  b.writeln('    -0.0041960863 * lm - 0.7034186147 * mm + 1.7076147010 * sm,');
  b.writeln('  );');
  b.writeln('}');
  b.writeln();
  b.writeln(
    'int _srgbLevel(double lin) => (_srgbEncode(lin.clamp(0.0, 1.0)) * 255).round();',
  );
  b.writeln();
  b.writeln(
    '/// The sRGB transfer function, extended past 0..1 by its odd mirror as CSS',
  );
  b.writeln('/// Color 4 does for a declared out-of-gamut channel.');
  b.writeln('double _srgbEncode(double lin) {');
  b.writeln('  final v = lin.abs();');
  b.writeln(
    '  final e = v <= 0.0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - 0.055;',
  );
  b.writeln('  return lin < 0 ? -e : e;');
  b.writeln('}');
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
  b.writeln('  final (_, a, bb) = _colorToOklab(color);');
  b.writeln('  return math.atan2(bb, a) * 180 / math.pi;');
  b.writeln('}');
  b.writeln();
  b.writeln('(double, double, double) _colorToOklab(Color color) {');
  b.writeln('  final r = _linearize(color.r);');
  b.writeln('  final g = _linearize(color.g);');
  b.writeln('  final b = _linearize(color.b);');
  b.writeln(
    '  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;',
  );
  b.writeln(
    '  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;',
  );
  b.writeln(
    '  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;',
  );
  b.writeln('  final lp = math.pow(l, 1 / 3);');
  b.writeln('  final mp = math.pow(m, 1 / 3);');
  b.writeln('  final sp = math.pow(s, 1 / 3);');
  b.writeln('  return (');
  b.writeln('    0.2104542553 * lp + 0.793617785 * mp - 0.0040720468 * sp,');
  b.writeln('    1.9779984951 * lp - 2.428592205 * mp + 0.4505937099 * sp,');
  b.writeln('    0.0259040371 * lp + 0.7827717662 * mp - 0.808675766 * sp,');
  b.writeln('  );');
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// CSS `color-mix(in oklab, x share, y)` for two opaque colours, each token',
  );
  b.writeln('/// on its declared channels in [p], clipped once at the end.');
  b.writeln(
    'Color _oklabMix(Color x, Color y, double share, CloudyPalette p) {',
  );
  b.writeln('  final (xl, xa, xb) = _colorToOklab(_declaredIn(x, p));');
  b.writeln('  final (yl, ya, yb) = _colorToOklab(_declaredIn(y, p));');
  b.writeln('  return _oklabToColor(');
  b.writeln('    yl + (xl - yl) * share,');
  b.writeln('    ya + (xa - ya) * share,');
  b.writeln('    yb + (xb - yb) * share,');
  b.writeln('  );');
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// CSS `color-mix(in srgb, x share, y)` as Chrome paints it: each token on',
  );
  b.writeln(
    '/// its declared channels in [p] ([_declaredIn]), the result clipped once',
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
  b.writeln('  final dx = _declaredIn(x, p);');
  b.writeln('  final dy = _declaredIn(y, p);');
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
    '/// [c] on its declared channels when [p] declares its ARGB and [c] is',
  );
  b.writeln(
    '/// exactly that 8-bit colour, else [c]. A declared channel can sit outside',
  );
  b.writeln('/// 0..1: only a mix holds one, and clips.');
  b.writeln('Color _declaredIn(Color c, CloudyPalette p) {');
  b.writeln('  final argb = c.toARGB32();');
  b.writeln('  final d = p.declared[argb];');
  b.writeln('  if (d == null || c != Color(argb)) return c;');
  b.writeln(
    '  return Color.from(alpha: c.a, red: d.r, green: d.g, blue: d.b);',
  );
  b.writeln('}');
  b.writeln();
  b.writeln(
    '/// The sRGB transfer function inverted, extended past 0..1 by its odd',
  );
  b.writeln(
    '/// mirror as CSS Color 4 does for a declared out-of-gamut channel.',
  );
  b.writeln('double _linearize(double v) {');
  b.writeln('  final a = v.abs();');
  b.writeln('  final l = a <= 0.04045');
  b.writeln('      ? a / 12.92');
  b.writeln('      : math.pow((a + 0.055) / 1.055, 2.4).toDouble();');
  b.writeln('  return v < 0 ? -l : l;');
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
    '    final (r, g, b) = _oklabToLinear(l, c * math.cos(rad), c * math.sin(rad));',
  );
  b.writeln(
    '    return CloudyChannels(_srgbEncode(r), _srgbEncode(g), _srgbEncode(b));',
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
