// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The generator refuses a cursor-input colour token it does not know, exactly
// as it refuses one in tokens.css: a web change that adds one fails the re-port
// (exit 66) until the generator lands or skips it. Every run here stops before
// anything is written: one that reaches the write fails there. The table of
// declared channels both palettes carry as `declared` is pinned on its own.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/generate_tokens.dart' as generator;

// The theme blocks of the web cursor-v1.css, copied verbatim.
const _cursorBlocks = '''
:root {
  --cursor-comet: oklch(0.76 0.110 238);   /* 6.48:1 on --surface-1 */
  --cursor-halo-ink: oklch(0.88 0.07 238);
  --cursor-halo-peak: 0.08;
  --cursor-halo-blend: screen;
}
[data-theme="light"] {
  --cursor-comet: oklch(0.50 0.130 238);   /* 5.06:1 on --bg */
  --cursor-halo-ink: oklch(0.89 0.07 238);
  --cursor-halo-peak: 0.40;
  --cursor-halo-blend: darken;
}
''';

// A tokens.css with no light block: the run refuses it with 65 once the
// cursor input passes, so a 66 can only come from the cursor input.
const _tokensWithoutLight = ':root { --bg: oklch(0.255 0.024 280); }\n';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cloudy_xui_generate_tokens');
    File('${dir.path}/tokens.css').writeAsStringSync(_tokensWithoutLight);
    addTearDown(() {
      exitCode = 0;
      dir.deleteSync(recursive: true);
    });
  });

  int run(String cursorCss) {
    final cursor = File('${dir.path}/cursor.css')..writeAsStringSync(cursorCss);
    exitCode = 0;
    IOOverrides.runZoned(
      () => generator.main(['${dir.path}/tokens.css', cursor.path]),
      createFile: (path) => path == 'lib/src/tokens.dart'
          ? throw StateError('the run went on to write $path')
          : Zone.root.run(() => File(path)),
    );
    return exitCode;
  }

  test('the known cursor tokens pass on to the tokens.css checks', () {
    expect(run(_cursorBlocks), 65);
  });

  test('every colour the port neither lands nor skips is named, however the '
      'web writes it, and nothing else is', () {
    File('${dir.path}/tokens.css').writeAsStringSync('''
:root {
  --bg: oklch(0.255 0.024 280);
  --glass-quiet: oklch(0.5 0 0);
  --glass-line: oklch(0.5 0 0);
  --elev-2: var(--lit-2), var(--contact-2);
  --zz-outline: 0 0 0 2px var(--bg), 6px 6px 0 2px var(--bg);
  --zz-hex: 0 1px 2px #0006;
  --zz-named: linear-gradient(white, var(--dur));
  --zz-light-only: none;
  --cursor-comet: oklch(0.5 0.1 238);
  --dur: 120ms;
  --dur-out: calc(var(--dur) * 0.6);
  --font: "Red Hat", var(--dur), monospace;
  --zz-last: oklch(0.5 0 0)
}
[data-theme="light"] { --zz-light-only: oklch(0.5 0 0); }
@media (prefers-contrast: more) {
  :root{ --bg: oklch(0 0 0); --dur: 0ms; }
}
''');
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 66);
    expect(
      err.text,
      'colour custom properties neither landed nor skipped:\n'
      '  --glass-quiet\n'
      '  --glass-line\n'
      '  --elev-2\n'
      '  --zz-outline\n'
      '  --zz-hex\n'
      '  --zz-named\n'
      '  --cursor-comet\n'
      '  --zz-last\n'
      '  --zz-light-only\n'
      '  --bg, declared in @media (prefers-contrast: more) :root\n',
    );
  });

  test('a skip row for a colour the web no longer declares stops the run', () {
    // Left in place, the row would hide that colour if the web brought it back.
    // This input declares every colour the emitter reads and one skipped one.
    final css = StringBuffer(':root {\n');
    _colours.forEach((name, value) => css.writeln('  --$name: $value;'));
    css
      ..writeln('  --fur: oklch(0.5 0.1 238);\n}')
      ..writeln('[data-theme="light"] { --bg: oklch(0.5 0.1 238); }');
    File('${dir.path}/tokens.css').writeAsStringSync('$css');
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 66);
    expect(
      err.text,
      contains('  --ground is in _skip, but the web declares no such colour\n'),
    );
    expect(err.text, isNot(contains('--fur')));
  });

  group('the value of a landed token', () {
    const coat = '0 1px 2px -1px oklch(0.1 0.02 268 / 0.5)';
    const edge = 'inset 0 1px 0 0 oklch(1 0 0 / 0.1)';
    const glow = '0 0 10px 0 oklch(0.5 0.1 238 / 0.5)';
    for (final (name, value) in [
      ('contact-1', 'var(--contact-2)'),
      ('contact-1', '$coat, 0 2px 4px oklch(0.1 0.02 268)'),
      ('contact-1', '$coat, inset $coat'),
      ('elev-float', 'var(--lit-1), $coat'),
      ('lit-1', '$edge, $edge'),
      ('lit-1', 'inset 0 2px 0 0 oklch(1 0 0 / 0.1)'),
      ('accent-glow', 'var(--accent-line)'),
      ('accent-glow', '$glow, $glow'),
      ('accent-glow', '0 0 10px 4px oklch(0.5 0.1 238 / 0.5)'),
      ('accent', 'light-dark(oklch(0.5 0.1 238), oklch(0.7 0.1 238))'),
      ('backdrop', 'oklch(0.16 0.02 268 / 1.5)'),
    ]) {
      test('fails when the port cannot draw it whole, --$name: $value', () {
        expect(
          () => _emit({name: value}),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              allOf(startsWith('--$name '), endsWith(': $value')),
            ),
          ),
        );
      });
    }

    test("keeps a coat's sideways and half-pixel offsets, and every coat after "
        'the lit edge --elev-float opens with', () {
      final out = _emit({
        'contact-1': '2px 5.5px 2px -1px oklch(0.1 0.02 268 / 0.5)',
        'elev-float': 'var(--lit-2), $coat',
      });
      expect(RegExp(r'offset: Offset\(.*').allMatches(out).map((m) => m[0]), [
        for (var theme = 0; theme < 2; theme++) ...[
          'offset: Offset(2, 5.5), blurRadius: 2, spreadRadius: -1),',
          'offset: Offset(0, 1), blurRadius: 2, spreadRadius: -1),',
          'offset: Offset(0, 1), blurRadius: 2, spreadRadius: -1),',
        ],
      ]);
    });
  });

  test('an unknown --cursor-* colour exits 66', () {
    final unknown = _cursorBlocks.replaceFirst(
      '  --cursor-halo-blend: screen;\n',
      '  --cursor-halo-blend: screen;\n'
          '  --cursor-glow: oklch(0.80 0.10 238);\n',
    );
    expect(unknown, isNot(_cursorBlocks));
    expect(run(unknown), 66);
  });

  test('a cursor input with no comet fails naming --cursor-comet', () {
    // The shape of the web's cursor.css (v3): its own trail tokens and no
    // comet or halo. The port draws v1's trail, so the run must name the
    // missing comet, the token the caller has to go find, rather than only
    // list v3's tokens as unknown.
    const v3 =
        ':root {\n'
        '  --cursor-lit: oklch(0.90 0.080 238);\n'
        '  --cursor-glow-blend: screen;\n'
        '}\n'
        '[data-theme="light"] {\n'
        '  --cursor-lit: oklch(0.60 0.080 238);\n'
        '  --cursor-glow-blend: darken;\n'
        '}\n';
    final err = _Capture();
    final code = IOOverrides.runZoned(() => run(v3), stderr: () => err);
    expect(code, isNot(0));
    expect(err.text, contains('--cursor-comet'));
  });

  group('the declared-channel table', () {
    test('keeps an out-of-gamut channel unclipped and unrounded', () {
      // An accent out of sRGB, oklch(0.55 0.140 238): red -39.61, green 122.33,
      // blue 184.71 of 255 in CSS Color 4's extended sRGB (an independent
      // python of the same conversion); its painted hex is #007AB9.
      final b = StringBuffer();
      generator.DeclaredChannels()
        ..add(
          'text',
          0xFF2B2D38,
          generator.declaredSrgb(generator.Oklch(0.300, 0.020, 275)),
        )
        ..add(
          'accent',
          0xFF007AB9,
          generator.declaredSrgb(generator.Oklch(0.55, 0.140, 238)),
        )
        ..emit(b);
      expect(
        b.toString(),
        '  0xFF007AB9: CloudyChannels(-0.155345, 0.479738, 0.724347),\n'
        '  0xFF2B2D38: CloudyChannels(0.167377, 0.177152, 0.219827),\n',
      );
    });

    test('takes one hex twice only when both declare the same channels', () {
      // Two tokens on one oklch, #77CFFF painted.
      const declared = [0.467933, 0.811034, 1.027006];
      final table = generator.DeclaredChannels()
        ..add('accent-hover', 0xFF77CFFF, declared)
        ..add('accent-text', 0xFF77CFFF, declared);
      expect(
        () => table.add('zz-probe', 0xFF77CFFF, [0.467933, 0.811034, 1.02]),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            '--zz-probe and --accent-hover both paint 0xFF77CFFF but declare '
                '(0.467933, 0.811034, 1.02) and '
                '(0.467933, 0.811034, 1.027006)',
          ),
        ),
      );
    });
  });

  test('a cursor :root missing trail tokens names each of them', () {
    final partial = _cursorBlocks
        .replaceFirst('  --cursor-halo-peak: 0.08;\n', '')
        .replaceFirst('  --cursor-halo-blend: screen;\n', '');
    expect(partial.split('\n').length, _cursorBlocks.split('\n').length - 2);
    final err = _Capture();
    final code = IOOverrides.runZoned(() => run(partial), stderr: () => err);
    expect(code, 65);
    expect(
      err.text,
      '${dir.path}/cursor.css :root lacks the cursor tokens the port reads:\n'
      '  --cursor-halo-peak\n'
      '  --cursor-halo-blend\n'
      "the port draws v1's comet and halo, which the web's cursor-v1.css "
      'declares\n',
    );
  });

  test('a cursor light block leaning on :root passes the cursor checks', () {
    final inherits = _cursorBlocks.replaceFirst(
      '  --cursor-halo-blend: darken;\n',
      '',
    );
    expect(inherits.split('\n').length, _cursorBlocks.split('\n').length - 1);
    final err = _Capture();
    final code = IOOverrides.runZoned(() => run(inherits), stderr: () => err);
    expect(code, 65);
    expect(err.text, 'missing :root or [data-theme="light"] block\n');
  });

  test('the light trail takes a token its block leaves out from :root', () {
    // v1 without the light --cursor-halo-blend: getComputedStyle reads :root's
    // screen in light too.
    final b = StringBuffer();
    generator.emitCursor(
      b,
      {
        'cursor-comet': 'oklch(0.76 0.110 238)',
        'cursor-halo-ink': 'oklch(0.88 0.07 238)',
        'cursor-halo-peak': '0.08',
        'cursor-halo-blend': 'screen',
      },
      {
        'cursor-comet': 'oklch(0.50 0.130 238)',
        'cursor-halo-ink': 'oklch(0.89 0.07 238)',
        'cursor-halo-peak': '0.40',
      },
    );
    final light = RegExp(
      r'const CloudyCursor cloudyCursorLight = CloudyCursor\(([^;]*)\);',
    ).firstMatch(b.toString())!.group(1)!;
    expect(light, contains('  haloBlend: BlendMode.screen,\n'));
    expect(light, contains('  haloPeak: 0.4,\n'));
  });

  test('a tokens.css missing a token the emitter reads names it', () {
    File('${dir.path}/tokens.css').writeAsStringSync(_tokensToAccentGlow());
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 65);
    expect(
      err.text,
      '${dir.path}/tokens.css :root declares no --accent-glow\n',
    );
  });

  test('a palette colour missing from tokens.css names it', () {
    // --well is the first colour the palette resolves through its alias
    // chain, before any direct read.
    File('${dir.path}/tokens.css')
        .writeAsStringSync(_tokensToAccentGlow(without: 'well'));
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 65);
    expect(err.text, '${dir.path}/tokens.css :root declares no --well\n');
  });

  test('a size, corner, type or motion change in the web moves no output', () {
    final colours = _emit(const {});
    expect(colours, contains('const CloudyPalette cloudyMocha'));
    expect(
      _emit(const {
        'ctl': '99px',
        'r-1': '3px',
        't-3': '21px',
        'press-dur': '150ms',
        'press-spring': 'var(--ease-out)',
      }),
      colours,
    );
  });

  test('a mix in a colour space the port does not read fails naming it', () {
    // Read as oklch, an oklab mix would land a colour the web never paints.
    File('${dir.path}/tokens.css').writeAsStringSync(
      _tokensToAccentGlow(
        accentQuiet: 'color-mix(in oklab, var(--accent) 16%, var(--surface-1))',
      ),
    );
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 67);
    expect(err.text, startsWith('--accent-quiet is not a mix the port reads'));
  });
}

/// The output for [_colours] with [changed] laid over them, in both themes.
String _emit(Map<String, String> changed) => generator.emit(
  {..._colours, ...changed},
  const {},
  'tokens.css',
  'sha',
  cursorDark: _cursor,
  cursorLight: const {},
  cursorPath: 'cursor-v1.css',
  cursorSha: 'sha',
);

const _cursor = {
  'cursor-comet': 'oklch(0.76 0.110 238)',
  'cursor-halo-ink': 'oklch(0.88 0.07 238)',
  'cursor-halo-peak': '0.08',
  'cursor-halo-blend': 'screen',
};

/// Every colour declaration the emitter reads, and nothing else.
final Map<String, String> _colours = {
  for (final name in [
    ..._scalars,
    ...['eye', 'ink-on-eye', 'ink', 'cel', 'accent-2', 'brand-ring'],
    ...['success', 'warning', 'danger', 'danger-text', 'on-danger'],
    ...['success-quiet', 'warning-quiet', 'danger-quiet', 'on-accent'],
    'focus-ring',
    for (var i = 1; i <= 4; i++) 'chart-series-$i',
    ...['backdrop', 'card-line', 'glass-bar-tint', 'glass-tint'],
    ...['glass-text-2', 'glass-dim', 'glass-danger', 'glass-danger-text'],
    ...['glass-disabled', 'glass-edge', 'glass-series-1', 'glass-series-2'],
    ...['glass-accent-text', 'glass-accent'],
    for (final hue in [
      ...['rosewater', 'flamingo', 'pink', 'mauve', 'red', 'maroon', 'peach'],
      ...['yellow', 'green', 'teal', 'sky', 'sapphire', 'blue', 'lavender'],
      ...['rust', 'javascript', 'typescript', 'python', 'csharp', 'java'],
      ...['go', 'html', 'css', 'shell', 'php', 'kotlin', 'qml', 'c', 'cpp'],
      ...['vue', 'svelte', 'lua', 'nix', 'dockerfile', 'makefile'],
    ])
      'cat-$hue',
  ])
    name: 'oklch(0.5 0.1 238)',
  'accent-glow': '0 0 10px 0 oklch(0.5 0.1 238 / 0.5)',
  'contact-1': '0 1px 2px -1px oklch(0.1 0.02 268 / 0.5)',
  'contact-2': '0 1px 2px -1px oklch(0.1 0.02 268 / 0.5)',
  'elev-float': '0 2px 4px -1px oklch(0.1 0.02 268 / 0.5)',
  'lit-1': 'inset 0 1px 0 0 oklch(1 0 0 / 0.1)',
  'lit-2': 'inset 0 1px 0 0 oklch(1 0 0 / 0.1)',
  'glass-ground': 'transparent',
  'glass-quiet-share': '16%',
  'glass-line-share': '38%',
};

/// The colours the dark palette reads before --accent-glow, in order.
const _scalars = [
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
];

/// A tokens.css declaring every token the dark palette reads before
/// --accent-glow (but [without]), so a run reaches that read. [accentQuiet]
/// takes the place of --accent-quiet's plain colour.
String _tokensToAccentGlow({String? without, String? accentQuiet}) {
  final tokens = StringBuffer(':root {\n');
  for (final name in _scalars) {
    if (name == without) continue;
    final value = name == 'accent-quiet' ? accentQuiet : null;
    tokens.writeln('  --$name: ${value ?? 'oklch(0.5 0.1 238)'};');
  }
  tokens.writeln('}\n[data-theme="light"] { --bg: oklch(0.955 0.006 275); }');
  return tokens.toString();
}

/// A stderr that keeps what the generator writes.
class _Capture implements Stdout {
  final StringBuffer _buffer = StringBuffer();

  String get text => _buffer.toString();

  @override
  void writeln([Object? object = '']) => _buffer.writeln(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
