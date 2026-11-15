// The docs carry the bar's start where a reader looks for it: the top bar's
// class dartdoc, its onBack dartdoc, the file header and the README state
// that back draws on macOS, Windows and Linux and that Android and iOS draw
// no top-bar back; the onBack dartdoc sends work beyond the pop to a
// PopScope; the scaffold's drawer and drawerLabel dartdocs name the menu
// button, the drawer's the focus return.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The `///` block right above [declaration] in [source], joined; empty
/// when [declaration] is not there.
String _docAbove(String source, String declaration) {
  final index = source.indexOf(declaration);
  if (index < 0) return '';
  final doc = <String>[];
  for (final line in source.substring(0, index).split('\n').reversed.skip(1)) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('///')) break;
    doc.insert(0, trimmed.substring(3).trim());
  }
  return doc.join(' ');
}

/// The `//` lines opening [source], its blank comment lines included,
/// joined.
String _header(String source) => [
  for (final line in source.split('\n').takeWhile((l) => l.startsWith('//')))
    if (line.substring(2).trim() case final text when text.isNotEmpty) text,
].join(' ');

/// Whether [text] states where back draws: the three desktops, and no
/// top-bar back on Android and iOS.
bool _statesBackRule(String text) =>
    ['macOS', 'Windows', 'Linux'].every(text.contains) &&
    text.contains('Android and iOS draw no top-bar back');

/// Whether [text] says a phone never calls onBack and names PopScope for
/// the work beyond the pop.
bool _sendsToPopScope(String text) =>
    text.contains('never calls it on Android or iOS') &&
    text.contains('PopScope');

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('the scans tell a stated rule from a missing one', () {
    const declaration = 'final VoidCallback? onBack;';
    const stated =
        '/// Draws on macOS, Windows and Linux; Android and iOS draw no\n'
        '/// top-bar back.\n';
    // A phrase broken over two doc lines joins back whole.
    expect(
      _statesBackRule(_docAbove('$stated$declaration', declaration)),
      isTrue,
    );
    expect(
      _statesBackRule(
        _docAbove(
          '/// A back control on macOS, Windows and Linux.\n$declaration',
          declaration,
        ),
      ),
      isFalse,
    );
    expect(
      _statesBackRule(
        _docAbove('/// A back control, a title.\n$declaration', declaration),
      ),
      isFalse,
    );
    expect(_docAbove('$declaration\n', 'missing'), isEmpty);
    expect(_header('// one\n//\n// two\n\nimport x;\n// three'), 'one two');
    expect(
      _sendsToPopScope('The app never calls it on Android or iOS: PopScope.'),
      isTrue,
    );
    expect(_sendsToPopScope('Use a PopScope.'), isFalse);
  });

  group('lib/src/top_bar.dart', () {
    final source = _read('lib/src/top_bar.dart');

    test("CloudyTopBar's class dartdoc states where back draws", () {
      final doc = _docAbove(source, 'class CloudyTopBar extends');
      expect(_statesBackRule(doc), isTrue, reason: doc);
    });

    test("onBack's dartdoc states where back draws and sends phone work to "
        'a PopScope', () {
      final doc = _docAbove(source, 'final VoidCallback? onBack;');
      expect(_statesBackRule(doc), isTrue, reason: doc);
      expect(_sendsToPopScope(doc), isTrue, reason: doc);
    });

    test('the file header states where back draws', () {
      final header = _header(source);
      expect(_statesBackRule(header), isTrue, reason: header);
    });
  });

  test('the README states where back draws, beside drawerLabel', () {
    final line = _read('README.md')
        .split('\n')
        .firstWhere((line) => line.contains('drawerLabel'), orElse: () => '');
    expect(_statesBackRule(line), isTrue, reason: line);
  });

  group('lib/src/scaffold.dart', () {
    final source = _read('lib/src/scaffold.dart');

    test("drawer's dartdoc names the menu button and the focus return", () {
      final doc = _docAbove(source, 'final Widget? drawer;');
      expect(doc, contains('menu button'));
      expect(doc, contains('goes back to the menu button'));
    });

    test("drawerLabel's dartdoc names the menu button", () {
      final doc = _docAbove(source, 'final String drawerLabel;');
      expect(doc, contains('menu button'));
    });
  });
}
