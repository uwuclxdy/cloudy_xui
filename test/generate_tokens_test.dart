// The generator refuses a cursor.css colour token it does not know, exactly as
// it refuses one in tokens.css: a web change that adds one fails the re-port
// (exit 66) until the generator lands or skips it. Every run here stops before
// anything is written, and lib/src/tokens.dart is checked unchanged.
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
