// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a text has to say so that nobody is fooled by it: which of its signs
// are drawn as they are, and which are written out because they hide, turn the
// line round or pass for another sign. Pure text in, lines out; the drawing is
// exact_text.dart's. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.

/// A stretch of a shown line: signs as they are, or signs written out.
typedef CloudyExactRun = ({String shown, bool written});

/// One line of a text as it is shown, and the way back from every shown sign
/// to the text it stands for.
class CloudyExactLine {
  CloudyExactLine._(
    this.start,
    this.end,
    this.indent,
    this.runs,
    this.spoken,
    this._from,
    this._to,
  );

  /// Where the line starts in the text.
  final int start;

  /// Where it ends, its line break left out.
  final int end;

  /// How many columns its first sign stands in from the edge: room, no signs.
  final int indent;

  /// What is shown.
  final List<CloudyExactRun> runs;

  /// The same for a screen reader, without the joiners that hold a word
  /// together.
  final String spoken;

  // Per shown unit, where the sign it belongs to starts and ends in the text.
  final List<int> _from;
  final List<int> _to;

  /// The place in the text before the sign shown at [at]. The indent belongs to
  /// the first sign.
  int before(int at) => at <= 0 ? start : (at < _from.length ? _from[at] : end);

  /// The place in the text after the sign shown just before [at].
  int after(int at) => at >= _to.length ? end : (at <= 0 ? start : _to[at - 1]);
}

/// The lines of [text].
List<CloudyExactLine> cloudyExactLines(String text) {
  final lines = <CloudyExactLine>[];
  var start = 0;
  while (true) {
    final at = text.indexOf('\n', start);
    final end = at < 0 ? text.length : at;
    lines.add(_Writer(text, start, end).line());
    if (at < 0) return lines;
    start = at + 1;
  }
}

/// Whether a sign in [text] turns round what stands behind it on its line.
bool cloudyTurns(String text) => text.codeUnits.any(_turnsRound);

/// [code] in a text of its own: a command, a path, a branch. It is drawn as
/// [CloudyCodeText] says, and [cloudyUndrawn] leads back to it. A line where
/// that changes something is read from the left in an app that reads from the
/// right as well.
String cloudyDrawnCode(String code) {
  if (CloudyCodeText(code).plain) return code;
  return [
    for (final line in code.split('\n'))
      switch (CloudyCodeText(line, marked: true)) {
        CloudyCodeText(plain: true) => line,
        CloudyCodeText(:final shown) =>
          '$cloudyFromLeft$shown$cloudyFromLeftEnd',
      },
  ].join('\n');
}

/// [words] that hold code or a name: "Ran mv a b". They are drawn as code is,
/// but a sentence that begins from the right is read from there.
String cloudyDrawnWords(String words) {
  final first = _letter.firstMatch(words)?[0];
  if (first == null || !_rightToLeft(first.runes.first)) {
    return cloudyDrawnCode(words);
  }
  return !cloudyTurns(words)
      ? words
      : [
          for (final unit in words.codeUnits)
            if (_turnsRound(unit)) _marked(unit) else String.fromCharCode(unit),
        ].join();
}

/// Whether [words] go the way of a page that is read from the right: one letter
/// of theirs that is read from there is enough, or a name at their start would
/// come last in their sentence. Figures and signs alone, "50 %", are read from
/// the left.
bool cloudyRunsBack(String words) =>
    _spoken.allMatches(words).any((sign) => _rightToLeft(sign[0]!.runes.first));

// Eastern figures go with the letters round them.
final RegExp _spoken = RegExp(
  r'[\p{L}\u{660}-\u{669}\u{6F0}-\u{6F9}]',
  unicode: true,
);

/// What a text was made from that holds [drawn] code or words.
String cloudyUndrawn(String drawn) => drawn.replaceAllMapped(
  _drawnSign,
  (sign) => switch (sign[1]) {
    final digits? => String.fromCharCode(int.parse(digits, radix: 16)),
    null => '',
  },
);

/// Whether something in [drawn] stands for something else. A text with such
/// signs of its own, as some put round a name, is no drawn one: there they
/// stand only as [cloudyDrawnCode] and [cloudyDrawnWords] put them.
bool cloudyIsDrawn(String drawn) =>
    _drawnSign.hasMatch(drawn) &&
    !cloudyTurns(drawn.replaceAll(_drawnPiece, ''));

/// Code as it is drawn: a sign that turns its line round is written out, as
/// `<U+202E>`, and letters that are read from right to left stand where they
/// have their place in it, whatever stands beside them. All else is drawn as it
/// is, so most code is its own [shown].
class CloudyCodeText {
  /// Reads [text]. With [tabs] a tab is drawn as two blanks; with [marked] a
  /// sign that is written out stands so that [cloudyUndrawn] knows it.
  factory CloudyCodeText(
    String text, {
    bool tabs = false,
    bool marked = false,
  }) {
    final edits = <_Edit>[];
    var added = 0;
    void edit(int from, int to, String shown) {
      edits.add((from: from, to: to, at: from + added, shown: shown));
      added += shown.length - (to - from);
    }

    var inWord = false;
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      // Nearly all code ends here.
      if (unit < 0x300 && !inWord && (unit != 0x09 || !tabs)) continue;
      final pair =
          unit & 0xFC00 == 0xD800 &&
          i + 1 < text.length &&
          text.codeUnitAt(i + 1) & 0xFC00 == 0xDC00;
      final sign = pair
          ? 0x10000 + ((unit & 0x3FF) << 10) + (text.codeUnitAt(i + 1) & 0x3FF)
          : unit;
      final turns = _turnsRound(sign);
      final back = !turns && (_rightToLeft(sign) || inWord && _staysIn(sign));
      if (back != inWord) {
        edit(i, i, String.fromCharCode(back ? _isolate : _isolateEnd));
        inWord = back;
      }
      if (turns) {
        edit(i, i + 1, marked ? _marked(sign) : '<${_nameOf(sign)}>');
      }
      if (tabs && sign == 0x09) edit(i, i + 1, '  ');
      if (pair) i++;
    }
    if (inWord) {
      edit(text.length, text.length, String.fromCharCode(_isolateEnd));
    }
    if (edits.isEmpty) return CloudyCodeText._(text, text, const []);
    final shown = StringBuffer();
    var at = 0;
    for (final edit in edits) {
      shown
        ..write(text.substring(at, edit.from))
        ..write(edit.shown);
      at = edit.to;
    }
    shown.write(text.substring(at));
    return CloudyCodeText._(text, '$shown', edits);
  }

  const CloudyCodeText._(this.text, this.shown, this._edits);

  /// The code itself.
  final String text;

  /// What is drawn for it.
  final String shown;

  // What is drawn in the place of something else, first to last.
  final List<_Edit> _edits;

  /// Whether the code is drawn as it is.
  bool get plain => _edits.isEmpty;

  /// Where in [shown] the signs stand that are written out.
  Iterable<({int start, int end})> get written => _edits
      .where((edit) => edit.shown.contains('<'))
      .map((edit) => (start: edit.at, end: edit.at + edit.shown.length));

  /// The stretches of the code that something else is drawn for, first to last,
  /// each with that.
  Iterable<({int start, int end, String shown})> get changed sync* {
    for (var i = 0; i < _edits.length; i++) {
      final first = _edits[i];
      // What opens closes next.
      final opens = first.shown.codeUnitAt(0) == _isolate;
      final last = opens ? _edits[++i] : first;
      yield (
        start: first.from,
        end: last.to,
        shown: shown.substring(first.at, last.at + last.shown.length),
      );
    }
  }

  /// Where in [shown] the code from [place] on begins.
  int at(int place) {
    var moved = place;
    for (final edit in _edits) {
      final closes = edit.shown.codeUnitAt(0) == _isolateEnd;
      if (edit.from > place || edit.from == place && !closes) break;
      moved += edit.shown.length - (edit.to - edit.from);
    }
    return moved;
  }

  /// The place in the code before the sign drawn at [at].
  int before(int at) => _back(at, (edit) => edit.from);

  /// The place in the code after the sign drawn just before [at].
  int after(int at) => _back(at, (edit) => edit.to);

  int _back(int at, int Function(_Edit edit) inside) {
    var moved = at;
    for (final edit in _edits) {
      if (edit.at >= at) break;
      if (at < edit.at + edit.shown.length) return inside(edit);
      moved -= edit.shown.length - (edit.to - edit.from);
    }
    return moved;
  }
}

// The code from one place to another, and what is drawn for it from a place in
// the shown text on.
typedef _Edit = ({int from, int to, int at, String shown});

bool _turnsRound(int sign) =>
    sign == 0x61C ||
    sign == 0x200E ||
    sign == 0x200F ||
    (sign >= 0x202A && sign <= 0x202E) ||
    (sign >= 0x2066 && sign <= 0x2069);

// Whether [sign] belongs to the word it stands in, whatever way that is read:
// marks on a letter, and the two that join letters or keep them apart.
bool _staysIn(int sign) =>
    (sign >= 0x300 && sign <= 0x36F) || sign == 0x200C || sign == 0x200D;

String _nameOf(int sign) =>
    'U+${sign.toRadixString(16).toUpperCase().padLeft(4, '0')}';

// An indent past this many columns pushes the line out of sight, so it is
// written out; a gap that wide inside a line hides what follows it.
const int _widestIndent = 40;
const int _widestGap = 16;
const int _tab = 4;

// Keeps two signs on one line: only a space may end one.
const int _joiner = 0x2060;

// A sign that is written out, as no text holds it by itself: one that has such
// signs round something has them written out as well.
String _marked(int sign) => '\u{2068}<${_nameOf(sign)}>\u{2069}';

// Such a sign, and what holds a word in its place.
final RegExp _drawnSign = RegExp(
  r'\u{2068}<U\+([0-9A-F]{4})>\u{2069}|[\u{2066}\u{2067}\u{2069}]',
  unicode: true,
);

// All that such signs stand in: a line with a sign or a word of that kind in
// it, or a sign alone.
final RegExp _drawnPiece = RegExp(
  r'\u{2066}[^\u{2066}-\u{2069}\n]*'
  r'(?:(?:\u{2068}<U\+[0-9A-F]{4}>|\u{2067}[^\u{2066}-\u{2069}\n]+)\u{2069}'
  r'[^\u{2066}-\u{2069}\n]*)+\u{2069}'
  r'|\u{2068}<U\+[0-9A-F]{4}>\u{2069}',
  unicode: true,
);

/// What stands before and behind code that is read from the left whatever text
/// it is in. Internal.
const String cloudyFromLeft = '\u{2066}';

/// See [cloudyFromLeft].
const String cloudyFromLeftEnd = '\u{2069}';

// Lays a run of right-to-left letters into the line as one piece, so the signs
// round it stand in the order they have in the text.
const int _isolate = 0x2067;
const int _isolateEnd = 0x2069;

// Signs with no look of their own, or one a font cannot promise: controls,
// formats, spaces that are none, signs nobody has assigned, private ones, and
// the letters and marks that are blank.
final RegExp _hidden = RegExp(
  r'[\p{C}\p{Z}\u{115F}\u{1160}\u{3164}\u{FFA0}\u{2800}\u{FFFC}\u{FFFD}'
  r'\u{34F}\u{17B4}\u{17B5}\u{180B}-\u{180F}\u{FE00}-\u{FE0F}'
  r'\u{E0100}-\u{E01EF}]',
  unicode: true,
);

// Signs that pass for one a shell, a path or an address reads: a Greek
// question mark for a semicolon, a fraction bar for a slash, dashes for a
// hyphen, curly quotes for straight ones, and the wide forms of all of them.
final RegExp _twinSign = RegExp(
  r'[\u{00A6}\u{00B4}\u{00B8}\u{37E}\u{1C0}\u{1C3}\u{2B9}-\u{2BC}\u{2C6}-\u{2CB}'
  r'\u{2D0}\u{2D7}\u{2DC}'
  r'\u{589}\u{5C0}\u{5C3}\u{5F3}\u{5F4}\u{60C}\u{61B}\u{66A}\u{66D}\u{6D4}'
  r'\u{2010}-\u{2013}\u{2015}-\u{201F}\u{2024}\u{2032}-\u{2037}\u{2039}'
  r'\u{203A}\u{2043}\u{2044}\u{204E}\u{2053}\u{2212}\u{2215}-\u{2217}'
  r'\u{2223}\u{2236}\u{223C}\u{2571}-\u{2573}\u{2768}-\u{2775}\u{29F5}'
  r'\u{29F8}\u{29F9}\u{A4FA}-\u{A4FF}\u{A789}\u{A78C}\u{FE4D}-\u{FE4F}'
  r'\u{FE50}-\u{FE6B}\u{FF01}-\u{FF0F}\u{FF1A}-\u{FF20}\u{FF3B}-\u{FF40}'
  r'\u{FF5B}-\u{FF65}]',
  unicode: true,
);

// Letters drawn like an ASCII one: Cyrillic, Greek, Armenian, a few Latin
// ones, and the styled and wide alphabets.
final RegExp _twinLetter = RegExp(
  r'[\u{131}\u{17F}\u{237}\u{251}\u{261}\u{269}\u{26A}\u{28F}\u{299}\u{29F}'
  r'\u{391}\u{392}\u{395}-\u{397}\u{399}\u{39A}\u{39C}\u{39D}\u{39F}\u{3A1}'
  r'\u{3A4}\u{3A5}\u{3A7}\u{3B1}\u{3B3}\u{3B9}\u{3BA}\u{3BD}\u{3BF}\u{3C1}'
  r'\u{3C3}\u{3C5}\u{3C7}\u{3C9}\u{3F2}\u{3F3}\u{3F9}'
  r'\u{405}\u{406}\u{408}\u{410}\u{412}\u{415}\u{417}\u{41A}\u{41C}-\u{41E}'
  r'\u{420}-\u{423}\u{425}\u{430}\u{433}\u{435}\u{43A}\u{43E}\u{440}\u{441}'
  r'\u{443}\u{445}\u{455}\u{456}\u{458}\u{475}\u{4AE}\u{4AF}\u{4BB}\u{4BD}'
  r'\u{4C0}\u{4CF}\u{501}\u{50C}\u{51A}-\u{51D}'
  r'\u{54D}\u{54F}\u{555}\u{561}\u{563}\u{566}\u{570}\u{578}\u{57C}\u{57D}'
  r'\u{581}\u{584}\u{585}\u{1D00}-\u{1D22}\u{2100}-\u{214F}'
  r'\u{2160}-\u{2188}\u{2460}-\u{24FF}\u{FF10}-\u{FF19}\u{FF21}-\u{FF3A}'
  r'\u{FF41}-\u{FF5A}\u{1D400}-\u{1D7FF}\u{1F100}-\u{1F189}\u{1FBF0}-\u{1FBF9}'
  // Alphabets whose capitals are Latin ones to the eye.
  r'\u{13A0}-\u{13FF}\u{2C80}-\u{2CFF}\u{A4D0}-\u{A4F7}\u{AB70}-\u{ABBF}]',
  unicode: true,
);

final RegExp _word = RegExp(
  r'[\p{L}\p{N}\p{M}\u{1F100}-\u{1F189}\u{2460}-\u{24FF}]+',
  unicode: true,
);
final RegExp _ascii = RegExp('[A-Za-z0-9]');
final RegExp _nameSign = RegExp('[A-Za-z0-9_]');
final RegExp _letter = RegExp(r'[\p{L}\p{M}]', unicode: true);
final RegExp _mark = RegExp(r'\p{M}', unicode: true);

// Marks laid over a sign or round it: they strike it out or cover it.
final RegExp _cover = RegExp(r'[\p{Me}\u{334}-\u{338}]', unicode: true);

// More marks than this on one letter climb over the lines beside it.
const int _mostMarks = 3;

bool _rightToLeft(int sign) =>
    (sign >= 0x590 && sign <= 0x8FF) ||
    (sign >= 0xFB1D && sign <= 0xFDFF) ||
    (sign >= 0xFE70 && sign <= 0xFEFE) ||
    (sign >= 0x10800 && sign <= 0x10FFF) ||
    (sign >= 0x1E800 && sign <= 0x1EFFF);

class _Writer {
  _Writer(this.text, this.start, this.end);

  final String text;
  final int start;
  final int end;

  final List<CloudyExactRun> _runs = [];
  final StringBuffer _plain = StringBuffer();
  final StringBuffer _spoken = StringBuffer();
  final List<int> _from = [];
  final List<int> _to = [];
  bool _turned = false;
  // The last sign shown, null after a space and at the start.
  String? _last;

  CloudyExactLine line() {
    final twins = _twins();
    var at = start;
    var indent = 0;
    while (at < end && (text[at] == ' ' || text[at] == '\t')) {
      indent += text[at] == ' ' ? 1 : _tab - indent % _tab;
      at++;
    }
    // Nothing but blanks, or an indent past the edge: say so.
    if (at > start && (at == end || indent > _widestIndent)) {
      indent = 0;
      at = start;
    }
    var marks = 0;
    while (at < end) {
      final (sign, next) = _signAt(at);
      if (sign == 0x20) {
        var to = next;
        while (to < end && text[to] == ' ') {
          to++;
        }
        if (to == end || to - at >= _widestGap || at == start) {
          _write(0x20, at, to, count: to - at);
        } else {
          _turnBack();
          for (var i = at; i < to; i++) {
            _put(' ', i, i + 1);
          }
          _spoken.write(' ');
          _last = null;
        }
        at = to;
        marks = 0;
        continue;
      }
      final shown = text.substring(at, next);
      final isMark = _mark.hasMatch(shown);
      marks = isMark ? marks + 1 : 0;
      if (_hidden.hasMatch(shown) ||
          _twinSign.hasMatch(shown) ||
          _cover.hasMatch(shown) ||
          twins.contains(at) ||
          (isMark &&
              (marks > _mostMarks ||
                  _last == null ||
                  !_letter.hasMatch(_last!)))) {
        _write(sign, at, next);
      } else {
        _show(sign, shown, at, next, isMark: isMark);
      }
      at = next;
    }
    _turnBack();
    _close();
    return CloudyExactLine._(
      start,
      end,
      indent,
      _runs,
      _spoken.toString(),
      _from,
      _to,
    );
  }

  // The sign at a place; half a pair is one of its own.
  (int, int) _signAt(int at) {
    final unit = text.codeUnitAt(at);
    if (unit & 0xFC00 == 0xD800 && at + 1 < end) {
      final low = text.codeUnitAt(at + 1);
      if (low & 0xFC00 == 0xDC00) {
        return (0x10000 + ((unit & 0x3FF) << 10) + (low & 0x3FF), at + 2);
      }
    }
    return (unit, at + 1);
  }

  // Where a word is made to pass for an ASCII one: all its letters are ASCII
  // ones or their twins. A word of another alphabet has letters of its own.
  Set<int> _twins() {
    final found = <int>{};
    for (final word in _word.allMatches(text.substring(start, end))) {
      final at = start + word.start;
      final signs = <int>[];
      var passes = true;
      for (var i = at; i < start + word.end;) {
        final (_, next) = _signAt(i);
        final sign = text.substring(i, next);
        if (_twinLetter.hasMatch(sign)) {
          signs.add(i);
        } else if (!_ascii.hasMatch(sign) && !_mark.hasMatch(sign)) {
          passes = false;
        }
        i = next;
      }
      if (passes) found.addAll(signs);
    }
    return found;
  }

  void _put(String shown, int from, int to) {
    _plain.write(shown);
    for (var i = 0; i < shown.length; i++) {
      _from.add(from);
      _to.add(to);
    }
  }

  void _join(String next, int from, int to) {
    final last = _last;
    if (last == null) return;
    if (_nameSign.hasMatch(last) && _nameSign.hasMatch(next)) return;
    _put(String.fromCharCode(_joiner), from, to);
  }

  void _turnBack() {
    if (!_turned) return;
    _turned = false;
    _put(String.fromCharCode(_isolateEnd), _to.last, _to.last);
  }

  void _show(int sign, String shown, int from, int to, {required bool isMark}) {
    // A mark stands on the letter before it, with nothing between them.
    if (!isMark) {
      final turns = _rightToLeft(sign);
      if (!turns) _turnBack();
      _join(shown, from, to);
      if (turns && !_turned) {
        _turned = true;
        _put(String.fromCharCode(_isolate), from, to);
      }
    }
    _put(shown, from, to);
    _spoken.write(shown);
    _last = shown;
  }

  void _write(int sign, int from, int to, {int count = 1}) {
    _turnBack();
    final name = '${_nameOf(sign)}${count > 1 ? '*$count' : ''}';
    _join('<', from, to);
    _close();
    final written = StringBuffer();
    final signs = '<$name>'.split('');
    for (final (i, s) in signs.indexed) {
      if (i > 0) written.writeCharCode(_joiner);
      written.write(s);
    }
    _runs.add((shown: written.toString(), written: true));
    for (var i = 0; i < written.length; i++) {
      _from.add(from);
      _to.add(to);
    }
    _spoken.write(' $name ');
    _last = '>';
  }

  void _close() {
    if (_plain.isEmpty) return;
    _runs.add((shown: _plain.toString(), written: false));
    _plain.clear();
  }
}
