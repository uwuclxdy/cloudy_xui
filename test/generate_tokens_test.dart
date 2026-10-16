// The generator refuses a cursor.css colour token it does not know, exactly as
// it refuses one in tokens.css: a web change that adds one fails the re-port
// (exit 66) until the generator lands or skips it. Every run here stops before
// anything is written, and lib/src/tokens.dart is checked unchanged. The table
// of declared channels the emitted mixes read is pinned on its own.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/generate_tokens.dart' as generator;

// The theme blocks of the web cursor.css, copied verbatim.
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
  late List<int> tokensBefore;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cloudy_xui_generate_tokens');
    File('${dir.path}/tokens.css').writeAsStringSync(_tokensWithoutLight);
    tokensBefore = File('lib/src/tokens.dart').readAsBytesSync();
    addTearDown(() {
      exitCode = 0;
      dir.deleteSync(recursive: true);
    });
  });

  int run(String cursorCss) {
    final cursor = File('${dir.path}/cursor.css')..writeAsStringSync(cursorCss);
    exitCode = 0;
    generator.main(['${dir.path}/tokens.css', cursor.path]);
    expect(File('lib/src/tokens.dart').readAsBytesSync(), tokensBefore);
    return exitCode;
  }

  test('the known cursor tokens pass on to the tokens.css checks', () {
    expect(run(_cursorBlocks), 65);
  });

  test('a retired glass token the web no longer ships is not skipped', () {
    // --glass-quiet and --glass-line were skip rows for web tokens that no
    // longer exist; a web change bringing one back must fail the re-port, not
    // pass silently. --zz-probe makes the run stop at discovery either way.
    const retired =
        ':root {\n'
        '  --glass-quiet: oklch(0.5 0 0);\n'
        '  --glass-line: oklch(0.5 0 0);\n'
        '  --zz-probe: oklch(0.5 0 0);\n'
        '}\n'
        '[data-theme="light"] { --bg: oklch(0.955 0.006 275); }\n';
    File('${dir.path}/tokens.css').writeAsStringSync(retired);
    final err = _Capture();
    final code = IOOverrides.runZoned(
      () => run(_cursorBlocks),
      stderr: () => err,
    );
    expect(code, 66);
    expect(err.text, contains('  --glass-quiet\n'));
    expect(err.text, contains('  --glass-line\n'));
    expect(err.text, contains('  --zz-probe\n'));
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

  test('every CloudyType tracking is its web em times the size it takes', () {
    // Sizes off the web's on purpose (a typed px cannot pass), the em from
    // each style's web rule: h3 -0.01, h2 -0.02, .page-state-title -0.025,
    // h1 -0.03, .page-title -0.045, .stat-value -0.03 (--t-7), and --caps on
    // .label's 11px. --t-N is 10N px here, so by hand: 50 x -0.01, 60 x
    // -0.02, 70 x -0.025, 80 x -0.03, 90 x -0.045, 70 x -0.03, 11 x 0.1.
    final d = {
      for (var i = 1; i <= 9; i++) 't-$i': '${10 * i}px',
      'caps': '0.1em',
    };
    final b = StringBuffer();
    generator.emitType(b, d);
    final tracking = {
      for (final m in RegExp(
        r'static const TextStyle (\w+) = TextStyle\(([^;]*)\);',
      ).allMatches(b.toString()))
        m.group(1)!: RegExp(r'letterSpacing: (-?[\d.]+)')
            .firstMatch(m.group(2)!)
            ?.group(1),
    };
    expect(tracking, {
      'xs': null,
      'sm': null,
      'base': null,
      'md': null,
      'lg': '-0.5',
      'xl': '-1.2',
      'x2l': '-1.75',
      'x3l': '-2.4',
      'x4l': '-4.05',
      'label': '1.1',
      'fieldLabel': null,
      'statValue': '-2.1',
      'data': null,
      'code': null,
      'kbd': null,
    });
  });

  test('a --caps that is no em length fails the run', () {
    final d = {
      for (var i = 1; i <= 9; i++) 't-$i': '${10 * i}px',
      'caps': '1px',
    };
    expect(
      () => generator.emitType(StringBuffer(), d),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          '--caps is not an em length: 1px',
        ),
      ),
    );
  });

  group('the declared-channel table', () {
    test('keeps an out-of-gamut channel unclipped and unrounded', () {
      // Light --accent, oklch(0.55 0.140 238): red -39.61, green 122.33,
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
        '  0xFF007AB9: (-0.155345, 0.479738, 0.724347),\n'
        '  0xFF2B2D38: (0.167377, 0.177152, 0.219827),\n',
      );
    });

    test('takes one hex twice only when both declare the same channels', () {
      // Dark --accent-hover and --accent-text are one oklch, #77CFFF painted.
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
