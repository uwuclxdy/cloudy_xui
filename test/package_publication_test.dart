// What a public Apache-2.0 release promises: the root LICENSE is the
// canonical Apache-2.0 text, the README and pubspec carry the published
// metadata, and no tracked text file names an internal tool, a private path,
// a private project or the gitignored docs.
//
// ignore_for_file: no_adjacent_strings_in_list
// Each banned spelling is split into parts: a contiguous copy in this file
// would make the guard fail on itself.
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// SHA-256 of the canonical Apache-2.0 text (spdx-license-list, 10280 B).
const _apacheSha =
    '074e6e32c86a4c0ef8b3ed25b721ca23aca83df277cd88106ef7177c354615ff';

/// The spellings no tracked text file may hold.
const _banned = <String>[
  'cloudy'
      '-ui',
  'claude'
      '-design',
  'cl'
      'auth',
  '/'
      'home'
      '/',
  '.'
      'agents',
  '.'
      'claude'
      '/',
  'decisions'
      '.md',
  'SKILL'
      '.md',
  'orches'
      'trator',
  'docs'
      '/',
];

/// The shapes a spec's check or task id takes in a tracked line, delimited
/// from the hyphens of an interface file's generated ids (`hz9-B4-Xy5`).
const _specIds = <String>[
  r"(^|[^-0-9A-Za-z])[ABCD][0-9]{1,2}('s)?($|[^-0-9A-Za-z])",
  r'(^|[^-0-9A-Za-z])PH[0-9][a-z]?($|[^-0-9A-Za-z])',
];

void main() {
  test('LICENSE is the canonical Apache-2.0 text', () {
    final bytes = File('LICENSE').readAsBytesSync();
    expect(sha256.convert(bytes).toString(), _apacheSha);
  });

  test('README and pubspec carry the published package metadata', () {
    final readme = File('README.md').readAsStringSync();
    final lines = readme.split('\n');
    expect(
      lines,
      contains(
        '- Licensed under [Apache-2.0](LICENSE). The bundled fonts keep the '
        "SIL Open Font License, and two icons keep Lucide's ISC licence: see "
        '[third_party/NOTICES](third_party/NOTICES).',
      ),
    );
    expect(lines, isNot(contains('- No license yet: all rights reserved.')));
    final quickstart = lines.firstWhere(
      (line) => line.startsWith('The package is not on pub.dev'),
    );
    expect(
      quickstart,
      startsWith(
        'The package is not on pub.dev, so an app takes it as a git '
        'dependency pinned to a commit: `ref` is the sha, and `pubspec.lock` '
        'records the resolved one. ',
      ),
    );
    expect(readme, contains('url: https://github.com/uwuclxdy/cloudy_xui\n'));
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      pubspec,
      contains('repository: https://github.com/uwuclxdy/cloudy_xui\n'),
    );
    expect(pubspec, contains('publish_to: none\n'));
  });

  test('the generated headers name their inputs by file name alone', () {
    for (final file in ['lib/src/tokens.dart', 'lib/src/icons.dart']) {
      final header = File(file).readAsLinesSync()[1];
      final at = header.indexOf(' from ');
      expect(at, greaterThan(0), reason: header);
      final inputs = header
          .substring(at + ' from '.length)
          .replaceFirst(RegExp(r'\.$'), '')
          .split(' and ');
      for (final input in inputs) {
        expect(input, isNotEmpty, reason: header);
        expect(
          RegExp(r'[/\\]').hasMatch(input),
          isFalse,
          reason: '$file: $header',
        );
      }
    }
  });

  test('no tracked text file holds a spec check or task id', () {
    final args = <String>[
      'grep',
      '-I',
      '-l',
      '-E',
      for (final shape in _specIds) ...['-e', shape],
    ];
    final result = Process.runSync('git', args);
    expect(result.exitCode, anyOf(0, 1), reason: 'git grep: ${result.stderr}');
    expect(
      result.stdout,
      isEmpty,
      reason: 'these tracked files hold a spec id:\n${result.stdout}',
    );
  });

  test('no tracked text file holds an internal name or a private path', () {
    final args = <String>[
      'grep',
      '-I',
      '-i',
      '-l',
      '-F',
      for (final term in _banned) ...['-e', term],
    ];
    final result = Process.runSync('git', args);
    expect(result.exitCode, anyOf(0, 1), reason: 'git grep: ${result.stderr}');
    expect(
      result.stdout,
      isEmpty,
      reason: 'these tracked files hold an internal name:\n${result.stdout}',
    );
  });
}
