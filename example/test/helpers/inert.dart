// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

/// [source] with its comments and string literals blanked, so a scan reads
/// code only. It lexes them as Dart does: a block comment nests, and a
/// `${...}` interpolation inside a non-raw string is code, its own strings
/// and braces included, up to the brace that closes it.
String codeOnly(String source) {
  final out = StringBuffer();
  _code(source, 0, out, interpolation: false);
  return out.toString();
}

/// Copies code from [at] into [out], writing one space for each comment and
/// string literal, to the end of [s], or with [interpolation] to the `}` that
/// closes it; returns the index after where it stopped.
int _code(String s, int at, StringBuffer out, {required bool interpolation}) {
  var i = at;
  var depth = 0;
  while (i < s.length) {
    if (s.startsWith('//', i)) {
      final end = s.indexOf('\n', i);
      i = end < 0 ? s.length : end;
      out.write(' ');
      continue;
    }
    if (s.startsWith('/*', i)) {
      i = _blockComment(s, i);
      out.write(' ');
      continue;
    }
    if (_stringAt(s, i)) {
      out.write(' ');
      i = _string(s, i, out);
      out.write(' ');
      continue;
    }
    final c = s[i];
    if (interpolation && c == '{') depth++;
    if (interpolation && c == '}') {
      if (depth == 0) return i + 1;
      depth--;
    }
    out.write(c);
    i++;
  }
  return i;
}

/// Whether a string literal starts at [i]: a quote, or an `r` before one that
/// does not end a name.
bool _stringAt(String s, int i) {
  final c = s[i];
  if (c == "'" || c == '"') return true;
  if (c != 'r' || i + 1 >= s.length) return false;
  final next = s[i + 1];
  return (next == "'" || next == '"') &&
      (i == 0 || !_nameChar.hasMatch(s[i - 1]));
}

final RegExp _nameChar = RegExp(r'[\w$]');

/// The index after the nested block comment opening at [at], or the end.
int _blockComment(String s, int at) {
  var i = at + 2;
  var depth = 1;
  while (i < s.length) {
    if (s.startsWith('/*', i)) {
      depth++;
      i += 2;
    } else if (s.startsWith('*/', i)) {
      i += 2;
      if (--depth == 0) return i;
    } else {
      i++;
    }
  }
  return i;
}

/// Skips the string literal at [at], writing the code of each interpolation
/// it holds into [out]; returns the index after its closing quote, or after
/// the line an unclosed one-line string runs to.
int _string(String s, int at, StringBuffer out) {
  var i = at;
  final raw = s[i] == 'r';
  if (raw) i++;
  final quote = s[i];
  final triple = s.startsWith(quote * 3, i);
  final close = triple ? quote * 3 : quote;
  i += close.length;
  while (i < s.length) {
    if (s.startsWith(close, i)) return i + close.length;
    final c = s[i];
    if (!triple && c == '\n') return i;
    if (!raw && c == r'\') {
      i += 2;
    } else if (!raw && s.startsWith(r'${', i)) {
      out.write(' ');
      i = _code(s, i + 2, out, interpolation: true);
      out.write(' ');
    } else {
      i++;
    }
  }
  return i;
}
