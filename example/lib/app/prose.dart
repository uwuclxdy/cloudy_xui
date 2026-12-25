// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The agent's markdown as the package's text blocks. An app with more of it
// takes a parser from pub.dev and maps its nodes the same way.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// What is still open at the end of the text belongs to words on their way.
final RegExp _mark = RegExp(
  r'`([^`]*)`?|\*\*([^*]*)(?:\*\*|\*)?|~~([^~]*)(?:~~|~)?'
  r'|\*([^\s*][^*]*)(?:\*|$)|\[([^\]]+)(?:\]\(([^)\s]*)(\)|$)|\]?$)',
);

/// [text] with its words of code, its strong, slanted and struck ones and its
/// links.
InlineSpan _line(String text, ValueChanged<String> onLink) {
  final spans = <InlineSpan>[];
  var at = 0;
  for (final mark in _mark.allMatches(text)) {
    spans
      ..add(TextSpan(text: text.substring(at, mark.start)))
      ..add(switch (mark) {
        _ when mark[1] != null => CloudyProse.code(mark[1]!),
        _ when mark[2] != null => TextSpan(
          text: mark[2],
          style: const TextStyle(fontWeight: CloudyType.w600),
        ),
        _ when mark[3] != null => TextSpan(
          text: mark[3],
          style: const TextStyle(decoration: TextDecoration.lineThrough),
        ),
        _ when mark[4] != null => TextSpan(
          text: mark[4],
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
        _ when mark[7] == ')' => CloudyProse.link(
          mark[5]!,
          mark[6]!,
          onOpen: onLink,
        ),
        _ => TextSpan(text: mark[5]),
      });
    at = mark.end;
  }
  spans.add(TextSpan(text: text.substring(at)));
  return TextSpan(children: spans);
}

/// The words of [markdown] without its marks: to copy, to read aloud.
String plainOf(String markdown) {
  final marks = RegExp(r'^#{1,6} |^> ?|\*\*|~~|`');
  final links = RegExp(r'\[([^\]]+)\]\([^)]*\)');
  var code = false;
  final lines = <String>[];
  for (final line in markdown.split('\n')) {
    if (line.startsWith('```')) {
      code = !code;
    } else if (code) {
      lines.add(line);
    } else {
      lines.add(
        line.replaceAll(marks, '').replaceAllMapped(links, (link) => link[1]!),
      );
    }
  }
  return lines.join('\n');
}

/// The blocks of [markdown], whose links go to [onLink]. While it is
/// [arriving] it may break off anywhere: a line that does not say yet what it
/// will be waits for its next letters.
List<Widget> proseOf(
  String markdown, {
  required ValueChanged<String> onLink,
  bool arriving = false,
}) {
  final lines = markdown.split('\n');
  if (arriving) {
    while (lines.isNotEmpty && _early.hasMatch(lines.last)) {
      lines.removeLast();
    }
    // Names of columns are none before the line under them is there.
    if (lines.isNotEmpty &&
        lines.last.startsWith('|') &&
        (lines.length == 1 || !lines[lines.length - 2].startsWith('|'))) {
      lines.removeLast();
    }
  }
  return _blocks(lines, onLink, arriving: arriving);
}

final RegExp _early = RegExp(
  r'^\s*(#{1,6}|>|[-*]|\d+\.?|`{1,2}|```.*|\|?[\s:|-]*)\s*$',
);
final RegExp _heading = RegExp(r'^(#{1,6}) (.*)$');
final RegExp _point = RegExp(r'^(?:[-*]|(\d+)[.)]) +');
final RegExp _under = RegExp(r'^\|?[\s:|-]*-[\s:|-]*$');

List<Widget> _blocks(
  List<String> lines,
  ValueChanged<String> onLink, {
  required bool arriving,
}) {
  final blocks = <Widget>[];
  List<Widget> inside(List<String> lines) =>
      _blocks(lines, onLink, arriving: arriving);
  var i = 0;
  // Takes lines for as long as [goes] says so.
  List<String> take(bool Function(String line) goes) {
    final from = i;
    while (i < lines.length && goes(lines[i])) {
      i++;
    }
    return lines.sublist(from, i);
  }

  bool starts(int at) =>
      lines[at].startsWith('```') ||
      lines[at].startsWith('>') ||
      _heading.hasMatch(lines[at]) ||
      _point.hasMatch(lines[at]) ||
      _isTable(lines, at);

  while (i < lines.length) {
    final line = lines[i];
    if (line.trim().isEmpty) {
      i++;
    } else if (line.startsWith('```')) {
      i++;
      final code = take((line) => !line.startsWith('```')).join('\n');
      final open = i == lines.length;
      i++;
      blocks.add(
        _code(line.substring(3).trim(), code, arriving: arriving && open),
      );
    } else if (_heading.firstMatch(line) case final heading?) {
      i++;
      blocks.add(
        CloudyProseHeading(level: heading[1]!.length, text: heading[2]!),
      );
    } else if (line.startsWith('>')) {
      final said = take((line) => line.startsWith('>'));
      blocks.add(
        CloudyProseQuote(
          child: CloudyProse(
            children: inside([
              for (final line in said) line.replaceFirst(RegExp('^> ?'), ''),
            ]),
          ),
        ),
      );
    } else if (_isTable(lines, i)) {
      final rows = take((line) => line.startsWith('|'));
      blocks.add(
        CloudyProseTable(
          head: _cells(rows.first),
          rows: [
            for (final row in rows.skip(2))
              [for (final cell in _cells(row)) _line(cell, onLink)],
          ],
        ),
      );
    } else if (_point.firstMatch(line) case final first?) {
      final ordered = first[1] != null;
      final items = <Widget>[];
      while (i < lines.length) {
        final point = _point.firstMatch(lines[i]);
        if (point == null || (point[1] != null) != ordered) break;
        final head = lines[i++].substring(point.end);
        // What stands further in belongs to the point, a list of its own too.
        final own = take(
          (line) => line.startsWith('  ') || line.trim().isEmpty,
        );
        final says = inside([
          head,
          for (final line in own)
            line.substring(math.min(point.end, _blanks(line))),
        ]);
        items.add(says.length == 1 ? says.first : CloudyProse(children: says));
      }
      blocks.add(
        CloudyProseList(
          ordered: ordered,
          start: int.tryParse(first[1] ?? '') ?? 1,
          items: items,
        ),
      );
    } else {
      final from = i++;
      while (i < lines.length && lines[i].trim().isNotEmpty && !starts(i)) {
        i++;
      }
      blocks.add(
        CloudyProseParagraph(_line(lines.sublist(from, i).join(' '), onLink)),
      );
    }
  }
  return blocks;
}

int _blanks(String line) => line.length - line.trimLeft().length;

bool _isTable(List<String> lines, int at) =>
    lines[at].startsWith('|') &&
    at + 1 < lines.length &&
    _under.hasMatch(lines[at + 1]);

List<String> _cells(String row) => [
  for (final cell in row.replaceAll(RegExp(r'^\||\|\s*$'), '').split('|'))
    cell.trim(),
];

// The word behind the three ticks: a file, or a language.
Widget _code(String name, String code, {required bool arriving}) {
  final file = name.contains(RegExp('[./]'));
  return CloudyCodeBlock(
    code: code,
    arriving: arriving,
    fileName: file ? name : null,
    language: file || name.isEmpty ? null : name,
    onCopy: () => Clipboard.setData(ClipboardData(text: code)),
  );
}
